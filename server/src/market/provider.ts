import type { Config } from '../config.ts';

export type Access = Pick<Config, 'marketPlan' | 'marketKey' | 'proUntil'>;

// Use an exclusive UTC boundary so long-running workers can retire a
// temporary entitlement between requests, without a restart.
export function activePlan(config: Access, now = Date.now()): Config['marketPlan'] {
  if (config.marketPlan === 'pro' && now >= (config.proUntil ?? Infinity)) return 'demo';
  return config.marketPlan;
}

export function provider(config: Access, now = Date.now()) {
  const plan = activePlan(config, now);
  const pro = plan === 'pro';
  const headers = new Headers({ Accept: 'application/json' });
  // A retired Pro key is never a Demo key. Keep it off the public host.
  if (config.marketKey && plan === config.marketPlan) {
    headers.set(pro ? 'x-cg-pro-api-key' : 'x-cg-demo-api-key', config.marketKey);
  }
  return { plan, headers, base: pro ? 'https://pro-api.coingecko.com/api/v3' : 'https://api.coingecko.com/api/v3' };
}
