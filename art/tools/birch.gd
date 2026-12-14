extends SceneTree
## Silver birch bark. Thin horizontal lenticels interrupt the peeling layers.
const WIDTH := 256
const HEIGHT := 512
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 78951
	var flakes := _noise(.028,7314)
	var grain := _noise(.132,3671)
	var stain := _noise(.013,9323)
	var bark := Image.create(WIDTH,HEIGHT,false,Image.FORMAT_RGB8)
	for y in HEIGHT:
		for x in WIDTH:
			var pore := grain.get_pixel(x,y).r
			var peel := flakes.get_pixel(x,y).r
			var knot := stain.get_pixel(x,y).r
			var light := lerpf(.62,.95,peel*.6+pore*.4)+_rng.randf_range(-.047,.062)
			var dark := 1.-smoothstep(.285,.379,knot*.47+peel*.34+pore*.19)
			var tone := Color(light,light-.018,light-.067).lerp(Color("#4b4037"),dark)
			bark.set_pixel(x,y,tone)
	for i in 560:
		var x := _rng.randi_range(0,WIDTH-1)
		var y := _rng.randi_range(0,HEIGHT-1)
		var length := _rng.randi_range(3,14) if i<480 else _rng.randi_range(16,54)
		var pitch := _rng.randf_range(-.14,.11)
		var depth := _rng.randf_range(.27,.96)
		for p in length:
			var edge := pow(sin(p*PI/length),.46)
			var t := int(y+sin(.46*p)*.45+p*pitch)
			var h := roundi(edge*length*.049*_rng.randf_range(.66,1.56))
			for j in range(-h,2):
				var u := posmod(x+p,WIDTH)
				var v := posmod(t+j,HEIGHT)
				var cut := Color("#fff9e6") if j>0 else Color("#211d1c")
				bark.set_pixel(u,v,bark.get_pixel(u,v).lerp(cut,depth*edge))
	quit(bark.save_png("res://assets/textures/birch.png"))


func _noise(rate: float, key: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = key
	noise.frequency = rate
	noise.fractal_octaves = 5
	return noise.get_seamless_image(WIDTH,HEIGHT,false,false,.165)
