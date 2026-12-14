# Bearicado Island

**We’re in a bear market.** On Bearicado Island, the survival of a small village depends on how well you defend it against the bears.

When SOL falls, the river freezes. The further it falls, the more bears cross the ice. When SOL recovers, the ice thaws and you can venture into bear territory.

**[Download the Android APK](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk)** · [Build from source](#build-from-source) · [Game design](idea.md) · [Credits](art/credits.md)

| Escort Mara across the ice | Defend the bridge |
| :---: | :---: |
| ![Mara pulling her timber sled as a bear approaches](art/screenshots/escort.jpg) | ![Two bears press against the village barricade](art/screenshots/bridge.jpg) |
| **Forge iron at Mountain Pass** | **Claim East Bank on Solana** |
| ![Molten iron pouring into a mould](art/screenshots/forge.jpg) | ![The island map showing a confirmed 120 m² deed](art/screenshots/deed.jpg) |

*Android gameplay · [Data provided by CoinGecko](https://www.coingecko.com/en/coins/solana)*

## Play on Android

Bearicado Island is a first-person survival game for **Solana Seeker** and other ARM64 devices running Android 8 or later. Both builds use the hosted service. You can start without a wallet or an API key.

### Install the APK

Download [Bearicado Island 0.27.1](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk) on your phone. Open the APK and tap **Install**. If prompted, allow installation from the app you used to open it.

### Build from source

Install the [Android prerequisites](android/README.md#requirements), connect your device and run these commands from the repository root.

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

## Your first night

Choose **Play → Proceed**. Your first minute starts when you move or interact.

1. **Prepare.** Bring timber and the supply tin to the bell for two sled rails and twelve extra rounds. Ring the bell to leave early.
2. **Escort Mara.** Free her sled, walk beside her and lower the ramp. She can finish crossing while you defend the bridge.
3. **Rescue Iven.** Pull his raft ashore with the winch. Every time you stop to fight, he spends longer on the water.
4. **Defend the village.** Mara and Iven join you. An intact bridge brings home enough timber to brace both entrances. If it breaks, choose one.

Claim East Bank to open Pine Ridge. Each winter lasts 14 nights. Your holdings carry forward, and the standings rank players by land secured across [eight territories](idea.md#the-eight-territories).

## How the CoinGecko API is used

The server streams SOL/USD from CoinGecko and tracks the 24-hour high and low. The game, widget and alerts share that feed. The API key stays on the server.

On a calm night, **14 bears** cross the ice. A 5% drop from the high brings **17**. The yard scroll shows the forecast before you leave. The price keeps moving during the fight, but the pack size stays fixed.

When SOL climbs at least 3% from the low and sits less than 3% below the high, the ice thaws. The opening pack drops to **12** and expeditions open. [See every threshold](idea.md#how-sol-changes-the-river).

## How Solana Mobile is used

### Claim territory

1. Win online. On the map, choose **Link wallet** and sign the account message through Solana Mobile Wallet Adapter.
2. Tap **Claim territory**. The server checks the mission objectives, wave totals and timing, then co-signs the deed.
3. Approve the transaction with [Devnet test SOL](https://faucet.solana.com/). **View deed** opens the finalized, non-transferable Token-2022 token in Solana Explorer.

Each wallet can claim each territory once. If you played offline, choose **Replay online**.

### Redeem DeFi rewards

During preparation, open **Pause → Trading Post → DeFi rewards**.

1. Choose a provider and link the wallet that signed the original Solana mainnet transaction.
2. Paste its public transaction signature, tap **Verify receipt** and sign the verification message.
3. Equip the unlocked finish. Only one ability applies at a time.

| Past activity | Reward |
| --- | --- |
| Jupiter v6 swap | **Ember** cuts barricade repair time by 40%. |
| Marinade liquid staking deposit that credited mSOL | **Frost** halves the first hit you take in each encounter. |

Verification moves no funds. You can claim every territory without trading or staking.

### New since 1 December 2026

The native Android app adds wallet sign-in, verified deeds and DeFi rewards to the island campaign.

- Check SOL, danger and land held from the **home-screen widget**.
- Tap an **island alert** to enter a defense or expedition.
- Unlock gear and village banners with a verified **Seeker Genesis Token**.

## Credits

Built with [Godot Engine](https://godotengine.org/license/) and Solana Mobile’s [Kotlin Compose Minimal template](android/README.md#template). Market data provided by [CoinGecko](https://www.coingecko.com/en/coins/solana).

[Full credits, asset sources and licenses](art/credits.md)
