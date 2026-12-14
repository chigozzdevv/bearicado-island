# Bearicado Island

Bearicado Island is a first-person survival game for Solana Seeker. Start with the [player guide](README.md) and [campaign design](idea.md).

## Project layout

| Path | Responsibility |
| --- | --- |
| `game/outpost/` | Island scene, preparation, saves and progression |
| `game/world/` | Territory data, weather and the nightly forecast |
| `game/raids/` | Encounters, villagers, bear behavior and objectives |
| `game/ui/` | Menus, mission scrolls, map and touch controls |
| `game/platform/` | Android bridge, price updates and wallet requests |
| `android/` | Kotlin host, Mobile Wallet Adapter, alerts and widget |
| `server/src/` | CoinGecko feed, mission verification, deeds and rewards |
| `tools/` | Android asset preparation, APK checks and wallet tooling |

## Gameplay and wallet rules

- Show the current SOL price throughout play. Lock the encounter forecast at departure. Check both the preview and the actual pack when changing difficulty.
- Preserve touch and desktop controls. Keep the active objective visible when a warning ends.
- A cleared route is ready to claim. Only a finalized Devnet deed counts toward land and income. Replaying a route must never duplicate a reward.
- DeFi rewards use past mainnet activity and a signed message. A timber purchase unlocks appearance only.
- Keep CoinGecko credentials, the issuer key, signing material and Firebase sender credentials outside Git and client builds. Use the [environment example](server/.env.example) for configuration names.

## Verify changes

Run relevant checks from the repository root. Import assets before running Godot scripts on a fresh checkout.

```sh
godot --headless --path game --editor --import
godot --headless --path game --fixed-fps 60 --script res://tests/island.gd
```

Use `briefing.gd` for mission introductions, `controls.gd` for touch input, `ice_watch.gd` for weather and `seasons.gd` for progression. The [journey test](game/tests/journey.gd) plays through East Bank and Pine Ridge.

- **Android** · From `android/`, run `./gradlew :app:testDebugUnitTest :app:assembleDebug` and `python3 ../tools/android/verify.py`. See the [build guide](android/README.md).
- **Server** · From `server/`, run `npm ci`, `npm run typecheck` and `npm test`. Database tests use an [isolated replica set](server/README.md#tests).

## Contributions

Follow the surrounding code style. Keep Godot resource identifiers with their source files and leave build outputs out of Git. Credit new assets in [the credits file](art/credits.md) and include any required in-game notices.

Keep each commit focused on one change. Use a short, one-line subject such as `fix: keep the river forecast stable during a rescue`.
