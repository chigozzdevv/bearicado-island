import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { Price } from '../market/types.ts';
import { buildNight } from './daily.ts';

const cutoff = Date.parse('2026-12-11T00:00:00Z');
const hour = 3_600_000;

function fixture(close: number, low = close): Price[] {
  return Array.from({ length: 24 }, (_, i) => ({
    at: cutoff - (24 - i) * hour, coin: 'solana', kind: 'history',
    usd: i === 23 ? close : i === 5 ? low : 100,
  }));
}

test('drawdown changes both count and lanes, with Old Red reserved for the top tier', () => {
  for (const [close, waves, bears, fronts, oldRed] of [
    [98, 2, 3, 'gate', false], [97, 3, 4, 'gate', false],
    [95, 4, 5, 'both', false], [90, 5, 6, 'both', true],
  ] as const) {
    const night = buildNight(cutoff, fixture(close));
    assert.deepEqual(night?.waveSizes, Array(waves).fill(bears));
    assert.equal(night?.fronts, fronts);
    assert.equal(night?.oldRed, oldRed);
  }
});

test('thaw follows recovery from the low and ignores observations after UTC cutoff', () => {
  const prices = fixture(98, 92);
  prices.push({ at: cutoff, coin: 'solana', kind: 'live', usd: 8 });
  const night = buildNight(cutoff, prices);
  assert.equal(night?.closeUsd, 98);
  assert.equal(night?.thaw, true);
  assert.equal(buildNight(cutoff, prices.slice(2)), null);
});

test('only a complete volume baseline can add a bear per wave', () => {
  const prices = fixture(98);
  const current = prices.at(-1)!;
  current.volume = 150;
  const baseline: Price[] = Array.from({ length: 7 }, (_, i) => ({
    ...current, at: current.at - (i + 1) * 24 * hour, volume: 100,
  }));
  assert.deepEqual(buildNight(cutoff, [...prices, ...baseline])?.waveSizes, [4, 4]);
  assert.deepEqual(buildNight(cutoff, [...prices, ...baseline.slice(1)])?.waveSizes, [3, 3]);
});
