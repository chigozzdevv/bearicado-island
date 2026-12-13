import type { Config } from '../config.ts';
import type { CalloutStore } from '../db/store.ts';
import { activePlan } from './provider.ts';
import type { IslandFeed } from './island.ts';
import { coinGecko } from './coingecko.ts';

export function marketTiming(plan: Config['marketPlan']): { pollMs: number; maxGapMs: number } {
  return plan === 'pro'
    ? { pollMs: 30_000, maxGapMs: 4 * 60_000 }
    : { pollMs: 5 * 60_000, maxGapMs: 15 * 60_000 };
}

export function startRecorder(config: Config, store: CalloutStore, feed?: IslandFeed): () => Promise<void> {
  const market = coinGecko(config);
  const baselineInterval = 3 * 60 * 60_000;
  let lastBaselineAt = -Infinity;
  let stopped = false;
  let timer: NodeJS.Timeout | undefined;

  async function record(): Promise<void> {
    const { pollMs, maxGapMs } = marketTiming(activePlan(config));
    if (Date.now() - lastBaselineAt >= baselineInterval) {
      lastBaselineAt = Date.now();
      try {
        await store.addHistory(await market.history());
      } catch (error) {
        console.warn('SOL baseline update failed:', (error as Error).message);
      }
    }
    try {
      // Keep the historical cadence independent of the number of stream updates.
      const tick = feed?.peek();
      const quote = tick && Date.now() - tick.at * 1000 <= 45_000
        ? { coin: 'solana' as const, kind: 'live' as const, at: tick.at * 1000, usd: tick.price }
        : await market.quote();
      await store.record(quote, Date.now(), maxGapMs);
    } catch (error) {
      console.warn('SOL price update failed:', (error as Error).message);
    }
    if (!stopped) timer = setTimeout(() => { active = record(); }, pollMs);
  }

  let active = record();
  return async () => {
    stopped = true;
    clearTimeout(timer);
    await active;
  };
}
