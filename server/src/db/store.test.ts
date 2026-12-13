import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { test } from 'node:test';
import { DAY_MS } from '../callouts/engine.ts';
import { handler } from '../http.ts';
import { testWallet } from '../seals/testWallet.ts';
import { connect } from './client.ts';

const uri = process.env.BEARRICADE_TEST_MONGO_URI;

test('Mongo-backed HTTP flow verifies seals, resists retries, closes on breach, and serves the recorded raid', {
  skip: !uri && 'Set BEARRICADE_TEST_MONGO_URI to an isolated MongoDB replica set.',
}, async () => {
  const storage = await connect({ host: '127.0.0.1', port: 8080, trainingOnly: false,
    mongoUri: uri!, mongoDb: `bearricade_test_${randomUUID().replaceAll('-', '')}`, marketKey: '', marketPlan: 'pro' });
  const maxGapMs = 240_000;
  const server = createServer(handler(storage.store, maxGapMs));
  try {
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    const address = server.address();
    assert.ok(address && typeof address === 'object');
    const base = `http://127.0.0.1:${address.port}`;
    const now = Date.now();
    const price = (at: number, usd: number) => ({ coin: 'solana' as const, kind: 'live' as const, at, usd });
    await storage.store.record(price(now - 60_000, 60), now - 60_000, maxGapMs);
    await storage.store.record(price(now, 58), now, maxGapMs);
    await storage.store.record(price(now, 22), now, maxGapMs);
    const current = await fetch(`${base}/callouts/current`).then((response) => response.json());
    assert.equal(current.callout.state, 'warning');
    assert.equal(current.price.usd, 58);

    const post = (path: string, data: unknown) => fetch(`${base}${path}`, {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(data),
    });
    const plan = { gateCrew: 2, riverCrew: 1, trapCrew: 0, runners: 1 };
    const challenge = async (wallet: ReturnType<typeof testWallet>) => {
      const response = await post('/seals/request', { playerId: wallet.address, calloutId: current.callout.id, plan });
      assert.equal(response.status, 200);
      return response.json();
    };
    const wallet = testWallet();
    const first = await challenge(wallet);
    const second = await challenge(wallet);
    const lateWallet = testWallet();
    const late = await challenge(lateWallet);

    const forged = await post('/seals/confirm', { challengeId: first.challengeId, signature: lateWallet.sign(first.message) });
    assert.equal(forged.status, 401);
    const confirmation = { challengeId: first.challengeId, signature: wallet.sign(first.message) };
    const replies = await Promise.all([post('/seals/confirm', confirmation), post('/seals/confirm', confirmation)]);
    assert.deepEqual(replies.map((response) => response.status), [200, 200]);
    const results = await Promise.all(replies.map((response) => response.json()));
    assert.deepEqual(results.map((result) => result.replayed).sort(), [false, true]);
    assert.deepEqual(results[0].seal, results[1].seal);
    assert.deepEqual(results[0].seal.plan, plan);
    const duplicate = await post('/seals/confirm', { challengeId: second.challengeId, signature: wallet.sign(second.message) });
    assert.equal(duplicate.status, 409);

    await storage.store.record(price(now + 35_000, 55.0), now + 35_000, maxGapMs);
    const blocked = await post('/seals/confirm', { challengeId: late.challengeId, signature: lateWallet.sign(late.message) });
    assert.equal(blocked.status, 409);
    await storage.store.record(price(now + 65_000, 54.5), now + 65_000, maxGapMs);
    await storage.store.record(price(now + DAY_MS, 54.8), now + DAY_MS, DAY_MS * 2);
    const raid = await fetch(`${base}/raids/${current.callout.id}`).then((response) => response.json());
    const replay = await fetch(`${base}/replays/sol`).then((response) => response.json());
    assert.equal(raid.mode, 'live');
    assert.equal(raid.encounter, 'gate_and_river');
    assert.equal(replay.mode, 'historical');
    assert.equal(replay.seed, raid.seed);
  } finally {
    if (server.listening) await new Promise<void>((resolve) => server.close(() => resolve()));
    await storage.db.dropDatabase();
    await storage.client.close();
  }
});

test('daily orders require six crew and a signed thaw claim is scoped to that wallet', {
  skip: !uri && 'Set BEARRICADE_TEST_MONGO_URI to an isolated MongoDB replica set.',
}, async () => {
  const storage = await connect({ host: '127.0.0.1', port: 8080, trainingOnly: false,
    mongoUri: uri!, mongoDb: `bearicado_daily_test_${randomUUID().replaceAll('-', '')}`, marketKey: '', marketPlan: 'demo' });
  const server = createServer(handler(storage.store, 15 * 60_000));
  try {
    const cutoff = Math.floor(Date.now() / DAY_MS) * DAY_MS;
    // Synthetic prices exercise eligibility and immutability in an isolated test database.
    await storage.store.addHistory(Array.from({ length: 24 }, (_, index) => ({
      at: cutoff - DAY_MS + index * 3_600_000, coin: 'solana', kind: 'history',
      usd: index === 11 ? 90 : index === 23 ? 98 : 100,
    })));
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    const address = server.address();
    assert.ok(address && typeof address === 'object');
    const base = `http://127.0.0.1:${address.port}`;
    const { night } = await fetch(`${base}/nights/current`).then((response) => response.json());
    assert.deepEqual(night.waveSizes, [3, 3]);
    assert.equal(night.thaw, true);
    await storage.store.addHistory([{ at: cutoff - 100, coin: 'solana', kind: 'live', usd: 89 }]);
    assert.deepEqual((await fetch(`${base}/nights/current`).then((response) => response.json())).night, night);
    const post = (path: string, data: unknown) => fetch(`${base}/${path}`, {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(data),
    });
    const wallet = testWallet();
    const other = testWallet();
    const plan = { gateCrew: 3, riverCrew: 2, trapCrew: 0, runners: 1 };
    const request = { playerId: wallet.address, calloutId: night.date, plan };
    assert.equal((await post('nights/orders/request', { ...request, plan: { ...plan, gateCrew: 2 } })).status, 400);
    assert.equal((await post('nights/claims/request', request)).status, 400);
    const challenge = await post('nights/orders/request', request).then((response) => response.json());
    assert.match(challenge.message, /Gate crew: 3\nRiver crew: 2\nSupply runners: 1/);
    const approval = { challengeId: challenge.challengeId, signature: wallet.sign(challenge.message) };
    assert.equal((await post('nights/claims/confirm', approval)).status, 404);
    assert.equal((await post('nights/orders/confirm', { ...approval, signature: other.sign(challenge.message) })).status, 401);
    const responses = await Promise.all([post('nights/orders/confirm', approval), post('nights/orders/confirm', approval)]);
    const confirmations = await Promise.all(responses.map((response) => response.json()));
    assert.deepEqual(confirmations[0].seal.plan, plan);
    assert.deepEqual(confirmations.map((result) => result.replayed).sort(), [false, true]);
    const duplicate = await post('nights/orders/request', request).then((response) => response.json());
    assert.equal((await post('nights/orders/confirm', { challengeId: duplicate.challengeId, signature: wallet.sign(duplicate.message) })).status, 409);
    const orderPermit = confirmations[0].seal.orderPermit;
    const start = (owner: string, territoryId: string, permit = orderPermit) =>
      post('territories/expeditions', { playerId: owner, date: night.date, territoryId, orderPermit: permit });
    assert.equal((await start(wallet.address, 'ridge')).status, 409);
    assert.equal((await start(other.address, 'river')).status, 409);
    assert.equal((await start(wallet.address, 'river', 'wrong-permit')).status, 403);
    async function claimParcel(owner: typeof wallet, parcel: string, kills: number, permit = orderPermit) {
      const opened = await start(owner.address, parcel, permit);
      assert.equal(opened.status, 200);
      const { expeditionId } = await opened.json();
      const intent = { playerId: owner.address, calloutId: night.date, territoryId: parcel, expeditionId, kills };
      assert.equal((await post('nights/claims/request', intent)).status, 409);
      await storage.store.expeditions.updateOne({ permit: expeditionId }, { $set: { openedAt: Date.now() - 60_000 } });
      assert.equal((await post('nights/claims/request', { ...intent, kills: kills + 1 })).status, 409);
      const claim = await post('nights/claims/request', intent).then((response) => response.json());
      assert.match(claim.message, /Land: (120|196) m²/);
      const signature = owner.sign(claim.message);
      const accepted = await post('nights/claims/confirm', { challengeId: claim.challengeId, signature });
      assert.equal(accepted.status, 200);
      const acceptedBody = await accepted.json();
      assert.equal(acceptedBody.seal.territoryId, parcel);
      const repeat = await post('nights/claims/confirm', { challengeId: claim.challengeId, signature });
      assert.equal((await repeat.json()).replayed, true);
    }
    await claimParcel(wallet, 'river', 11);
    await claimParcel(wallet, 'ridge', 9);
    const otherChallenge = await post('nights/orders/request', { ...request, playerId: other.address }).then((response) => response.json());
    const signedOther = await post('nights/orders/confirm', {
      challengeId: otherChallenge.challengeId, signature: other.sign(otherChallenge.message),
    }).then((response) => response.json());
    await claimParcel(other, 'river', 11, signedOther.seal.orderPermit);
    const response = await fetch(`${base}/territories/standings?wallet=${wallet.address}`).then((result) => result.json());
    assert.deepEqual(response.entries.map((row: { area: number }) => row.area), [316, 120]);
    assert.deepEqual(new Set(response.owned), new Set(['river', 'ridge']));
    assert.ok(!JSON.stringify(response.entries).includes(wallet.address));
  } finally {
    if (server.listening) await new Promise<void>((resolve) => server.close(() => resolve()));
    await storage.db.dropDatabase();
    await storage.client.close();
  }
});
