import { startPrices } from './market/stream.ts';
import { attachRelay } from './island/relay.ts';
import { monitor } from './island/push.ts';
import { islandFeed } from './market/island.ts';
import { identity } from './island/identity.ts';
import { createServer } from 'node:http';
import { loadConfig } from './config.ts';
import type { connect } from './db/client.ts';
import { handler } from './http.ts';
import { activePlan } from './market/provider.ts';
import { marketTiming, startRecorder } from './market/recorder.ts';

const config = loadConfig(process.env);
let storage: Awaited<ReturnType<typeof connect>> | null = null;
if (!config.trainingOnly) {
  const mongo = await import('./db/client.ts');
  storage = await mongo.connect(config);
}
const maxGapMs = () => marketTiming(activePlan(config)).maxGapMs;
const origin = process.env.BEARICADO_ORIGIN || (config.host === '127.0.0.1' ? 'https://localhost' : '');
if (storage && !origin) throw new Error('Set BEARICADO_ORIGIN to the public HTTPS origin used by the wallet.');
const live = storage ? { quote: islandFeed(config), wallet: identity(storage.db, origin) } : undefined;
const server = createServer({ requestTimeout: 15_000 }, handler(storage?.store ?? null, maxGapMs, live));
const stopRelay = live && attachRelay(server, live.quote);
const stopPrices = live && startPrices(config, live.quote);
server.listen(config.port, config.host, () => {
  console.log(`Bearicado Island ${config.trainingOnly ? 'training' : 'live'} API listening on ${config.host}:${config.port}`);
});
const stopAlerts = storage && live && process.env.ISLAND_SENDER ? monitor(storage.db, live.quote, process.env.ISLAND_SENDER) : null;
const stopRecorder = storage ? startRecorder(config, storage.store, live?.quote) : null;

async function stop(): Promise<void> {
  stopAlerts?.();
  stopPrices?.();
  stopRelay?.();
  await new Promise<void>((resolve) => server.close(() => resolve()));
  await stopRecorder?.();
  await storage?.client.close();
}

process.once('SIGINT', () => { void stop(); });
process.once('SIGTERM', () => { void stop(); });
