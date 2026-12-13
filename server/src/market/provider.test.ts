import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadConfig } from '../config.ts';
import { islandFeed } from './island.ts';
import { provider } from './provider.ts';
import { marketTiming } from './recorder.ts';

const end = '2027-01-01T00:00:00Z';
const key = 'unit-test-value';
const env = { COINGECKO_PLAN: 'pro', COINGECKO_KEY: key, COINGECKO_PRO_UNTIL: end, MONGODB_URI: 'mongodb://localhost' };

test('temporary Analyst access expires between requests, including the polling policy', () => {
  const config = loadConfig(env);
  const before = provider(config, Date.parse(end)-1);
  const after = provider(config, Date.parse(end));
  assert.equal(before.base, 'https://pro-api.coingecko.com/api/v3');
  assert.equal(before.headers.get('x-cg-pro-api-key'), key);
  assert.equal(before.headers.has('x-cg-demo-api-key'), false);
  assert.equal(after.base, 'https://api.coingecko.com/api/v3');
  assert.equal(after.headers.has('x-cg-pro-api-key'), false);
  assert.equal(after.headers.has('x-cg-demo-api-key'), false);
  assert.equal(marketTiming(before.plan).pollMs, 30000);
  assert.equal(marketTiming(after.plan).pollMs, 300000);
  assert.equal(provider({marketPlan:'demo',marketKey:key}).headers.get('x-cg-demo-api-key'),key);
  assert.throws(() => loadConfig({...env,COINGECKO_PRO_UNTIL:'tomorrow'}),/UTC/);
});

test('one authenticated request supplies concurrent clients and handles a new low before 24h stats update', async () => {
  let calls=0;
  const quote = islandFeed({marketPlan:'pro',marketKey:key},async (url,init) => {
    calls++;
    assert.equal(String(url),'https://pro-api.coingecko.com/api/v3/coins/markets?vs_currency=usd&ids=solana&sparkline=false');
    assert.equal(init?.redirect,'error');
    assert.equal(new Headers(init?.headers).get('x-cg-pro-api-key'), key);
    return Response.json([{id:'solana',current_price:57.09,low_24h:57.29,high_24h:58.29,last_updated:new Date().toISOString()}]);
  });
  const [a,b] = await Promise.all([quote(),quote()]);
  assert.deepEqual(a,b);
  assert.equal(a.low,57.09);
  assert.equal(a.kind,'calm');
  assert.equal(JSON.stringify(a).includes(key),false);
  assert.equal(calls,1);
});

test('expired access never sends the retired credential on a public request',async () => {
  const quote = islandFeed({marketPlan:'pro',marketKey:key,proUntil:1},async (url,init) => {
    assert.equal(new URL(String(url)).hostname,'api.coingecko.com');
    assert.deepEqual([...new Headers(init?.headers).keys()],['accept']);
    return Response.json([{id:'solana',current_price:47,low_24h:46,high_24h:50,last_updated:new Date().toISOString()}]);
  });
  assert.equal((await quote()).kind,'red');
});
