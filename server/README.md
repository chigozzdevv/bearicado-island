# Bearicado Island API

The server shares one SOL/USD feed across the game, widget and alerts. It checks mission results, co-signs Devnet deeds and verifies past mainnet activity for [Trading Post rewards](../README.md#redeem-defi-rewards).

The [Android app](../android/README.md) uses the hosted service by default. Running your own server is only necessary for backend development.

## Run locally

Use Node.js 22.18 or later. From the repository root, run these commands.

```sh
cd server
npm ci
cp -n .env.example .env
npm start
```

In another terminal, check the local service.

```sh
curl http://127.0.0.1:8080/health
curl http://127.0.0.1:8080/replays/sol
```

The [example configuration](.env.example) starts in training mode. The health check returns `{"ok":true,"mode":"training"}`. The replay endpoint serves a practice encounter without a database or API key.

## Live service

Set `BEARRICADE_TRAINING_ONLY=0` in your local `.env` and restart the server after configuration. Keep credentials and signing files outside the repository.

| Setting | Purpose |
| --- | --- |
| `MONGODB_URI`, `MONGODB_DB` | MongoDB Atlas or a replica set with transaction support |
| `BEARICADO_ORIGIN` | HTTPS origin for wallet sign-in, without a trailing slash |
| `COINGECKO_PLAN`, `COINGECKO_KEY` | `demo` for snapshots or `pro` with a server-side key for streaming |
| `COINGECKO_PRO_UNTIL` | Optional UTC expiry for temporary Pro access |
| `ISLAND_ISSUER` | Path to the Devnet issuer PEM matching the public key in the [deed layouts](../game/world/deeds.json) |
| `ISLAND_SENDER` | Optional path to the Firebase sender credential |
| `SOLANA_DEVNET_RPC`, `SOLANA_MAINNET_RPC` | Optional RPC overrides for deeds and mainnet checks |

The [price relay](src/market/stream.ts) shares a single subscription. Snapshots supply the 24-hour range and cover stream interruptions. When temporary Pro access ends, the service switches to public snapshots.

## Routes

| Request | Result |
| --- | --- |
| `GET /island/current` | SOL price, 24-hour range and observation time |
| `WSS /island/stream` | Current reading and subsequent updates |
| `POST /island/request` and `/island/confirm` | Issue a wallet challenge and verify the signature |
| `POST /island/watch` and `/island/checkpoint` | Record the start and first completed wave of a section |
| `POST /island/qualify` | Check the mission record and bind it to a wallet |
| `POST /island/plan` | Check the connecting territory and co-sign a Devnet deed |
| `POST /island/sync` | Refresh finalized holdings |
| `GET /island/standings` | Rank wallets by verified land area |
| `POST /nights/rewards/request` and `/nights/rewards/confirm` | Verify wallet ownership and a finalized DeFi receipt |

## What the server verifies

**Mission results.** The [verifier](src/island/runs.ts) compares client-reported objectives and wave totals with the expected route and server timestamps. Watch records expire after 30 days.

**Territory deeds.** Each wallet and territory pair has its own mint. The server and wallet sign the same transaction. The wallet covers Devnet rent and fees. [Ownership checks](src/island/chain.ts) require a finalized Token-2022 balance, matching metadata and revoked authorities.

**DeFi rewards.** The [receipt verifier](src/rewards/receipts.ts) checks the mainnet transaction’s signer, program instruction and balance changes. Signing the verification message moves no funds.

## Tests

```sh
npm run typecheck
npm test
```

For database tests, set `BEARRICADE_TEST_MONGO_URI` to an isolated MongoDB replica set. The suite creates and drops temporary databases.

[Game overview](../README.md) · [HTTP handlers](src/http.ts) · [Deployment files](deploy/)
