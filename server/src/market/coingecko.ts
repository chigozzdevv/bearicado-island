import { provider, type Access } from './provider.ts';
import type { Price, Quote } from './types.ts';

export const MAX_PRICE_AGE_MS = 4 * 60_000;

export function parseQuote(input: unknown, now: number): Quote {
  const sol = (input as { solana?: { usd?: unknown; last_updated_at?: unknown } } | null)?.solana;
  if (typeof sol?.usd !== 'number' || !Number.isFinite(sol.usd) || sol.usd <= 0 ||
      typeof sol.last_updated_at !== 'number' || !Number.isSafeInteger(sol.last_updated_at)) {
    throw new Error('CoinGecko did not return a valid SOL quote.');
  }
  const at = sol.last_updated_at * 1000;
  if (at > now + 15_000 || now - at > MAX_PRICE_AGE_MS) {
    throw new Error('CoinGecko SOL quote was outside the freshness window.');
  }
  return { at, usd: sol.usd };
}

export function coinGecko(config: Access) {
  async function get(path: string): Promise<unknown> {
    const {base, headers} = provider(config);
    const response = await fetch(`${base}${path}`, { headers, redirect: 'error', signal: AbortSignal.timeout(8_000) });
    if (!response.ok) throw new Error(`CoinGecko returned HTTP ${response.status}.`);
    return response.json();
  }

  return {
    async quote(): Promise<Price> {
      const result = await get('/simple/price?ids=solana&vs_currencies=usd&include_last_updated_at=true');
      return { ...parseQuote(result, Date.now()), coin: 'solana', kind: 'live' };
    },
    async history(): Promise<Price[]> {
      const result = await get('/coins/solana/market_chart?vs_currency=usd&days=9') as { prices?: unknown; total_volumes?: unknown };
      if (!Array.isArray(result.prices)) throw new Error('CoinGecko did not return hourly baseline inputs.');
      const volumes = new Map<number, number>();
      if (Array.isArray(result.total_volumes)) {
        for (const row of result.total_volumes) {
          if (Array.isArray(row) && Number.isSafeInteger(row[0]) && Number.isFinite(row[1]) && row[1] > 0) {
            volumes.set(row[0], row[1]);
          }
        }
      }
      return result.prices.flatMap((row): Price[] => {
        if (!Array.isArray(row) || row.length < 2) return [];
        const [at, usd] = row as unknown[];
        if (typeof at !== 'number' || !Number.isSafeInteger(at) ||
            typeof usd !== 'number' || !Number.isFinite(usd) || usd <= 0) return [];
        const volume = volumes.get(at);
        return [{ at, usd, kind: 'history', coin: 'solana', ...(volume === undefined ? {} : { volume }) }];
      });
    },
  };
}
