extends RichTextLabel

const SOURCES := [
	"[url=https://godotengine.org/license/]Godot Engine · MIT[/url]    [url=https://www.coingecko.com/en/coins/solana]Data provided by CoinGecko[/url]",
	"[url=https://github.com/mrdoob/three.js/tree/r178/examples/models/gltf/LeePerrySmith]Infinite, 3D Head Scan[/url] by Lee Perry-Smith / Infinite-Realities. Adapted mesh and textures. [url=https://creativecommons.org/licenses/by/3.0/]CC BY 3.0[/url]",
	"Villager faces and glove geometry by [url=https://static.makehumancommunity.org/about/license.html]MakeHuman · CC0[/url].",
	"Movement adapted from the [url=https://mocap.cs.cmu.edu/]CMU Motion Capture Database[/url] · NSF EIA-0196217.",
	"[url=https://mint.gg/free-3d-models/grizzly-bear]Grizzly Bear by Mint · CC0[/url]. Rig and animation by Bearicado Island.",
	"Panorama and textures by [url=https://polyhaven.com/license]Poly Haven contributors · CC0[/url].",
]


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	text = "\n\n".join(SOURCES)
	meta_clicked.connect(func(link: Variant) -> void: OS.shell_open(str(link)))
