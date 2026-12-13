# Bearicado Island API

Run with Node 22.18 or later. The server uses the MongoDB Node.js driver.

```sh
npm ci
npm test
npm run typecheck
BEARRICADE_TRAINING_ONLY=1 npm start
```

Training mode works without a database or API key. It serves the authored winter raid at `/replays/sol` and never opens a live seal.

Set `BEARRICADE_TEST_MONGO_URI` to a test replica set to include the Mongo-backed HTTP integration test. It creates and removes a uniquely named test database.

## Live island service

The [public API](https://bearicado.termbook.xyz/health) runs on the existing VPS behind Caddy. Deployment files are in [deploy](deploy/). The API and MongoDB replica set use separate resource limits. MongoDB is reachable only on the private container network. The game needs no web frontend.

Set `BEARICADO_ORIGIN` to the HTTPS origin without a trailing slash. Serve [Digital Asset Links](src/island/assetlinks.json) as exactly `application/json` at `/.well-known/assetlinks.json`, with the same package and signing certificate as the released APK. Keep the private signing key off the server.

| Endpoint | Behavior |
| --- | --- |
| `GET /island/current` | Last valid CoinGecko SOL/USD price, rolling high and low, observation time in Unix seconds and current danger. Quotes older than 15 minutes are unavailable. |
| `WSS /island/stream` | Read-only feed for open games. Each connection receives the current snapshot and subsequent observations with increasing timestamps. |
| `POST /island/request` | Send `playerId` and an empty `parcel` for one sign-in challenge. This endpoint cannot create deeds. |
| `POST /island/confirm` | Verify a single-use two-minute challenge and detached base64 Ed25519 signature. Return an in-memory session valid for six hours, verified holdings, finishes and Seeker status. |
| `POST /island/plan` | Send the session and parcel. Check the parent, existing mint and test balance. Android receives the blockhash, account and rent for its packaged transaction layout. |
| `POST /island/sync` | Re-read all finalized Devnet mints and associated accounts for the session wallet. |
| `GET /island/standings` | Show the largest last-verified areas using shortened addresses. |
| `GET /island/claims/<uuid>` | Historical 0.18 receipts only. These do not establish ownership. |

Both clients use the Token-2022 program and the same deterministic mint seed per wallet and parcel. The server checks ownership, parent routes, immutable metadata, non-transferability and supply. The game checks the victory locally. The program does not attest to combat. MongoDB stores a standings index. No user signing keys are stored. Restarting the API requires a fresh login.

Use `SOLANA_DEVNET_RPC` for a dedicated Devnet endpoint and `SOLANA_MAINNET_RPC` for finalized Seeker and reward checks. The public RPC has rate limits. Network failures leave unverified land locked for retry.

### Temporary CoinGecko access

Set `COINGECKO_PLAN=pro` and `COINGECKO_KEY` only in the private server environment. For the hackathon grant, set `COINGECKO_PRO_UNTIL=2027-01-01T00:00:00Z`. The time is exclusive. Requests starting at that time automatically use the public API, with no key attached. Remove the expired credential from the environment at the next maintenance window. Neither client needs a key. The server never forwards the provider’s raw response to the game.

### Android alerts

The VPS deployment uses `/opt/bearicado/island.env` and a read-only mount of `/opt/bearicado/keys/`. Set `ISLAND_SENDER=/run/keys/push.json` for the dedicated Firebase sender. Restrict access to the service user and administrators. The sender needs only `cloudmessaging.messages.create`. Keep this credential out of the APK, image and source tree. Rotate the currently deployed signing certificate before **12 December 2027 at 15:01 UTC**. Firebase project `bearicado-island` uses Cloud Messaging with billing disconnected and no Firebase Hosting.

Each new danger band triggers an alert check. A one-minute timer catches missed transitions and retries failed sends. On a new river attack, a two-front attack or a thaw it sends a short-lived hint on the `island-weather` topic. The message contains no wallet address or price. Android gets a current reading and checks freshness and opt-in status before posting a notification. A periodic network job requests a refresh about every 15 minutes while the widget or alerts are active. Android may defer delivery. Foreground sessions on Android and Mac check every 30 seconds.

## Recorded raid history

Copy `.env.example` to `.env`, set `BEARRICADE_TRAINING_ONLY=0`, and supply `MONGODB_URI`. Set `COINGECKO_KEY` for a keyed Demo account or when using Pro. Use MongoDB Atlas or a replica set. Callout transitions and player seals use transactions because they must agree on when an event closes. Keep the MongoDB connection string and CoinGecko key on the server.

The production service uses one [CGSimplePrice subscription](https://docs.coingecko.com/websocket/cgsimpleprice) for SOL/USD. Only the server sends the Pro key, in a header to CoinGecko. Rolling highs and lows come from `/coins/markets` about every two minutes. A 45-second gap triggers reconnection with backoff and a 30-second Pro snapshot fallback. When `COINGECKO_PRO_UNTIL` passes, the socket closes and the shared feed falls back to two-minute public snapshots.

The historical recorder samples every five minutes on a Demo plan or every 30 seconds with `COINGECKO_PLAN=pro`. It uses the shared reading when fresh and falls back to the simple price endpoint. Historical chart samples establish the rolling high. Two fresh live observations at least 20 seconds apart confirm the breach. The first observed low closes preparation. A lapse in the feed suspends settlement until sampling resumes. This version uses the initial 3.3% tuning in the brief and maps a breach at least 2% past the trigger to the two-front encounter.

The default listener is `127.0.0.1:8080`. For an Android emulator, connect to `http://10.0.2.2:8080`. Bind intentionally when deploying and use HTTPS for production connections.

## Earlier daily defense and River Outpost records

The first complete snapshot for each UTC date is saved in MongoDB. It uses price observations strictly before midnight UTC, with a coverage check before making the night available. The weather and encounter come from drawdown, the day's range, and a sustained volume reading against a seven-day baseline. Thaw is triggered by recovery from the low.

A daily crew order requires six people and a valid Solana signature. A wallet can lock one order per date. The daily expedition endpoints use the order as a permit and keep their own board. The current campaign uses the independent island service above.

## HTTP API

| Method and path | Response |
| --- | --- |
| `GET /health` | API is running and reports `live` or `training`. |
| `GET /nights/current` | Returns the current UTC snapshot when coverage is complete. |
| `POST /nights/orders/request` and `/confirm` | Issues and verifies today's six-person crew order. |
| `POST /nights/claims/request` and `/confirm` | Issues and verifies the River Outpost claim. |
| `GET /callouts/current` | Latest SOL price, latest callout, and feed state. |
| `GET /raids/:id` | Encounter selected by live settlement. |
| `GET /replays/sol` | Latest recorded CoinGecko raid when available, otherwise clearly labeled training. |
| `GET /replays/:id` | Recording of a specific settled callout. |
| `POST /seals/request` | Issues the exact short-lived UTF-8 message to sign. |
| `POST /seals/confirm` | Verifies the signature and commits the accepted defense. |

To request a seal, send `{calloutId, playerId, plan: {gateCrew, riverCrew, trapCrew, runners}}`. `playerId` is the wallet's base58 address. Sign the returned `message` exactly, then post `{challengeId, signature}` where `signature` is the 64-byte detached Ed25519 signature in standard base64. The backend returns the accepted plan and time. Repeating the same successful confirmation returns the original seal. The app can retain that returned plan for its next launch. The seal is an off-chain game commitment.

Responses distinguish live source observations, past recorded raids, and the simulated training encounter. The app should retain these labels when displaying the price or raid.

## Legacy daily expeditions

`POST /territories/expeditions` opens a parcel-specific expedition with the permit returned by the wallet's signed daily order. Use the returned expedition ID and completion count in `POST /nights/claims/request`. The claim message binds the parcel, area, date, expedition, and owner. Territory areas come from `game/world/territories.json`. `GET /territories/standings` reports the twenty largest signed holdings using shortened wallet addresses. Ownership can be recovered using the wallet query parameter. A claim records client-reported combat completion. The board has no competitive payouts.

## Trading Post rewards

Reward requests use `POST /nights/rewards/request` with a wallet, partner, and public transaction signature. The server signs nothing and requests no transfer. `POST /nights/rewards/confirm` verifies the user's message, reads the finalized transaction from Solana, and unlocks Ember or Frost for recognized Jupiter v6 swaps or Marinade liquid-staking deposits made by that wallet. Set `SOLANA_MAINNET_RPC` to use a dedicated read provider. Verified finishes restore at sign-in. Only the equipped item grants its ability. Rewards leave territory scores unchanged.
