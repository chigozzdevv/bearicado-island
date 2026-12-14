# Bearicado Island · Asset credits

## Characters and wildlife

| Asset | Source and adaptations |
| --- | --- |
| Villagers | Twelve faces built from three [MakeHuman](https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data) bases. Each has fitted features, eyelids and individual skin maps. See the [portrait credits](licenses/portraits.txt) for authors and sources. |
| Defender | [*Infinite, 3D Head Scan*](https://github.com/mrdoob/three.js/tree/r178/examples/models/gltf/LeePerrySmith) by Lee Perry-Smith, Infinite-Realities, under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Adapted with a cropped neckline, moving eyes, eyelids and a roughness map. |
| Gloves | MakeHuman hand geometry reshaped for leather gloves and object grips. [Source and attribution](../game/characters/defender/gloves.txt) |
| Grizzly | Mint’s [Grizzly Bear](https://mint.gg/free-3d-models/grizzly-bear) with a fitted skeleton, skin weights and custom animations. [Rigging tool](tools/grizzly.py) |

Human movement uses retargeted clips 16_15, 16_35, 09_02 and 16_08. The data used in this project was obtained from [mocap.cs.cmu.edu](https://mocap.cs.cmu.edu/). The database was created with funding from NSF EIA-0196217.

The MakeHuman assets and grizzly model use [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

## Winter landscape

[Poly Haven](https://polyhaven.com/) supplied the following CC0 textures and panorama.

- Rob Tuytel — [Rough Wood](https://polyhaven.com/a/rough_wood), [Roof Slates 03](https://polyhaven.com/a/roof_slates_03) and [Rock 3](https://polyhaven.com/a/rock_3)
- Dimitrios Savva — [Stacked Stone Wall](https://polyhaven.com/a/stacked_stone_wall)
- eye-candy.xyz — [Snow Floor](https://polyhaven.com/a/snow_floor)
- Andreas Mischok — [Lago d’Isola](https://polyhaven.com/a/lago_disola)

## Island art and sound

The village, coastline, winter clothing, equipment and [materials](../game/assets/materials/) were made for Bearicado Island. The [character lineup](concepts/characters.png) and [spruce texture](../game/assets/textures/spruce.png) use AI-generated artwork. The title and loading screens use the game’s own scenery.

The [audio tools](tools/audio.py) synthesize the wind, footsteps, cracking ice, bear calls and other sounds. [Foley and ambience](tools/foley.py) use NumPy and SciPy.

[Back to Bearicado Island](../README.md)
