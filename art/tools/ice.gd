extends SceneTree
## Tileable, packed ice relief for the frozen river and glacier.
## R = fissures, G = trapped air and snow, B = fine crystal relief.
const SIZE := 1024
var rng := RandomNumberGenerator.new()
var seams := PackedFloat32Array()

func _init() -> void:
	rng.seed = 749283
	var frost := _seamless(.011,5,1701,0.)
	var grain := _seamless(.165,3,38291,0.)
	var rime := _seamless(.024,6,1711,39.)
	seams.resize(SIZE*SIZE)
	for i in 28:
		var root := Vector2(rng.randf(),rng.randf())*SIZE
		split(root,rng.randf()*TAU,rng.randf_range(221.,847.),rng.randf_range(.55,1.8),3)
	for i in 137:
		var root := Vector2(rng.randf(),rng.randf())*SIZE
		split(root,rng.randf()*TAU,rng.randf_range(26.,148.),.6,1)
	var out := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var n := grain.get_pixel(x,y).r
			var ice := rime.get_pixel(x,y).r
			var air := frost.get_pixel(x,y).r
			var cloudy := smoothstep(.29,.83,ice*.49+air*.41+n*.12)
			var within := minf(1.,.51+sin(ice*19.+air*11.)*.142+n*.43)
			var edge := seams[y*SIZE+x]*within
			var sparkle := smoothstep(.57,.835,n)*smoothstep(.325,.59,ice)
			out.set_pixel(x,y,Color(edge,cloudy,clampf(.62*n+.21*ice+.45*sparkle,0,1)))
	var target := "res://assets/textures/rime.png"
	if OS.get_cmdline_user_args().size(): target = OS.get_cmdline_user_args()[0]
	quit(out.save_png(target))

func _seamless(scale: float, octaves: int, variation: int, warp: float) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = variation
	noise.frequency = scale
	noise.fractal_octaves = octaves
	noise.fractal_gain = .54
	if warp>0:
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = warp
		noise.domain_warp_frequency = .047
	return noise.get_seamless_image(SIZE,SIZE,false,false,.115,true)

func split(from: Vector2, bearing: float, length: float, girth: float, depth: int) -> void:
	var remain := length
	while remain>1.:
		var size := minf(rng.randf_range(4.,38.),remain)
		bearing += rng.randfn(0,.177)
		var heading := Vector2.from_angle(bearing)
		var end := from+heading*size
		var strength := minf(1.,remain/(length*.31))
		var radius := girth*(.28+strength*.72)
		var off := heading.orthogonal()
		for i in ceili(size*1.38):
			var p := from+heading*(i/1.38)
			for j in range(-4,5):
				var weight := exp(-absf(j)/radius)*minf(1.,radius*1.57)
				var dot := Vector2i((p+off*j).round())
				var index := posmod(dot.y,SIZE)*SIZE+posmod(dot.x,SIZE)
				seams[index] = maxf(seams[index],weight)
		if depth>0 and rng.randf()<.124:
			var side := 1. if rng.randi()&1 else -1.
			split(end,bearing+side*rng.randf_range(.504,1.57),remain*rng.randf_range(.14,.55),radius*.59,depth-1)
		remain -= size
		from = end
