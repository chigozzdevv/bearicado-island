import { readFileSync } from 'node:fs';
import type { identity } from './island/identity.ts';
import type { Quote } from './market/island.ts';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { calloutView } from './callouts/engine.ts';
import type { CalloutStore } from './db/store.ts';
import { HttpError } from './errors.ts';
import { partnerId, transactionId } from './rewards/receipts.ts';
import { plotId } from './territory/catalog.ts';
import { priceView } from './market/types.ts';
import { recordedRaid, trainingRaid } from './raids/encounters.ts';
import { issueChallenge, parsePlan, publicKeyBytes, verifySignature } from './seals/verify.ts';

const mark = readFileSync(new URL('./island/mark.svg', import.meta.url));
const androidLinks = JSON.parse(readFileSync(new URL('./island/assetlinks.json', import.meta.url), 'utf8'));
const BODY_LIMIT = 8192;
const CALLOUT_ID = /^sol-\d{13}$/;
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/;

async function body(request: IncomingMessage): Promise<Record<string, unknown>> {
  if ((request.headers['content-type'] ?? '').split(';')[0]?.trim().toLowerCase() !== 'application/json') {
    throw new HttpError(415, 'Send the request as application/json.');
  }
  if (Number(request.headers['content-length']) > BODY_LIMIT) throw new HttpError(413, 'Request too large.');
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of request.iterator({ destroyOnReturn: false }) as AsyncIterable<Buffer>) {
    size += chunk.length;
    if (size > BODY_LIMIT) throw new HttpError(413, 'Request too large.');
    chunks.push(chunk);
  }
  try {
    const value: unknown = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (value && typeof value === 'object' && !Array.isArray(value)) return value as Record<string, unknown>;
  } catch {
    throw new HttpError(400, 'Invalid JSON body.');
  }
  throw new HttpError(400, 'Expected a JSON object.');
}

function send(response: ServerResponse, status: number, data: unknown): void {
  response.writeHead(status, { 'content-type': 'application/json', 'cache-control': 'no-store' });
  response.end(JSON.stringify(data));
}

export function handler(store: CalloutStore | null, maxGap: number | (() => number), live?: { quote: () => Promise<Quote>; wallet: ReturnType<typeof identity> }) {
  const windows = new Map<string, number>();
  let windowEnd = 0;
  async function route(request: IncomingMessage): Promise<unknown> {
    const maxGapMs = typeof maxGap === 'function' ? maxGap() : maxGap;
    const url = new URL(request.url ?? '/', 'http://localhost');
    const path = url.pathname;
    const method = request.method;
    if (method === 'POST') {
      if (Date.now() >= windowEnd) { windows.clear(); windowEnd = Date.now() + 60_000; }
      const ip = String(request.headers['x-forwarded-for'] ?? request.socket.remoteAddress).split(',').at(-1)!.trim();
      const hits = (windows.get(ip) ?? 0) + 1;
      if (hits > 100 || windows.size > 8192) throw new HttpError(429, 'Please wait before signing again.');
      windows.set(ip,hits);
    }
    if (method === 'GET' && path === '/.well-known/assetlinks.json') return androidLinks;
    if (method === 'GET' && path === '/health') return { ok: true, mode: store ? 'live' : 'training' };

    if (path.startsWith('/island/')) {
      if (!live) throw new HttpError(503, 'Island service unavailable.');
      if (method === 'GET' && path === '/island/current') return live.quote();
      if (method === 'POST' && path === '/island/request') return live.wallet.issue(await body(request));
      if (method === 'POST' && path === '/island/confirm') return live.wallet.accept(await body(request));
      if (method === 'POST' && path === '/island/watch') return live.wallet.start(await body(request));
      if (method === 'POST' && path === '/island/checkpoint') return live.wallet.checkpoint(await body(request));
      if (method === 'POST' && path === '/island/qualify') return live.wallet.qualify(await body(request));
      if (method === 'POST' && path === '/island/plan') return live.wallet.plan(await body(request));
      if (method === 'POST' && path === '/island/sync') return live.wallet.sync(await body(request));
      if (method === 'GET' && path === '/island/standings') return live.wallet.standings();
      const proof = path.match(/^\/island\/claims\/([0-9a-f-]{36})$/);
      if (method === 'GET' && proof) return live.wallet.read(proof[1]);
    }

    if (method === 'GET' && path === '/callouts/current') {
      if (!store) return { price: null, callout: null, feed: 'training' };
      const { price, callout } = await store.current();
      const feed = !price ? 'warming' : Date.now() - price.at <= maxGapMs ? 'fresh' : 'stale';
      return { price: priceView(price), callout: calloutView(callout), feed };
    }

    if (method === 'GET' && path === '/replays/sol') {
      const recorded = await store?.latestRaid();
      return recorded ? recordedRaid(recorded) : trainingRaid;
    }
    if (method === 'GET' && (path.startsWith('/raids/') || path.startsWith('/replays/'))) {
      const id = path.split('/')[2];
      if (path.split('/').length !== 3 || !CALLOUT_ID.test(id ?? '')) throw new HttpError(404, 'Raid not found.');
      const raid = await store?.raid(id);
      if (!raid) throw new HttpError(404, 'Raid not found.');
      return path.startsWith('/replays/') ? recordedRaid(raid) : raid;
    }

    if (method === 'GET' && path === '/nights/current') {
      return { night: await store?.daily(Date.now()) ?? null };
    }

    if (method === 'GET' && path === '/territories/standings') {
      if (!store) return { entries: [], owned: [] };
      const owner = url.searchParams.get('wallet') ?? undefined;
      if (owner && !publicKeyBytes(owner)) throw new HttpError(400, 'Invalid wallet address.');
      return store.standings(owner);
    }

    if (method === 'POST' && path === '/territories/expeditions') {
      if (!store) throw new HttpError(503, 'The territory service is unavailable.');
      const { playerId, orderPermit, territoryId, date } = await body(request);
      const id = plotId(territoryId);
      if (!id || typeof playerId !== 'string' || !publicKeyBytes(playerId)) throw new HttpError(400, 'Choose a parcel and a valid wallet.');
      const night = await store.daily(Date.now());
      if (!night || date !== night.date) throw new HttpError(409, 'Refresh to load the current night.');
      return { expeditionId: await store.startExpedition(night, playerId, id, orderPermit) };
    }

    if (method === 'POST' && (path === '/nights/orders/request' || path === '/nights/claims/request')) {
      if (!store) throw new HttpError(503, 'Daily signing is unavailable.');
      const { playerId, calloutId, plan: rawPlan, territoryId: parcel, expeditionId, kills } = await body(request);
      const purpose = path.includes('/claims/') ? 'claim' : 'crew';
      const plan = purpose === 'claim' ? { gateCrew: 0, riverCrew: 0, trapCrew: 0, runners: 0 } : parsePlan(rawPlan);
      if (typeof playerId !== 'string' || !publicKeyBytes(playerId) || !plan ||
          (purpose === 'crew' && (plan.trapCrew !== 0 || plan.gateCrew + plan.riverCrew + plan.runners !== 6))) {
        throw new HttpError(400, 'Choose a wallet and assign exactly six crew before locking orders.');
      }
      const now = Date.now();
      const night = await store.daily(now);
      if (!night || night.date !== calloutId) throw new HttpError(409, 'Refresh to load the current night.');
      const territoryId = plotId(parcel) ?? undefined;
      if (purpose === 'claim') {
        if (!territoryId || typeof expeditionId !== 'string' || !UUID.test(expeditionId)) {
          throw new HttpError(400, 'An expedition and parcel are required for a claim.');
        }
        await store.confirmExpedition(night, playerId, territoryId, expeditionId, kills);
      }
      const challenge = issueChallenge({ playerId, calloutId: night.date, plan, purpose, now, deadline: night.closesAt,
        territoryId, expeditionId: typeof expeditionId === 'string' ? expeditionId : undefined });
      await store.challenges.insertOne(challenge);
      return { challengeId: challenge._id, message: challenge.message };
    }

    if (method === 'POST' && (path === '/nights/orders/confirm' || path === '/nights/claims/confirm')) {
      if (!store) throw new HttpError(503, 'Daily signing is unavailable.');
      const { challengeId, signature } = await body(request);
      if (typeof challengeId !== 'string' || !UUID.test(challengeId)) throw new HttpError(400, 'Invalid signing challenge.');
      const purpose = path.includes('/claims/') ? 'claim' : 'crew';
      const challenge = await store.challenges.findOne({ _id: challengeId, purpose });
      if (!challenge) throw new HttpError(404, 'Signing challenge not found.');
      if (!verifySignature(challenge, signature)) throw new HttpError(401, 'Wallet signature did not match this order.');
      const accepted = await store.acceptNight(challenge);
      if (purpose === 'claim') return accepted;
      return {
        ...accepted, seal: { ...accepted.seal, ownedPlots: await store.holdings(challenge.playerId) },
      };
    }

    if (method === 'POST' && path === '/nights/rewards/request') {
      if (!store) throw new HttpError(503, 'Receipt verification is unavailable.');
      const { playerId, partner: rawPartner, receipt: rawReceipt } = await body(request);
      const partner = partnerId(rawPartner);
      const receipt = transactionId(rawReceipt);
      if (typeof playerId !== 'string' || !publicKeyBytes(playerId) || !partner || !receipt) {
        throw new HttpError(400, 'Choose a partner and enter a public Solana transaction signature.');
      }
      const now = Date.now();
      const challenge = issueChallenge({
        playerId, partner, receipt, calloutId: receipt, purpose: 'reward', now, deadline: now + 90_000,
        plan: { gateCrew: 0, riverCrew: 0, trapCrew: 0, runners: 0 },
      });
      await store.challenges.insertOne(challenge);
      return { challengeId: challenge._id, message: challenge.message };
    }

    if (method === 'POST' && path === '/nights/rewards/confirm') {
      if (!store) throw new HttpError(503, 'Receipt verification is unavailable.');
      const { challengeId, signature } = await body(request);
      if (typeof challengeId !== 'string' || !UUID.test(challengeId)) throw new HttpError(400, 'Invalid signing challenge.');
      const challenge = await store.challenges.findOne({ _id: challengeId, purpose: 'reward' });
      if (!challenge) throw new HttpError(404, 'Signing challenge not found.');
      if (!verifySignature(challenge, signature)) throw new HttpError(401, 'Wallet signature did not match this receipt.');
      return { seal: await store.acceptReward(challenge) };
    }

    if (method === 'POST' && path === '/seals/request') {
      if (!store) throw new HttpError(503, 'Offline practice does not accept live seals.');
      const { playerId, calloutId, plan: rawPlan } = await body(request);
      const plan = parsePlan(rawPlan);
      if (typeof playerId !== 'string' || !publicKeyBytes(playerId) ||
          typeof calloutId !== 'string' || !CALLOUT_ID.test(calloutId) || !plan) {
        throw new HttpError(400, 'A callout ID, Solana wallet address, and defense plan are required.');
      }
      const now = Date.now();
      const callout = await store.requireOpen(calloutId, now, maxGapMs);
      const challenge = issueChallenge({ calloutId, playerId, plan, now, deadline: callout.sealDeadline });
      await store.challenges.insertOne(challenge);
      return { challengeId: challenge._id, message: challenge.message, expiresAt: new Date(challenge.expiresAt).toISOString() };
    }

    if (method === 'POST' && path === '/seals/confirm') {
      if (!store) throw new HttpError(503, 'Offline practice does not accept live seals.');
      const { challengeId, signature } = await body(request);
      if (typeof challengeId !== 'string' || !UUID.test(challengeId)) throw new HttpError(400, 'Invalid signing challenge.');
      const challenge = await store.challenges.findOne({ _id: challengeId });
      if (!challenge || challenge.purpose) throw new HttpError(404, 'Signing challenge not found.');
      if (!verifySignature(challenge, signature)) throw new HttpError(401, 'Wallet signature did not match this defense.');
      return store.accept(challenge, maxGapMs);
    }

    throw new HttpError(404, 'Route not found.');
  }

  return (request: IncomingMessage, response: ServerResponse): void => {
    // Only the single-use message requests can be made by the local Mac page.
    const origin = request.headers.origin;
    if (origin && /^http:\/\/127\.0\.0\.1:\d{1,5}$/.test(origin) &&
        (request.url==='/island/request' || request.url==='/nights/rewards/request')) {
      response.setHeader('Access-Control-Allow-Origin',origin);
      response.setHeader('Vary','Origin');
      if (request.method === 'OPTIONS') {
        response.writeHead(204,{'Access-Control-Allow-Headers':'Content-Type','Access-Control-Allow-Methods':'POST'});
        response.end();
        return;
      }
    }
    if (request.method === 'GET' && (request.url === '/favicon.ico' || request.url === '/mark.svg')) {
      response.writeHead(200, { 'content-type': 'image/svg+xml', 'cache-control': 'public, max-age=86400' });
      response.end(mark);
      return;
    }
    if (request.method === 'GET' && request.url === '/') {
      send(response, 200, { name: 'Bearicado Island', market: 'CoinGecko', health: '/health' });
      return;
    }
    void route(request).then((result) => send(response, 200, result)).catch((error: unknown) => {
      if (error instanceof HttpError) {
        send(response, error.status, { error: error.message });
      } else {
        console.error('Request failed:', (error as Error).message);
        send(response, 500, { error: 'Bearicado Island could not complete this request.' });
      }
    });
  };
}
