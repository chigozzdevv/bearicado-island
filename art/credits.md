# Asset credits

- The [character lineup](concepts/characters.png) is Bearicado Island concept art generated during development. It sets the look for the defender, wall crew, runner, and Bear.
- The defender’s snow goggles, clothing, body meshes and poses are original Bearicado Island assets. The outpost, pine forest, and coastline are authored in `game/outpost/`.
- The [snowy spruce texture](../game/assets/textures/spruce.png) is an original AI-generated, four-variant foliage atlas. It is wrapped over curved spruce branches in the 3D world.
- The winter materials are authored under `game/assets/materials/`. The CC0 surface maps are [Rough Wood](https://polyhaven.com/a/rough_wood) and [Roof Slates 03](https://polyhaven.com/a/roof_slates_03) by Rob Tuytel, [Stacked Stone Wall](https://polyhaven.com/a/stacked_stone_wall) by Dimitrios Savva, and [Snow Floor](https://polyhaven.com/a/snow_floor) by eye-candy.xyz, from Poly Haven.
- The winter sky uses Poly Haven’s [Lago d’Isola](https://polyhaven.com/a/lago_disola), a CC0 alpine panorama by Andreas Mischok.
- The ferry horn, lens latch, mooring rope, radio key, wind, gate impact, ice crack, snow footsteps and bear sounds are original synthesized audio. The stereo winter ambience, surface sounds, animal calls, impacts and action variations are synthesized offline. Run `python3 art/tools/audio.py` with NumPy and SciPy to rebuild the WAVs.

- The original full-body defender model uses the *Infinite, 3D Head Scan* by Lee Perry-Smith / Infinite-Realities under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The keeper, scout and runner use fitted MakeHuman CC0 heads and skin maps. The crew portraits were rendered from those same 3D characters. [Source assets, licenses and adaptations](licenses/portraits.txt).

- The watch sword, sleeve meshes, sword finishes, swing trail, impact sound and Aurora chime are original Bearicado Island assets. The title and loading artwork use the game’s own island and bear.
- The grizzly's textured 3D surface is adapted from Mint's [Grizzly Bear](https://mint.gg/free-3d-models/grizzly-bear), released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Bearicado Island adds the fitted skeleton, skin weights, planted gait and combat poses. The reproducible rig fitter is in [art/tools/grizzly.py](tools/grizzly.py).

- The twelve individual head meshes are fitted from three CC0 MakeHuman sources. Run `python3 art/tools/faces.py` to regenerate the meshes. Each villager has unique procedural pigmentation, skin relief and roughness layers over the corresponding MakeHuman base. Run `godot --headless --path game --script ../art/tools/complexion.gd` to regenerate the 24 maps, then import them in Godot.
