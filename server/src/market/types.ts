export interface Quote {
  /** CoinGecko observation time in milliseconds since epoch. */
  at: number;
  usd: number;
}

export interface Price extends Quote {
  coin: 'solana';
  kind: 'live' | 'history';
  volume?: number;
}

export function priceView(price: Quote | null): { usd: number; at: string; source: string } | null {
  return price && { usd: price.usd, at: new Date(price.at).toISOString(), source: 'CoinGecko' };
}
