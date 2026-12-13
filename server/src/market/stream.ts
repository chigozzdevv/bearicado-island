import WebSocket from 'ws';
import { activePlan, type Access } from './provider.ts';
import type { IslandFeed, Tick } from './island.ts';

const endpoint = 'wss://stream.coingecko.com/v1';
const identifier = JSON.stringify({ channel: 'CGSimplePrice' });
const data = JSON.stringify({ coin_id: ['solana'], vs_currencies: ['usd'], action: 'set_tokens' });

export function parseTick(input: unknown, now = Date.now()): Tick | undefined {
  if (!input || typeof input !== 'object') return;
  const { c, i, vs, p, t } = input as Record<string, unknown>;
  if (c !== 'C1' || i !== 'solana' || vs !== 'usd' || typeof p !== 'number' ||
      !Number.isFinite(p) || p <= 0 || typeof t !== 'number' || !Number.isSafeInteger(t) ||
      t * 1000 > now + 15_000 || now - t * 1000 > 45_000) return;
  return { price: p, at: t };
}

function open(key: string) {
  return new WebSocket(endpoint, {
    headers: { 'x-cg-pro-api-key': key }, followRedirects: false, handshakeTimeout: 8000,
    perMessageDeflate: false, maxPayload: 16_384,
  });
}

// One authenticated connection for the whole island. A connected but
// silent socket is a failed feed even if the provider still sends pings.
export function startPrices(config: Access, feed: IslandFeed, dial = open) {
  let socket: WebSocket | undefined;
  let deadline = 0;
  let next = 0;
  let attempts = 0;
  let stopped = false;
  let expiry: NodeJS.Timeout | undefined;
  function connect() {
    const upstream = dial(config.marketKey);
    socket = upstream;
    deadline = Date.now() + 18_000;
    let phase: 'connecting' | 'subscribing' | 'streaming' = 'connecting';
    let last = 0;
    upstream.on('message', raw => {
      if (stopped || socket !== upstream || activePlan(config) !== 'pro') return;
      let msg;
      try { msg = JSON.parse(raw.toString()); } catch { return; }
      if (msg?.type === 'welcome' && phase === 'connecting') {
        phase = 'subscribing';
        upstream.send(JSON.stringify({ command: 'subscribe', identifier }));
      } else if (msg?.type === 'confirm_subscription' && msg.identifier === identifier && phase === 'subscribing') {
        phase = 'streaming';
        upstream.send(JSON.stringify({ command: 'message', identifier, data }));
      } else if (msg?.type === 'reject_subscription' || msg?.type === 'disconnect') {
        upstream.terminate();
      } else if (phase === 'streaming') {
        const tick = parseTick(msg);
        if (!tick || tick.at <= last) return;
        last = tick.at;
        attempts = 0;
        deadline = Date.now() + 45_000;
        feed.accept(tick);
      }
    });
    upstream.on('error', () => upstream.terminate());
    upstream.on('close', () => {
      if (socket !== upstream) return;
      socket = undefined;
      next = Date.now() + Math.min(120_000, 2000 * 2 ** Math.min(attempts++, 6)) + Math.random() * 1000;
      if (!stopped && activePlan(config) === 'pro' && attempts === 1)
        console.warn('SOL stream disconnected. Using the market snapshot during reconnect.');
    });
  }
  function refresh() {
    const now = Date.now();
    if (socket && (now >= deadline || activePlan(config, now) !== 'pro')) socket.terminate();
    if (!socket && now >= next && config.marketKey && activePlan(config, now) === 'pro') connect();
    // Keep the range current even with no players in the foreground.
    void feed().catch(() => {});
  }
  refresh();
  const timer = setInterval(refresh, 5000);
  const remaining = (config.proUntil ?? Infinity) - Date.now();
  if (remaining > 0 && remaining < 2_147_483_647) {
    expiry = setTimeout(() => socket?.terminate(), remaining);
  }
  return () => {
    stopped = true;
    clearInterval(timer);
    clearTimeout(expiry);
    socket?.terminate();
  };
}
