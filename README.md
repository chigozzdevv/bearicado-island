# Bearicado Island

A first-person winter survival game for **Solana Seeker**. When SOL falls, the river freezes. The deeper the drop, the more bears cross the ice. Twelve villagers need the timber on Mara’s sled. Can you get her home before the bridge falls?

| Gather timber before dusk | Protect the sled at East Bank |
| :---: | :---: |
| ![The village trading post and timber marker at dusk](art/screenshots/village.jpg) | ![Bears closing in on Mara and the timber sled](art/screenshots/crossing.jpg) |

*Captured on Mac. [Data provided by CoinGecko](https://www.coingecko.com/en/coins/solana).*

## Your first night

1. Choose **Play → Proceed**. Your first minute starts when you move or interact. Follow the gold marker and tap a glowing item, its handle or the hand button.
2. Take the timber and supply tin to the bell. The timber adds two breakaway rails to Mara’s sled. The tin gives you 12 extra rounds. Ring the bell or wait for dusk.
3. Free the sled, walk beside Mara, then lower the ramp. Cover the bridge while she finishes crossing.
4. Rescue Iven. Use the recovered timber to reinforce the village. Hold off the bears to unlock the East Bank claim.

In the yard, tap the compass and hold the stick forward to follow the bends between stations. Look around or steer sideways to take over. During preparation, open **Pause → [Trading Post](idea.md#the-trading-post)** to spend timber or verify a past Jupiter swap or Marinade deposit.

You can start without a wallet. Claim East Bank to continue to Pine Ridge. Each winter lasts 14 nights, and your territory carries into the next season.

## How the CoinGecko API is used

The server streams SOL/USD and tracks its 24-hour range. A 3% drop from the high brings more bears. During village defenses, a 5% drop sends bears to the river first. At 7%, both entrances are at risk from the start. A 3% recovery from the low opens expeditions once the drop is below 3%.

The price keeps moving during play. Green marks a rise and amber marks a fall. The danger level stays fixed from departure until the mission ends. Quotes older than 45 seconds show as cached. After 15 minutes the game uses normal pack sizes.

## How Solana Mobile is used

Choose **Settings → Link wallet** and sign a message through Solana Mobile Wallet Adapter. After clearing a route, choose **Claim territory** and approve a separate Solana Devnet transaction with [test SOL](https://faucet.solana.com/).

Play online to earn a claim. The server checks the route, recorded objectives, wave totals and timing before co-signing with your wallet. Solana’s Token-2022 program issues one non-transferable deed per territory per wallet. **View deed** opens the finalized token in Solana Explorer.

If the watch started offline or in an earlier build, choose **Replay online** to record it. A cleared route alone grants no land.

### New since 1 December 2026

Check SOL and the state of the river from the Seeker home-screen widget. Tap an alert to enter a defense or expedition. Linking the same wallet on another device restores verified deeds and rewards. A verified Seeker Genesis Token unlocks special gear and village banners.

## Run from source

**Android** · Follow the [build and installation guide](android/README.md).

**Mac** · With Godot 4.6.1 installed, run these commands from the repository root. Press **E** to interact. Wallet requests open in a browser with Phantom or Solflare.

```sh
godot --headless --path game --editor --import
godot --path game
```

Both clients use the [hosted service](https://bearicado.termbook.xyz/health). For local setup, see the [server guide](server/README.md) and [environment example](server/.env.example). CoinGecko credentials stay on the server.

[Game design](idea.md) · [Asset credits](art/credits.md)
