import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseQuote } from './coingecko.ts';

test('quotes preserve the provider timestamp and refuse stale or missing observations', () => {
  const now = 1796083200000;
  const at = now - 5_000;
  assert.deepEqual(parseQuote({ solana: { usd: 57.01, last_updated_at: at / 1000 } }, now), { at, usd: 57.01 });
  assert.throws(() => parseQuote({ solana: { usd: 57.01, last_updated_at: at / 1000 - 600 } }, now), /freshness/);
  assert.throws(() => parseQuote({ solana: { usd: 57.01 } }, now), /valid SOL quote/);
});
