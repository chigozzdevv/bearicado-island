# Bearicado Island

A first-person winter survival game for **Solana Seeker and Mac**. When SOL falls, the river freezes and bears cross the ice. Twelve villagers need the timber on Mara’s sled. Do you stay with her or leave to save the bridge?

| Gather timber before dusk | Protect the sled at East Bank |
| :---: | :---: |
| ![The village trading post and timber marker at dusk](art/screenshots/village.jpg) | ![Bears closing in on Mara and the timber sled](art/screenshots/crossing.jpg) |

*Captured on Mac. [Data provided by CoinGecko](https://www.coingecko.com/en/coins/solana).*

## Your first night

1. Choose **Play** and read the mission scroll. **Proceed** starts your minute in the yard. Follow the gold marker and tap a glowing item or handle. You can also tap the hand button or press **E** once.
2. Ring the bell or wait for dusk. Free the sled and escort Mara home. If a bear lunges at her, step between them to take the hit.
3. Rescue Iven. Use the recovered timber to reinforce the village. Hold off the bears to unlock the East Bank claim.

You can start without a wallet. Claim East Bank to continue to Pine Ridge. Each winter lasts 14 nights, and your territory carries into the next season.

## How the CoinGecko API is used

The server streams SOL/USD and tracks its 24-hour range. A 3% drop from the high brings more bears. During village defenses, a 5% drop sends bears to the river first. At 7%, both entrances are at risk from the start. A 3% recovery from the low opens expeditions once the drop is below 3%.

Conditions lock at departure. If the price is over 15 minutes old, the game uses normal pack sizes.

## How Solana Mobile is used

Choose **Settings → Link wallet** and sign a message. Android uses Mobile Wallet Adapter. Mac opens a browser with Phantom or Solflare. After clearing a route, choose **Claim territory** and approve a separate Solana Devnet transaction with [test SOL](https://faucet.solana.com/).

The game checks victory locally. The server verifies each non-transferable Token-2022 deed on Devnet. **View deed** opens the record in Solana Explorer.

### New since 1 December 2026

The Seeker integration adds a home-screen widget, alerts that open a defense or expedition, and wallet claims shared with Mac. A verified Seeker Genesis Token unlocks special gear and village banners.

## Run from source

**Android** · Follow the [build and installation guide](android/README.md).

**Mac** · With Godot 4.6.1 installed, run these commands from the repository root.

```sh
godot --headless --path game --editor --import
godot --path game
```

Both clients use the [hosted service](https://bearicado.termbook.xyz/health). For local setup, see the [server guide](server/README.md) and [environment example](server/.env.example). CoinGecko credentials stay on the server.

[Game design](idea.md) · [Asset credits](art/credits.md)
