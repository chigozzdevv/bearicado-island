import type { Quote } from '../market/types.ts';
import { liveRaid, type Raid } from '../raids/encounters.ts';

export const DAY_MS = 24 * 60 * 60_000;
const PREP_MS = 60 * 60_000;
const CONFIRM_MS = 20_000;
const DROP = 0.033;
const REARM_DROP = 0.025;

export interface Callout {
  _id: string;
  state: 'warning' | 'breach' | 'held' | 'raid';
  openedAt: number;
  sealDeadline: number;
  sealsClosedAt: number | null;
  endsAt: number;
  lastSampleAt: number;
  alertUsd: number;
  highUsd: number;
  thresholdUsd: number;
  firstLowAt: number | null;
  confirmedAt: number | null;
  troughUsd: number | null;
  raid?: Raid;
}

export interface CalloutView {
  id: string;
  state: Callout['state'];
  alertUsd: number;
  thresholdUsd: number;
  sealDeadline: string;
  endsAt: string;
  raid?: Raid;
}

export function calloutView(callout: Callout | null): CalloutView | null {
  if (!callout) return null;
  return {
    id: callout._id, state: callout.state, alertUsd: callout.alertUsd,
    thresholdUsd: callout.thresholdUsd,
    sealDeadline: new Date(Math.min(callout.sealDeadline, callout.sealsClosedAt ?? Infinity)).toISOString(),
    endsAt: new Date(callout.endsAt).toISOString(),
    ...(callout.raid && { raid: callout.raid }),
  };
}

export function chooseThreshold(price: number): number {
  const distance = price * DROP;
  const exact = price - distance;
  const rounded = Math.round(exact);
  const threshold = rounded >= 1 && Math.abs(rounded - exact) <= .25 * distance ? rounded - .05 : exact;
  return Math.max(.01, Math.round(threshold * 100) / 100);
}

function finish(callout: Callout): Callout {
  if (callout.confirmedAt === null || callout.troughUsd === null) {
    return { ...callout, state: 'held' };
  }
  const raid = liveRaid(callout._id, callout.thresholdUsd, callout.troughUsd);
  return { ...callout, state: 'raid', raid };
}

export function advanceCallout(callout: Callout, price: Quote, maxGapMs: number, observedAt = price.at): Callout {
  if (price.at <= callout.lastSampleAt || callout.state === 'raid' || callout.state === 'held') return callout;
  const gap = price.at - callout.lastSampleAt;
  const interruption = Math.max(0, gap - maxGapMs);
  const next: Callout = {
    ...callout, lastSampleAt: price.at, endsAt: callout.endsAt + interruption,
    firstLowAt: interruption > 0 ? null : callout.firstLowAt,
  };
  if (price.at > next.endsAt) return finish(next);
  if (price.usd <= next.thresholdUsd) {
    next.sealsClosedAt ??= Math.max(price.at, observedAt);
    if (next.firstLowAt === null) {
      next.firstLowAt = price.at;
      if (next.confirmedAt === null) next.troughUsd = price.usd;
    }
    next.troughUsd = Math.min(next.troughUsd ?? price.usd, price.usd);
    if (next.confirmedAt === null && price.at - next.firstLowAt >= CONFIRM_MS) {
      next.confirmedAt = price.at;
      next.state = 'breach';
    }
  } else if (next.confirmedAt === null) {
    next.firstLowAt = null;
    next.troughUsd = null;
  }
  return price.at === next.endsAt ? finish(next) : next;
}

export function nextCallout(input: {
  price: Quote; highUsd: number | null; armed: boolean; current: Callout | null;
  maxGapMs: number; observedAt: number;
}): { armed: boolean; current: Callout | null; changed: boolean } {
  const { price, highUsd, maxGapMs, observedAt, current } = input;
  const armed = input.armed || (highUsd !== null && price.usd >= highUsd * (1 - REARM_DROP));
  if (current?.state === 'warning' || current?.state === 'breach') {
    const next = advanceCallout(current, price, maxGapMs, observedAt);
    return { armed, current: next, changed: next !== current };
  }
  if (!armed || highUsd === null || price.usd > highUsd * (1 - DROP)) {
    return { armed, current, changed: false };
  }

  return {
    armed: false, changed: true,
    current: {
      _id: `sol-${price.at}`, state: 'warning', openedAt: price.at, alertUsd: price.usd, highUsd,
      sealDeadline: observedAt + PREP_MS, sealsClosedAt: null, endsAt: price.at + DAY_MS,
      thresholdUsd: chooseThreshold(price.usd), lastSampleAt: price.at,
      firstLowAt: null, confirmedAt: null, troughUsd: null,
    },
  };
}
