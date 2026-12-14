# Bearicado Island credits

The village, coastline, winter clothing, equipment and [materials](../game/assets/materials/) were made for Bearicado Island. The title and loading screens use the game’s scenery.

## Engine, data and mobile services

| Contribution | Source |
| --- | --- |
| Game engine | [Godot Engine](https://godotengine.org/) · [MIT license and copyright](https://godotengine.org/license/) · [Third-party notices](https://github.com/godotengine/godot/blob/4.6.1-stable/COPYRIGHT.txt) |
| SOL/USD prices and 24-hour range | [Data provided by CoinGecko](https://www.coingecko.com/en/coins/solana) |
| Native Android project | Solana Mobile’s [Kotlin Compose Minimal template](https://github.com/solana-mobile/templates) · [Template record](../android/package.json) |
| Wallet connection and signing | [Solana Mobile Wallet Adapter](https://github.com/solana-mobile/mobile-wallet-adapter) |
| Territory deeds | Solana [Token-2022](https://github.com/solana-program/token-2022) on Devnet |
| Android alerts | [Firebase Cloud Messaging](https://firebase.google.com/docs/cloud-messaging) |

The Trading Post checks existing transactions from [Jupiter](https://jup.ag/) and [Marinade](https://marinade.finance/). The [receipt verifier](../server/src/rewards/receipts.ts) defines the supported activities.

## Characters and wildlife

| Asset | Source and adaptation |
| --- | --- |
| Villagers | Twelve faces fitted from three [MakeHuman](https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data) bases, with individual features, eyelids and skin maps. [Portrait sources and authors](licenses/portraits.txt) |
| Watchkeeper | [*Infinite, 3D Head Scan*](https://github.com/mrdoob/three.js/tree/r178/examples/models/gltf/LeePerrySmith) by Lee Perry-Smith / Infinite-Realities. Adapted neckline, eyes, eyelids and roughness map. [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| Gloves | MakeHuman hand geometry reshaped for leather gloves and object grips. [Source and attribution](../game/characters/defender/gloves.txt) |
| Grizzly | Mint’s [Grizzly Bear](https://mint.gg/free-3d-models/grizzly-bear) with a fitted skeleton, skin weights and custom animation. [Rigging tool](tools/grizzly.py) |

The MakeHuman assets and grizzly model use [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

### Motion capture

Human movement uses [retargeted](tools/locomotion.py) clips `16_15`, `16_35`, `09_02` and `16_08`.

The data used in this project was obtained from [mocap.cs.cmu.edu](https://mocap.cs.cmu.edu/). The database was created with funding from NSF EIA-0196217.

## Winter landscape

[Poly Haven](https://polyhaven.com/license) supplied the following CC0 textures and panorama.

| Artist | Work |
| --- | --- |
| Rob Tuytel | [Rough Wood](https://polyhaven.com/a/rough_wood), [Roof Slates 03](https://polyhaven.com/a/roof_slates_03), [Rock 3](https://polyhaven.com/a/rock_3) |
| Dimitrios Savva | [Stacked Stone Wall](https://polyhaven.com/a/stacked_stone_wall) |
| eye-candy.xyz | [Snow Floor](https://polyhaven.com/a/snow_floor) |
| Andreas Mischok | [Lago d’Isola](https://polyhaven.com/a/lago_disola) |

## Art and sound

The [character lineup](concepts/characters.png) and [spruce texture](../game/assets/textures/spruce.png) use AI-generated artwork. The [gameplay screenshots](screenshots/) come from the game.

The [audio tools](tools/audio.py) synthesize the wind, footsteps, cracking ice and bear calls. [Foley and ambience](tools/foley.py) use NumPy and SciPy.

[Game overview](../README.md) · [Game design](../idea.md)
