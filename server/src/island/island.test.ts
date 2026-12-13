import { test } from 'node:test';
import { randomUUID } from 'node:crypto';
import { createServer } from 'node:http';
import { once } from 'node:events';
import { addresses, ledger, type Land } from './chain.ts';
import { handler } from '../http.ts';
import assert from 'node:assert/strict';
import { MongoClient } from 'mongodb';
import { testWallet } from '../seals/testWallet.ts';
import { verifySignature } from '../seals/verify.ts';
import { conditions, islandQuote } from '../market/island.ts';
import { alertChange } from './push.ts';
import { challengeFor, identity } from './identity.ts';

const origin = 'https://bearicado.termbook.xyz';
const uri = process.env.BEARRICADE_TEST_MONGO_URI;

test('Android wallet validation gets the exact Digital Asset Links media type and release identity', async () => {
  const server = createServer(handler(null, 0));
  server.listen(0, '127.0.0.1');
  try {
    await once(server, 'listening');
    const address = server.address();
    assert.ok(address && typeof address === 'object');
    const response = await fetch(`http://127.0.0.1:${address.port}/.well-known/assetlinks.json`, { redirect: 'error' });
    assert.equal(response.status, 200);
    assert.equal(response.headers.get('content-type'), 'application/json');
    const links = await response.json();
    assert.ok(Array.isArray(links));
    const app = links.find(link => link.target?.package_name === 'com.bearricade.app');
    assert.equal(app?.target.namespace, 'android_app');
    assert.ok(app.relation.includes('delegate_permission/common.handle_all_urls'));
    assert.match(app.target.sha256_cert_fingerprints[0], /^(?:[0-9A-F]{2}:){31}[0-9A-F]{2}$/);
  } finally {
    await new Promise<void>(resolve => server.close(() => resolve()));
  }
});

test('Market bounds, ice takes priority over recovery and alerts respect downgrades', () => {
  const now = Date.now();
  const row = { id: 'solana', current_price: 95, high_24h: 100, low_24h: 88, last_updated: new Date(now).toISOString() };
  assert.equal(islandQuote([row],now).kind,'red');
  assert.equal(islandQuote([{...row,current_price:100.1}],now).high,100.1);
  assert.throws(() => islandQuote([row],now+901000));
  assert.throws(() => islandQuote([{...row,current_price:120}],now));
  assert.equal(conditions(2,3),'thaw');
  assert.equal(conditions(7,11),'storm');
  assert.equal(conditions(3,4),'frost');
  assert.equal(alertChange('red','red'),false);
  assert.equal(alertChange('storm','red'),false);
  assert.equal(alertChange('red','storm'),true);
  assert.equal(alertChange('red','thaw'),true);
  assert.equal(alertChange('red','calm'),false);
});

test('Wallet sign-in binds the origin and identity to a single-use nonce and cannot create territory', () => {
  const wallet = testWallet();
  const a = challengeFor(wallet.address,'',origin,Date.now());
  const b = challengeFor(wallet.address,'',origin,Date.now());
  assert.ok(a.message.includes(origin) && a.message.includes('Restore my Bearicado Island records.') && a.message.includes(wallet.address));
  assert.ok(verifySignature(a,wallet.sign(a.message)));
  assert.ok(!verifySignature(b,wallet.sign(a.message)));
  assert.throws(() => challengeFor(wallet.address,'river',origin,Date.now()));
  assert.throws(() => challengeFor(wallet.address,'','http://localhost',Date.now()));
});

test('Only finalized holdings survive restore, with one-use signatures and a single land ranking', {skip:!uri}, async () => {
  const client = await new MongoClient(uri!).connect();
  const db = client.db('bearicado_temp_'+randomUUID().replaceAll('-',''));
  try {
    const a = testWallet();
    const b = testWallet();
    const holdings: Land[] = [];
    let slot = 0;
    const store = identity(db,origin,async player => player === a.address ? true : null,{
      read:async player=>({claims:player===a.address?[...holdings]:[],slot:++slot}),
      plan:async()=>{throw Error('Not expected');}
    });
    const request = (parcel: string, playerId = a.address) => store.issue({playerId,parcel});
    const first = await request('');
    await assert.rejects(store.accept({challengeId:first.challengeId,signature:b.sign(first.message)}));
    const proof = {challengeId:first.challengeId,signature:a.sign(first.message)};
    const attempts = await Promise.allSettled([store.accept(proof),store.accept(proof)]);
    assert.equal(attempts.filter(r=>r.status === 'fulfilled').length,1);
    await assert.rejects(request('ridge'));
    await assert.rejects(request('river'));
    const sign = async (wallet = a) => {
      const c = await request('',wallet.address);
      return store.accept({challengeId:c.challengeId,signature:wallet.sign(c.message)});
    };
    const login = await sign();
    assert.equal(login.claims.length,0);
    await assert.rejects(store.plan({session:login.session,parcel:'ridge'}));
    await assert.rejects(store.sync({session:'bogus',claims:['river']}));
    for (const id of ['river','ridge','harbour','pass']) holdings.push(await addresses(a.address,id));
    assert.equal((await store.sync({session:login.session})).claims.length,4);
    assert.equal((await sign()).claims[0].mint,holdings[0].mint);
    assert.deepEqual((await store.standings()).entries.map(x=>x.area),[621]);
    for (const id of ['pine','cove','flats','wharf']) holdings.push(await addresses(a.address,id));
    assert.equal((await sign()).claims.length,8);
    assert.deepEqual((await store.standings()).entries.map(x=>x.area),[909]);
    const other = await sign(b);
    assert.equal(other.seeker,null);
    assert.equal(other.claims.length,0);
    holdings.length=0;
    assert.equal((await store.sync({session:login.session})).claims.length,0);
    assert.equal((await store.standings()).entries.length,0);
  } finally {
    await db.dropDatabase();
    await client.close();
  }
});

test('A transient Devnet limit retries once and returns only a complete finalized read', async () => {
  let count = 0;
  const http = createServer((req,res) => {
    req.resume();
    if (++count===1) {
      res.writeHead(429,{'retry-after':'0'});
      res.end();
      return;
    }
    const value = new Array(count===2?16:14).fill(null);
    if (count===4) value.push(null,null,{lamports:42});
    res.end(JSON.stringify({result:{value,context:{slot:21}}}));
  });
  http.listen(0,'127.0.0.1');
  await once(http,'listening');
  try {
    const address=http.address();
    assert.ok(address && typeof address==='object');
    const chain=ledger('http://127.0.0.1:'+address.port);
    const wallet=testWallet();
    assert.deepEqual(await chain.read(wallet.address),{slot:21,claims:[]});
    await assert.rejects(chain.read(wallet.address),/Incomplete account data/);
    assert.deepEqual(await chain.read(wallet.address,true),{slot:21,claims:[],balance:42});
    assert.equal(count,4);
  } finally {
    http.close();
  }
});
