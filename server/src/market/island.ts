import { provider, type Access } from './provider.ts';
import { HttpError } from '../errors.ts';

export function conditions(drop: number, rise: number) {
  const epsilon = 1e-10;
  if (drop + epsilon >= 7) return 'storm';
  if (drop + epsilon >= 5) return 'red';
  if (drop + epsilon >= 3) return 'frost';
  return rise + epsilon >= 3 ? 'thaw' : 'calm';
}

// Shared snapshot for the Android game, widget and alert. Keep the provider timestamp.
export function islandQuote(input: unknown, now: number) {
  const row = Array.isArray(input) && input.find(item => item?.id === 'solana');
  const { current_price: price, high_24h: high, low_24h: low, last_updated } = row || {};
  const at = typeof last_updated === 'string' ? Date.parse(last_updated) : NaN;
  if (![price, high, low, at].every(Number.isFinite) || low <= 0 || high < low || price < low * 0.995 || price > high * 1.005 ||
      now - at > 900_000 || at > now + 60_000) throw new HttpError(503, 'SOL reading unavailable.');
  // The price can establish a new extreme one exchange tick before the rolling range catches up.
  const ceiling = Math.max(price, high);
  const floor = Math.min(price, low);
  return snapshot(price, ceiling, floor, Math.floor(at / 1000));
}

function snapshot(price: number, high: number, low: number, at: number) {
  return { price, high, low, at, kind: conditions(100 * (high-price)/high, 100 * (price-low)/low), source: 'CoinGecko' };
}

export type Quote = ReturnType<typeof islandQuote>;
export type Tick = Pick<Quote, 'price' | 'at'>;
export type IslandFeed = ReturnType<typeof islandFeed>;
const fresh = (at: number) => Date.now() - at * 1000 <= 900_000;

export function islandFeed(config: Access, load = fetch) {
  const listeners = new Set<(quote: Quote) => void>();
  let pending: Promise<void> | undefined;
  let last: Quote | undefined;
  let range: Quote | undefined;
  let ticks: Tick[] = [];
  let retry = 0;
  let streamingUntil = 0;

  function publish(next: Quote) {
    if (last && next.at <= last.at) return;
    last = next;
    for (const notify of listeners) notify(next);
  }

  // SimplePrice has no rolling high or low. Start with /coins/markets
  // and include every new extreme since that snapshot, even on a rebound.
  function merge() {
    if (!range || !fresh(range.at)) return;
    const latest = ticks.at(-1);
    if (!latest) return publish(range);
    let { high, low } = range;
    for (const tick of ticks) {
      high = Math.max(high, tick.price);
      low = Math.min(low, tick.price);
    }
    publish(snapshot(latest.price, high, low, latest.at));
  }

  function accept(tick: Tick) {
    if (tick.at <= Math.max(last?.at ?? 0, ticks.at(-1)?.at ?? 0)) return;
    ticks.push(tick);
    // Strictly increasing Unix seconds bound this buffer to the freshness window.
    while (ticks.length && !fresh(ticks[0].at)) ticks.shift();
    streamingUntil = Date.now() + 45_000;
    merge();
  }

  async function pull() {
    try {
      const { base, headers, plan } = provider(config);
      const reply = await load(base + '/coins/markets?vs_currency=usd&ids=solana&sparkline=false',
        { headers, signal: AbortSignal.timeout(4500), redirect: 'error' });
      if (!reply.ok) throw new Error();
      const quote = islandQuote(await reply.json(), Date.now());
      if (!range || quote.at > range.at) {
        range = quote;
        ticks = ticks.filter(t => t.at > quote.at);
        merge();
      }
      retry = Date.now() + (plan === 'pro' ? 30_000 : 120_000);
    } catch {
      retry = Date.now() + 30_000;
    }
  }
  async function read() {
    const now = Date.now();
    const needsRange = !range || now - range.at * 1000 >= 120_000;
    if (now >= retry && (needsRange || now >= streamingUntil)) {
      await (pending ??= pull().finally(() => { pending = undefined; }));
    }
    if (!last || !fresh(last.at)) throw new HttpError(503, 'SOL reading unavailable.');
    return last;
  }
  return Object.assign(read, {
    accept,
    peek: () => last && fresh(last.at) ? last : undefined,
    subscribe(fn: (quote: Quote) => void) {
      listeners.add(fn);
      return () => { listeners.delete(fn); };
    },
  });
}
