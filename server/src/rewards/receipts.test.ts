import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { test } from 'node:test';
import { qualifies, rewards, transactionId, verifyReceipt } from './receipts.ts';

const owner = 'player';
const signature = '1'.repeat(64);
const sol = 'So11111111111111111111111111111111111111112';
const msol = 'mSoLzYCxHdYgdzU16g5QSh3i5K3z3KZK7ytfqcJm7So';
const alphabet = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';

function instruction(name: string): string {
  const code = createHash('sha256').update(`global:${name}`).digest().subarray(0, 8);
  let bits = BigInt(`0x${code.toString('hex')}`);
  let encoded = '';
  while (bits > 0n) {
    encoded = alphabet[Number(bits % 58n)] + encoded;
    bits /= 58n;
  }
  for (const byte of code) {
    if (byte !== 0) break;
    encoded = '1' + encoded;
  }
  return encoded;
}

function fixture(partner: keyof typeof rewards, operation: string) {
  return {
    transaction: {
      signatures: [signature],
      message: {
        accountKeys: [{ pubkey: owner, signer: true }],
        instructions: [{ programId: rewards[partner].program, data: instruction(operation) }],
      },
    },
    meta: {
      err: null as unknown, fee: 5_000, preBalances: [7_000_000], postBalances: [6_995_000],
      preTokenBalances: [{ mint: sol, owner, uiTokenAmount: { amount: '2000000' } }],
      postTokenBalances: [{ mint: msol, owner, uiTokenAmount: { amount: '1800000' } }],
    },
  };
}

test('Jupiter receipts require successful v6 swap and distinct debit and credit', () => {
  const receipt = fixture('jupiter', 'route');
  assert.ok(qualifies(receipt, 'jupiter', owner, signature));
  assert.ok(!qualifies(receipt, 'marinade', owner, signature));
  assert.ok(!qualifies(receipt, 'jupiter', 'another-wallet', signature));
  assert.ok(!qualifies(receipt, 'jupiter', owner, signature + '5'));
  receipt.meta.postTokenBalances = [];
  assert.ok(!qualifies(receipt, 'jupiter', owner, signature));
  receipt.meta.err = { InstructionError: [0, 'InvalidAccountData'] };
  assert.ok(!qualifies(receipt, 'jupiter', owner, signature));
});

test('Current Jupiter instructions work inside finalized version-one transactions', async t => {
  for (const action of ['route_v2','shared_accounts_route_v2','exact_out_route_v2','shared_accounts_exact_out_route_v2']) {
    assert.ok(qualifies(fixture('jupiter',action),'jupiter',owner,signature));
  }
  let params: unknown[]=[];
  t.mock.method(globalThis,'fetch',async (_url: string, init: RequestInit) => {
    params=JSON.parse(String(init.body)).params;
    return Response.json({result:{...fixture('jupiter','shared_accounts_route_v2'),version:1}});
  });
  await verifyReceipt('jupiter',owner,signature);
  assert.deepEqual(params,[signature,{encoding:'jsonParsed',commitment:'finalized',maxSupportedTransactionVersion:1}]);
});

test('Marinade receipts require a deposit instruction and mSOL credited to the signing wallet', () => {
  const receipt = fixture('marinade', 'deposit');
  assert.ok(qualifies(receipt, 'marinade', owner, signature));
  receipt.meta.postTokenBalances[0].owner = 'another-wallet';
  assert.ok(!qualifies(receipt, 'marinade', owner, signature));
  assert.ok(!qualifies(fixture('marinade', 'liquid_unstake'), 'marinade', owner, signature));
  assert.equal(transactionId(signature), signature);
  assert.equal(transactionId(signature.slice(1)), null);
});
