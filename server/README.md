# Bearicado Island API

The game, Android widget and alerts share one SOL/USD feed. The service also verifies wallet signatures, reads territory deeds and updates the island standings.

## Run locally

Use Node.js 22.18 or later. From the repository root, start the service with the example settings.

```sh
cd server
npm ci
cp -n .env.example .env
npm start
```

In a fresh setup, `GET /health` at `http://127.0.0.1:8080` reports `training`. Open `GET /replays/sol` for a practice encounter without a database or API key. Live prices and wallet verification require live mode.

## Live mode

Set the [training flag](.env.example#L5) to `0` in your local `.env`, configure the service and restart it. Keep credentials on the server.

| Setting | Purpose |
| --- | --- |
| `MONGODB_URI` | Connect to MongoDB Atlas or a replica set with transaction support. |
| `BEARICADO_ORIGIN` | Set the HTTPS origin used in wallet messages, without a trailing slash. |
| `COINGECKO_PLAN`, `COINGECKO_KEY` | Use `demo` for snapshots or `pro` with a key for streaming. |
| `SOLANA_DEVNET_RPC`, `SOLANA_MAINNET_RPC` | Optionally override the RPC endpoints for deeds and mainnet checks. |
| `ISLAND_ISSUER` | Path to the dedicated Devnet Ed25519 PEM file matching the public issuer in the shipped deed layouts. Required to co-sign new claims. |
| `ISLAND_SENDER` | Optionally point to a Firebase sender credential for Android alerts. |

On the Pro plan, the [price service](src/market/stream.ts) shares one CoinGecko subscription across connected games. Market snapshots supply the 24-hour range and cover stream interruptions. For time-limited access, set `COINGECKO_PRO_UNTIL` to the UTC expiry. The service then switches to public snapshots.

## Game endpoints

| Request | Result |
| --- | --- |
| `GET /island/current` | SOL price, 24-hour range, observation time and river conditions |
| `WSS /island/stream` | Current reading followed by new observations |
| `POST /island/request` and `/island/confirm` | Wallet challenge, signature verification and session |
| `POST /island/watch` and `/island/checkpoint` | Record the beginning and first completed wave of a section |
| `POST /island/qualify` | Validate the recorded sections and bind the result to one signed-in wallet |
| `POST /island/plan` | Check the win and connecting territory, then co-sign a fixed Devnet deed |
| `POST /island/sync` | Refresh finalized deeds for the linked wallet |
| `GET /island/standings` | Rank wallets by verified area |
| `POST /nights/rewards/request` and `/nights/rewards/confirm` | Verify a linked wallet’s mainnet receipt |

## Deed verification

The game can start before wallet sign-in. Unclaimed watch records expire after 30 days. The verifier checks server timestamps, client-reported objectives and the expected pack for the reported conditions. It does not simulate the entire fight. The wallet pays the Devnet rent and fee. The issuer signs only the fixed transaction assembled from [the shared layouts](../game/world/deeds.json).

The server derives a separate mint for each wallet and parcel. Solana requires both signatures to create it. The game recognizes only finalized Token-2022 balances with the expected owner, metadata and revoked authorities. The issuer private key stays off both clients.

## Tests

Run `npm run typecheck` and `npm test` from this directory. To include the database integration tests, point the [test connection variable](src/db/store.test.ts#L11) at an isolated MongoDB replica set.

[Game overview](../README.md) · [HTTP routes](src/http.ts) · [Deployment files](deploy/)
