export interface Config {
  host: string;
  port: number;
  trainingOnly: boolean;
  mongoUri: string;
  mongoDb: string;
  marketKey: string;
  marketPlan: 'demo' | 'pro';
  proUntil?: number;
}

export function loadConfig(env: NodeJS.ProcessEnv): Config {
  const port = Number(env.PORT ?? '8080');
  const trainingOnly = env.BEARRICADE_TRAINING_ONLY === '1';
  const mongoUri = env.MONGODB_URI?.trim() ?? '';
  const marketKey = env.COINGECKO_KEY?.trim() ?? '';
  const marketPlan = env.COINGECKO_PLAN ?? 'demo';
  const until = env.COINGECKO_PRO_UNTIL?.trim();
  if (until && (!/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(until) || !Number.isFinite(Date.parse(until)) ||
      new Date(until).toISOString().replace('.000Z','Z') !== until)) {
    throw new Error('COINGECKO_PRO_UNTIL must be an ISO UTC timestamp ending in Z.');
  }
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be between 1 and 65535.');
  }
  if (marketPlan !== 'demo' && marketPlan !== 'pro') {
    throw new Error('COINGECKO_PLAN must be demo or pro.');
  }
  if (!trainingOnly && !mongoUri) {
    throw new Error('Live mode needs MONGODB_URI. Set BEARRICADE_TRAINING_ONLY=1 for offline practice.');
  }
  if (!trainingOnly && marketPlan === 'pro' && !marketKey) throw new Error('CoinGecko Pro needs COINGECKO_KEY.');
  return {
    ...(until ? {proUntil: Date.parse(until)} : {}),
    host: env.HOST ?? '127.0.0.1', port, trainingOnly, mongoUri,
    mongoDb: env.MONGODB_DB ?? 'bearricade', marketKey, marketPlan,
  };
}
