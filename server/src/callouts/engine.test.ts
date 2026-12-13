import assert from 'node:assert/strict';
import { test } from 'node:test';
import { advanceCallout, calloutView, chooseThreshold, DAY_MS, nextCallout } from './engine.ts';

const start = Date.UTC(2026, 11, 1);
const MAX_GAP = 240_000;

function opened() {
  const step = nextCallout({ price: { at: start, usd: 58 }, highUsd: 60, current: null,
    armed: true, maxGapMs: MAX_GAP, observedAt: start + 5_000 });
  assert.ok(step.current);
  return step.current;
}

test('a volatility alert fixes the price threshold and preparation deadline', () => {
  const alert = opened();
  assert.equal(alert.state, 'warning');
  assert.equal(alert.thresholdUsd, 55.95);
  assert.equal(alert.sealDeadline, start + 3_605_000);
  assert.equal(chooseThreshold(2.1), 2.03);
});

test('the first observed low closes prep and only a distinct subsequent low confirms the breach', () => {
  const first = { at: start + 100_000, usd: 55.70 };
  const low = advanceCallout(opened(), first, MAX_GAP, first.at + 5_000);
  assert.equal(low.state, 'warning');
  assert.equal(low.sealsClosedAt, first.at + 5_000);
  assert.equal(calloutView(low)?.sealDeadline, new Date(first.at + 5_000).toISOString());
  assert.equal(advanceCallout(low, first, MAX_GAP), low);
  const early = advanceCallout(low, { at: first.at + 10_000, usd: 55.50 }, MAX_GAP);
  assert.equal(early.state, 'warning');
  const breach = advanceCallout(early, { at: first.at + 30_000, usd: 54.2 }, MAX_GAP);
  assert.equal(breach.state, 'breach');
  const ended = advanceCallout(breach, { at: start + DAY_MS, usd: 55 }, DAY_MS * 2);
  assert.equal(ended.state, 'raid');
  assert.equal(ended.raid?.encounter, 'gate_and_river');
  assert.equal(ended.raid?.troughUsd, 54.2);
});

test('a lone low followed by recovery leaves the wall standing', () => {
  const low = advanceCallout(opened(), { at: start + 40_000, usd: 53 }, MAX_GAP);
  const recovered = advanceCallout(low, { at: start + 80_000, usd: 56 }, MAX_GAP);
  const ended = advanceCallout(recovered, { at: start + DAY_MS, usd: 57 }, DAY_MS * 2);
  assert.equal(ended.state, 'held');
  assert.equal(ended.raid, undefined);
});

test('a stale interval pauses settlement and cannot bridge confirmation samples', () => {
  const low = advanceCallout(opened(), { at: start + 30_000, usd: 55.7 }, MAX_GAP);
  const revived = advanceCallout(low, { at: start + 600_000, usd: 55.9 }, MAX_GAP);
  assert.equal(revived.state, 'warning');
  assert.equal(revived.troughUsd, 55.9);
  assert.equal(revived.endsAt, start + DAY_MS + 330_000);
});

test('a resolved callout does not immediately rearm against an ongoing slide', () => {
  const finished = { ...opened(), state: 'held' as const };
  const next = nextCallout({ price: { at: start + DAY_MS, usd: 54 }, highUsd: 59, armed: false,
    current: finished, maxGapMs: MAX_GAP, observedAt: start + DAY_MS });
  assert.equal(next.changed, false);
  assert.equal(next.armed, false);
});
