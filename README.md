# Bearicado Island

**What if real-world crypto price movements controlled game mechanics?**

That’s the idea behind **Bearicado Island**, a first-person survival game where the live price of SOL determines the difficulty of defending your village against bear attacks.

A falling market brings larger attacks. A recovering market opens opportunities to explore bear territory, conquer new land and claim ownership on Solana.

Your progress is measured in square metres of land secured. Each territory strengthens your village’s economy, but protecting a growing settlement becomes increasingly difficult.

For instance, securing East Bank earns your village daily timber deliveries. Lose the bridge, and those deliveries stop until you regain control.

[![First-person view of two bears attacking the village barricade](art/screenshots/bridge.jpg)](art/screenshots/bridge.jpg)

**[Download the Android APK](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk)** · [East Bank transaction](#east-bank-on-devnet) · [Build from source](#build-from-source) · [Game design](idea.md)

## How the CoinGecko API is used

The game compares the live SOL price from [CoinGecko](https://www.coingecko.com/en/coins/solana) with its 24-hour high. In the forecast below, a **1.8% drop** brings **14 bears** to the first crossing. A 5% drop would bring **17**.

[![The opening forecast shows SOL 1.8% below its 24-hour high and 14 bears approaching](art/screenshots/forecast.jpg)](art/screenshots/forecast.jpg)

The server streams SOL/USD and tracks the 24-hour high and low. The price stays live on screen, but the pack size is set when you leave the village.

When SOL climbs at least 3% from the low and sits less than 3% below the high, the river thaws. You face **12 bears** at the first crossing and can lead expeditions into bear territory. [See all river conditions](idea.md#how-sol-changes-the-river).

## Your first night

Choose **Play → Proceed**. You have one minute to prepare once you move or interact. Bring timber to the bell to reinforce Mara’s sled. Deliver the supply tin for twelve extra rounds. Ring the bell to leave early.

### Get Mara across the river

[Mara’s sled](art/screenshots/escort.jpg) carries the timber you need to defend the village. Free it from the ice and walk beside her. Leave her side too soon and the sled stops. Lower the ramp so she can finish crossing while you fight off the bears at the bridge.

### Rescue Iven

Iven, the village lookout, is stranded on a raft. Use the winch to pull him ashore. More bears close in as the raft approaches. Each time you stop to fight them, Iven spends longer on the water.

[![The player fights off bears surrounding Iven’s raft as it reaches the bank](art/screenshots/rescue.jpg)](art/screenshots/rescue.jpg)

### Hold both entrances

Mara and Iven now fight alongside you at the village barricades. If the bridge held, you have **twelve logs**, enough to reinforce both entrances. If it broke, you have **six**. Choose one entrance to reinforce and defend the other yourself.

## Beyond East Bank

Survive all three stages and [claim East Bank](#claim-territory) to open the trail to Pine Ridge. Light three signal fires to find a missing patrol member. Each fire draws another pack.

Bring medicine ashore at Frozen Harbour, then haul ore to the [Mountain Pass forge](art/screenshots/forge.jpg) to cast iron plates for the gate.

Each winter lasts **14 nights**. Your land carries over, and larger holdings attract larger packs. Losing a bridge can cut off timber deliveries until you defend it again. You keep the deed.

The standings rank players by land held across [eight territories](idea.md#the-eight-territories), up to **909 m²**.

## How Solana Mobile is used

Check SOL, danger and land held on the **home-screen widget**. Tap an **island alert** to defend a threatened entrance or join an expedition. A verified **Seeker Genesis Token** unlocks gear and village banners.

### Claim territory

1. Complete the crossing, rescue and village defense online. On the map, choose **Link wallet** and sign the account message through Solana Mobile Wallet Adapter.
2. Tap **Claim territory**. The server checks objectives, wave totals and timing across all three stages, then co-signs the deed.
3. Approve the transaction in your wallet using [Devnet test SOL](https://faucet.solana.com/). Once it finalizes, tap **View deed** to open Solana Explorer.

Each wallet can claim each territory once. If you played offline, choose **Replay online** to record a qualifying run.

### East Bank on Devnet

The demo claim minted one [non-transferable Token-2022 deed](https://explorer.solana.com/address/FQsZfdioic411cgJpUXfTmEQzAYTb3mY5BcwVr9KkUA3?cluster=devnet) for **120 m² of East Bank**. Its on-chain name is **Bearicado · River outpost · 120 m²**.

**Transaction hash**

[2Q79WLWdLbXRaQnn6DUyjHsdkipDFjfRMKadQGudSwDZnfb5Tewq3XX69uF8AtBxeRB9kDTq8Z1BGgu2Eii7P2HU](https://explorer.solana.com/tx/2Q79WLWdLbXRaQnn6DUyjHsdkipDFjfRMKadQGudSwDZnfb5Tewq3XX69uF8AtBxeRB9kDTq8Z1BGgu2Eii7P2HU?cluster=devnet)

[![East Bank on the island map with 120 m² held and the deed confirmed](art/screenshots/deed.jpg)](art/screenshots/deed.jpg)

### Redeem DeFi rewards

During preparation, open **Pause → Trading Post → DeFi rewards**.

1. Choose a provider and link the wallet that signed the original Solana mainnet transaction.
2. Paste that transaction’s public signature, tap **Verify receipt** and sign the verification message.
3. Equip the unlocked finish. Only one ability applies at a time.

| Past activity | Reward |
| --- | --- |
| Jupiter v6 swap | **Ember** cuts barricade repair time by 40%. |
| Marinade liquid staking deposit that credited mSOL | **Frost** halves the first hit you take in each encounter. |

Verification moves no funds. You can claim every territory without trading or staking.

## Play on Android

Play in first person on **Solana Seeker** or another ARM64 device running Android 8 or later. Both builds use the hosted service. You can start without a wallet or API key.

### Install the APK

Download [Bearicado Island 0.27.1](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk) on your phone. Open the APK and tap **Install**. If prompted, allow installation from the app you used to open it.

Move with the left stick, drag on the right to look around and tap glowing objects to interact.

### Build from source

| Tool | Version or setup |
| --- | --- |
| JDK | 17 |
| Android SDK | Platform 36, Build Tools 36.0.0 and Platform Tools |
| Godot | 4.6.1 on your `PATH` |
| Python | 3.11 or later for APK verification |

Set `ANDROID_HOME` to your SDK directory. Add its `platform-tools` directory to your `PATH` for `adb`. The Gradle wrapper selects the build version.

Enable USB debugging, connect your Android device and accept the authorization prompt. Run these commands from the repository root.

```sh
godot --headless --path game --editor --import
cd android
./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

[Android build guide](android/README.md) · [Local server](server/README.md) · [Environment example](server/.env.example)

<details>
<summary>Play on Mac</summary>

With Godot 4.6.1 installed, run these commands from the repository root.

```sh
godot --headless --path game --editor --import
godot --path game
```

Press **E** to interact. Wallet requests open in a browser with Phantom or Solflare.

</details>

## Credits

Built with [Godot Engine](https://godotengine.org/license/) and Solana Mobile’s [Kotlin Compose Minimal template](android/README.md#template). Market data provided by [CoinGecko](https://www.coingecko.com/en/coins/solana).

[Full credits, asset sources and licenses](art/credits.md)
