# Bearicado Island

**We’re in a bear market.** On Bearicado Island, the survival of a small village depends on how well you defend it against the bears.

In this first-person survival game for **Solana Seeker**, live SOL prices shape each night. When SOL falls, the river freezes. The further it falls, the more bears cross the ice. When SOL recovers, the ice thaws and you can venture into bear territory.

[![Mara pulls a timber sled across the ice as a bear closes in](art/screenshots/escort.jpg)](art/screenshots/escort.jpg)

**[Download the Android APK](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk)** · [East Bank transaction](#east-bank-on-devnet) · [Build from source](#build-from-source) · [Game design](idea.md)

## How the CoinGecko API is used

Look at the top right of the screen above. SOL is **1.8% below its 24-hour high** and the river is calm. Expect **14 bears** at the first crossing. A 5% drop would bring **17**.

The server streams SOL/USD from [CoinGecko](https://www.coingecko.com/en/coins/solana) and tracks the 24-hour high and low. The game, widget and alerts share that feed. The API key stays on the server.

The scroll in the yard shows the forecast. The price keeps updating after you leave, but the number of bears is set for that encounter.

When SOL climbs at least 3% from the low and sits less than 3% below the high, the ice thaws. You can launch an expedition, and only **12 bears** reach the first crossing. [See all river conditions](idea.md#how-sol-changes-the-river).

## Your first night

Choose **Play → Proceed**. You have one minute to prepare once you move or interact. Bring timber to the bell to reinforce Mara’s sled. Deliver the supply tin for twelve extra rounds. Ring the bell to leave early.

### Get Mara across the river

Free Mara’s sled and walk beside her to keep it moving. Bears can go after Mara, the sled or the bridge. Once you lower the ramp, she can finish crossing on her own.

If the bridge holds, **twelve logs** make it home. If it breaks, you’re down to **six**.

### Rescue Iven and hold the village

Iven, the village lookout, is stranded on a raft. Use the winch to bring him ashore. Every time you step away to face a bear, Iven spends longer on the water.

Back at the village, Mara and Iven fight alongside you. Carry six logs from the lodge to each barricade. If you lost half the load, choose which entrance to reinforce and cover the other one yourself.

[![Two bears attack a village barricade while the player holds both entrances](art/screenshots/bridge.jpg)](art/screenshots/bridge.jpg)

## Beyond East Bank

Claim East Bank to open the trail to Pine Ridge, where three signal fires lead you to an injured patrol member. At Frozen Harbour, bring medicine ashore. At Mountain Pass, raise ore and forge iron plates for the gate.

[![Molten iron pours into a mould at the Mountain Pass forge](art/screenshots/forge.jpg)](art/screenshots/forge.jpg)

Each winter lasts **14 nights**. Your land carries over, and larger holdings attract larger packs. Losing a bridge can cut off timber deliveries until you defend it again. You keep the deed.

The standings rank players by land held across [eight territories](idea.md#the-eight-territories), up to **909 m²**.

## How Solana Mobile is used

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

### New since 1 December 2026

The Android app adds wallet sign-in, verified territory deeds and DeFi rewards to the island campaign.

- Check SOL, danger and land held from the **home-screen widget**.
- Tap an **island alert** to enter a defense or expedition.
- Unlock gear and village banners with a verified **Seeker Genesis Token**.

## Play on Android

Use a **Solana Seeker** or another ARM64 device running Android 8 or later. Both builds connect to the hosted service. You can start without a wallet or API key.

### Install the APK

Download [Bearicado Island 0.27.1](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk) on your phone. Open the APK and tap **Install**. If prompted, allow installation from the app you used to open it.

Move with the left stick, drag on the right to look around and tap glowing objects to interact.

### Build from source

Install the [Android prerequisites](android/README.md#requirements), connect your device with USB debugging enabled and run these commands from the repository root.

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
