import { conditions } from '../market/island.ts';
import type { Price } from '../market/types.ts';

const DAY = 86_400_000;
const HOUR = 3_600_000;

export interface DailyNight {
  _id: string;
  date: string;
  cutoff: number;
  closesAt: number;
  closeUsd: number;
  highUsd: number;
  dropPct: number;
  recoveryPct: number;
  rangePct: number;
  thaw: boolean;
  fronts: 'gate' | 'both';
  waveSizes: number[];
  oldRed: boolean;
  volumeSurge: boolean;
  source: 'CoinGecko';
}

export function midnight(now: number): number {
  return Math.floor(now / DAY) * DAY;
}

export function nightId(now: number): string {
  return new Date(midnight(now)).toISOString().slice(0, 10);
}

export function buildNight(cutoff: number, prices: Price[]): DailyNight | null {
  const start = cutoff - DAY;
  const rows = prices.filter(({ at }) => at >= start && at < cutoff).sort((a, b) => a.at - b.at);
  const first = rows[0];
  const close = rows.at(-1);
  if (!first || !close || rows.length < 12 || first.at - start > 1.5 * HOUR ||
      cutoff - close.at > 1.5 * HOUR || rows.some((row, i) => i > 0 && row.at - rows[i - 1].at > 2 * HOUR)) return null;

  const highUsd = Math.max(...rows.map((row) => row.usd));
  const lowUsd = Math.min(...rows.map((row) => row.usd));
  const dropPct = 100 * (highUsd - close.usd) / highUsd;
  const recoveryPct = 100 * (close.usd - lowUsd) / lowUsd;
  const weather = conditions(dropPct, recoveryPct);
  const tier = { storm: 3, red: 2, frost: 1, calm: 0, thaw: 0 }[weather];
  const latestVolume = rows.findLast((price) => price.volume !== undefined);
  const dailyVolumes: number[] = [];
  if (latestVolume?.volume) {
    const volumes = prices.filter((price) => price.volume !== undefined);
    for (let ago = 1; ago <= 7; ago++) {
      const target = latestVolume.at - ago * DAY;
      const closest = volumes.reduce<Price | undefined>((best, point) =>
        !best || Math.abs(point.at - target) < Math.abs(best.at - target) ? point : best, undefined);
      if (closest?.volume && Math.abs(closest.at - target) <= HOUR) dailyVolumes.push(closest.volume);
    }
  }
  const volumeSurge = Boolean(latestVolume?.volume && dailyVolumes.length === 7 &&
    latestVolume.volume >= 1.5 * dailyVolumes.reduce((sum, volume) => sum + volume, 0) / 7);
  const date = nightId(cutoff);
  return {
    _id: date, date, cutoff, closesAt: cutoff + DAY, closeUsd: close.usd, highUsd, dropPct, recoveryPct,
    rangePct: 100 * (highUsd - lowUsd) / lowUsd, thaw: weather === 'thaw',
    fronts: tier >= 2 ? 'both' : 'gate', waveSizes: Array<number>(tier + 2).fill(tier + 3 + Number(volumeSurge)),
    oldRed: tier === 3, volumeSurge, source: 'CoinGecko',
  };
}
