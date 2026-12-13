import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { once, EventEmitter } from 'node:events';
import WebSocket from 'ws';
import { islandFeed, type Quote } from './island.ts';
import { parseTick, startPrices } from './stream.ts';
import { attachRelay } from '../island/relay.ts';

const config = { marketPlan: 'pro', marketKey: 'server-only-test' } as const;
const identifier = JSON.stringify({ channel: 'CGSimplePrice' });
const snapshot = (t: number, price = 99) => Response.json([{
  id: 'solana', current_price: price, high_24h: 100, low_24h: 97, last_updated: new Date(t * 1000).toISOString(),
}]);
const tick = (t: number, p: number) => ({ c: 'C1', i: 'solana', vs: 'usd', p, t });

test('only timely, positive CoinGecko SOL/USD ticks are eligible', () => {
  const now = Math.floor(Date.now()/1000);
  const msg = tick(now, 96);
  assert.deepEqual(parseTick(msg), { price: 96, at: now });
  for (const change of [{i:'bitcoin'}, {vs:'eur'}, {c:'C2'}, {p:NaN}, {p:null}, {p:0}, {p:'1'}, {t:now+30}, {t:now-46}])
    assert.equal(parseTick({ ...msg, ...change }), undefined);
});

test('a late range seeds buffered prices, keeps extremes on recovery, then expires', async t => {
  const start = Math.floor(Date.now()/1000);
  t.mock.timers.enable({ apis: ['Date'], now: start * 1000 });
  let requests = 0;
  const feed = islandFeed(config, async () => ++requests === 1 ? snapshot(start-20) : Response.error());
  const seen: Quote[] = [];
  feed.subscribe(q => seen.push(q));
  feed.accept({price: 93, at: start-10});
  assert.equal(feed.peek(), undefined);
  assert.equal((await feed()).kind, 'storm');
  feed.accept({price: 98, at: start-4});
  feed.accept({price: 92, at: start-5});
  assert.deepEqual(seen.map(q => q.kind), ['storm','thaw']);
  assert.equal(seen[1].low, 93);
  t.mock.timers.tick(32000);
  await feed();
  assert.equal(requests, 1);
  t.mock.timers.tick(16000);
  await feed();
  assert.equal(requests, 2);
  t.mock.timers.tick(901000);
  feed.accept({price: 88, at: start+949});
  await assert.rejects(feed(), /unavailable/);
  assert.equal(seen.length, 2);
});

test('one authenticated upstream, fresh snapshots and server-only broadcasts to two players', { timeout: 5500 }, async t => {
  const start = Math.floor(Date.now()/1000);
  const feed = islandFeed(config, async () => snapshot(start-10));
  const server = createServer();
  const detach = attachRelay(server,feed);
  const upstream = Object.assign(new EventEmitter(), { send: (msg:string) => commands.push(JSON.parse(msg)), terminate: () => {} });
  const commands: { command: string; identifier: string; data: string }[] = [];
  let count = 0;
  const stop = startPrices(config,feed, key => {
    assert.equal(key,config.marketKey);
    count++;
    return upstream as unknown as WebSocket;
  });
  const clients: WebSocket[] = [];
  t.after(() => { stop(); detach(); for (const peer of clients) peer.terminate(); server.close(); });
  await feed();
  server.listen(0, '127.0.0.1');
  await once(server,'listening');
  const address = server.address();
  assert.ok(address && typeof address !== 'string');
  for (let i=0; i<2; i++) {
    const peer: WebSocket = new WebSocket('ws://127.0.0.1:' + address.port + '/island/stream');
    clients.push(peer);
    const [first]: Buffer[] = await once(peer, 'message');
    assert.equal(JSON.parse(first.toString()).price, 99);
  }
  const send = (data: unknown) => upstream.emit('message',Buffer.from(JSON.stringify(data)));
  send({type:'welcome'});
  send({type:'confirm_subscription',identifier});
  assert.equal(count,1);
  assert.deepEqual(commands[0], {command:'subscribe',identifier});
  assert.deepEqual(JSON.parse(commands[1].data),{coin_id:['solana'],vs_currencies:['usd'],action:'set_tokens'});
  const messages = clients.map(client => once(client,'message'));
  send(tick(start-11,88));
  send(tick(start,95));
  for (const [buffer] of await Promise.all(messages)) {
    assert.equal(buffer.toString().includes(config.marketKey),false);
    const q=JSON.parse(buffer.toString());
    assert.equal(q.kind,'red');
    assert.deepEqual(q,await feed());
  }
});

test('a silent feed reconnects with backoff and retires the Pro key at the access boundary', t => {
  const now = Date.now();
  t.mock.timers.enable({apis:['Date','setInterval','setTimeout'],now});
  const access = {...config,proUntil:now+31000};
  const feed = islandFeed(access, async () => snapshot(Math.floor(now/1000)));
  let opens=0, closes=0;
  const stop=startPrices(access, feed, () => {
    opens++;
    const sock=Object.assign(new EventEmitter(),{terminate:()=>{closes++;sock.emit('close');}});
    return sock as unknown as WebSocket;
  });
  t.after(stop);
  t.mock.timers.tick(20000);
  assert.equal(closes,1);
  assert.equal(opens,1);
  t.mock.timers.tick(5000);
  assert.equal(opens,2);
  t.mock.timers.tick(6000);
  assert.equal(closes,2);
  t.mock.timers.tick(120000);
  assert.equal(opens,2);
});
