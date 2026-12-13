import type { Server, IncomingMessage } from 'node:http';
import type { Duplex } from 'node:stream';
import { WebSocket, WebSocketServer } from 'ws';
import type { IslandFeed } from '../market/island.ts';

// A read-only, bounded broadcast. No player identity, commands or provider credentials.
export function attachRelay(server: Server, feed: IslandFeed) {
  const relay = new WebSocketServer({
    noServer: true, path: '/island/stream', perMessageDeflate: false, maxPayload: 512,
  });
  const waiting = new Set<WebSocket>();
  const upgrade = (request: IncomingMessage, socket: Duplex, head: Buffer) => {
    if (request.url !== '/island/stream' || relay.clients.size >= 1024) {
      socket.destroy();
      return;
    }
    relay.handleUpgrade(request, socket, head, peer => {
      peer.on('error', () => peer.terminate());
      peer.on('message', () => peer.close(1008));
      peer.on('pong', () => waiting.delete(peer));
      peer.on('close', () => waiting.delete(peer));
      const quote = feed.peek();
      if (quote) peer.send(JSON.stringify(quote));
    });
  };
  server.on('upgrade', upgrade);
  const detach = feed.subscribe(quote => {
    const text = JSON.stringify(quote);
    for (const peer of relay.clients) {
      if (peer.bufferedAmount > 4096) peer.terminate();
      else if (peer.readyState === WebSocket.OPEN) peer.send(text);
    }
  });
  const heartbeat = setInterval(() => {
    for (const peer of relay.clients) {
      if (waiting.has(peer)) peer.terminate();
      else if (peer.readyState === WebSocket.OPEN) {
        waiting.add(peer);
        peer.ping();
      }
    }
  }, 25_000);
  return () => {
    server.off('upgrade', upgrade);
    detach();
    clearInterval(heartbeat);
    for (const peer of relay.clients) peer.terminate();
    relay.close();
  };
}
