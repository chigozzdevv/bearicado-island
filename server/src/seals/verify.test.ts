import assert from 'node:assert/strict';
import { test } from 'node:test';
import { testWallet } from './testWallet.ts';
import { issueChallenge, parsePlan, publicKeyBytes, verifySignature } from './verify.ts';

const plan = { gateCrew: 2, riverCrew: 1, trapCrew: 1, runners: 2 };

test('a real Ed25519 signature binds the wallet to the exact crew plan and challenge', () => {
  const wallet = testWallet();
  assert.deepEqual(publicKeyBytes(wallet.address), wallet.bytes);
  const args = { calloutId: 'sol-1796083200000', playerId: wallet.address, plan, now: 100, deadline: 60_100 };
  const challenge = issueChallenge(args);
  assert.equal(challenge.expiresAt, args.deadline);
  const signature = wallet.sign(challenge.message);
  assert.equal(verifySignature(challenge, signature), true);
  assert.equal(verifySignature(issueChallenge(args), signature), false);
  assert.equal(verifySignature({ ...challenge, message: challenge.message.replace('Gate crew: 2', 'Gate crew: 3') }, signature), false);
  assert.equal(verifySignature(challenge, `${signature.slice(0, -2)}--`), false);
});

test('plans accept only the named nonnegative assignments within the crew budget', () => {
  assert.deepEqual(parsePlan(plan), plan);
  assert.equal(parsePlan({ ...plan, gateCrew: 3 }), null);
  assert.equal(parsePlan({ ...plan, trapCrew: -1 }), null);
  assert.equal(parsePlan({ ...plan, forged: true }), null);
  assert.equal(publicKeyBytes('O0Il'), null);
});
