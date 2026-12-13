import { createSign } from 'node:crypto';
import { readFileSync } from 'node:fs';
import type { Db } from 'mongodb';
import type { IslandFeed, Quote } from '../market/island.ts';

const oauth = 'https://oauth2.googleapis.com/token';

// Only an opaque change hint goes to the topic. The phone independently fetches the
// current quote before opening a local notification. No wallet, location or device IDs.
async function push(filename: string) {
  const { project_id, client_email, private_key } = JSON.parse(readFileSync(filename, 'utf8'));
  const now = Math.floor(Date.now() / 1000);
  const encode = (obj: object) => Buffer.from(JSON.stringify(obj)).toString('base64url');
  const token = encode({ alg: 'RS256', typ: 'JWT' }) + '.' + encode({
    iss: client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging', aud: oauth,
    iat: now, exp: now + 600,
  });
  const assertion = token + '.' + createSign('RSA-SHA256').update(token).sign(private_key, 'base64url');
  const auth = await fetch(oauth, { method: 'POST', signal: AbortSignal.timeout(8000),
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }) });
  if (!auth.ok) throw new Error('Push authentication unavailable');
  const { access_token } = await auth.json() as { access_token: string };
  const sent = await fetch('https://fcm.googleapis.com/v1/projects/' + project_id + '/messages:send', {
    method: 'POST', headers: { Authorization: 'Bearer ' + access_token, 'Content-Type': 'application/json' },
    body: JSON.stringify({ message: { topic: 'island-weather', data: { event: 'weather' },
      android: { priority: 'high', ttl: '600s', collapse_key: 'island-weather' } } }),
    signal: AbortSignal.timeout(8000),
  });
  if (!sent.ok) throw new Error('Push unavailable');
}

export function alertChange(previous: string, current: string) {
  return previous !== current && ['red', 'storm', 'thaw'].includes(current) &&
    !(previous === 'storm' && current === 'red');
}

export function monitor(db: Db, quote: IslandFeed, file: string) {
  const journal = db.collection<{ _id: string; at: number; kind: string }>('island_weather');
  let busy = false;
  let previousKind = '';
  let queued = false;
  let stopped = false;
  async function tick(update?: Quote) {
    if (stopped) return;
    if (busy) { queued = true; return; }
    busy = true;
    try {
      const current = update ?? await quote();
      previousKind = current.kind;
      const record = await journal.findOne({ _id: 'sol' });
      if (record && record.at >= current.at) return;
      if (record && alertChange(record.kind, current.kind)) await push(file);
      await journal.updateOne({ _id: 'sol' }, { $set: { at: current.at, kind: current.kind } }, { upsert: true });
    } catch {
      console.warn('Weather notifications will retry.');
    } finally {
      busy = false;
      if (queued) { queued = false; void tick(); }
    }
  }
  const detach = quote.subscribe(current => {
    if (current.kind !== previousKind) void tick(current);
  });
  void tick();
  const timer = setInterval(() => void tick(), 60_000);
  return () => { stopped = true; detach(); clearInterval(timer); };
}
