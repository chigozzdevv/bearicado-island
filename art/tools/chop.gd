extends SceneTree
## Pre-filtered wind waves. RG packs the slope of a periodic surface.
## B carries short broken crests, also used to break up foam along ice.
const SIZE := 512

func _init() -> void:
	var swell := wave(.014,5,77)
	var capillary := wave(.117,3,6838)
	var wind := wave(.028,4,7739)
	var height := PackedFloat32Array()
	height.resize(SIZE*SIZE)
	for y in SIZE:
		for x in SIZE:
			var drift := swell.get_pixel(x,y).r-.5
			var across := wind.get_pixel(x,y).r-.5
			var phase := TAU*(y*12+x*2)/SIZE
			var eddy := TAU*(y*29-x*9)/SIZE
			var long := sin(phase+drift*4.9+across*1.41)
			var small := sin(eddy+across*8.01-drift*2.08)
			var ridge := .48*long+.21*small+.84*drift+.33*across+.24*capillary.get_pixel(x,y).r
			height[y*SIZE+x]=ridge*(1.+.139*ridge)
	var out := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var dx := height[y*SIZE+(x+1)%SIZE]-height[y*SIZE+(x+SIZE-1)%SIZE]
			var dz := height[((y+1)%SIZE)*SIZE+x]-height[((y+SIZE-1)%SIZE)*SIZE+x]
			var top := height[y*SIZE+x]
			var light := smoothstep(.16,1.35,top+.33*wind.get_pixel(x,y).r+.55*dx)
			out.set_pixel(x,y,Color(.5+1.013*dx,.5+.791*dz,light))
	quit(out.save_png("res://assets/textures/chop.png"))

func wave(frequency: float, octaves: int, variation: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = variation
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.fractal_gain = .49
	return noise.get_seamless_image(SIZE,SIZE,false,false,.11,true)
