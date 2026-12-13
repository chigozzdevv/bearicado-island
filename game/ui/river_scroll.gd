extends Control
## The clock is driven by the running watch, so pause also stops the typewriter.
const WRITING := Color("#202d32")
const TYPE_RATE := 31.0
const OPEN := 0.38
const READ := 4.6
const CLOSE := 0.44
const H := 78.0
var message := ""
var _typed := 0
var _elapsed := 0.0
var _duration := 0.0
var _extent := 0.0
var _width := 0.0
var _font := SystemFont.new()
var _paper := GradientTexture2D.new()
var _roll := GradientTexture2D.new()
var _thaw := false
var _linen := NoiseTexture2D.new()
var _small := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font.font_names = PackedStringArray(["Menlo","Courier New","monospace"])
	_font.font_weight = 620
	_paper.fill_to = Vector2(0,1)
	_paper.gradient = Gradient.new()
	_paper.gradient.offsets = PackedFloat32Array([0,0.075,0.30,0.68,0.93,1.0])
	_paper.gradient.colors = PackedColorArray([Color("#b68e5a"),Color("#e6cf9f"),Color("#faeace"),Color("#f1dfbc"),Color("#e5cc9e"),Color("#bc976a")])
	var grain := FastNoiseLite.new()
	grain.noise_type = FastNoiseLite.TYPE_SIMPLEX
	grain.frequency = 0.44
	grain.fractal_octaves = 3
	_linen.width = 512
	_linen.height = 64
	_linen.noise = grain
	_roll.gradient = Gradient.new()
	_roll.fill_to = Vector2(1,0)
	_roll.gradient.offsets = PackedFloat32Array([0,0.12,0.36,0.65,0.86,1])
	_roll.gradient.colors = PackedColorArray([Color("#684526"),Color("#c2905d"),Color("#ffedbb"),Color("#e7c183"),Color("#ad7841"),Color("#63412b")])
	set_anchors_preset(PRESET_CENTER_TOP)
	hide()

func begin(text: String, thaw: bool) -> void:
	message = text
	accessibility_name = text
	_thaw = thaw
	_typed = 0
	_elapsed = 0.0
	_duration = OPEN + float(message.length()) / TYPE_RATE + READ
	var max_line := 0.0
	for line in text.split("\n"):
		max_line = maxf(max_line, _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	_width = clampf(ceilf(max_line) + 120.0, 486.0, 674.0)
	_small = max_line > _width - 108.0
	custom_minimum_size = Vector2.ZERO
	size = Vector2(_width,H)
	show()
	advance(0)

func dismiss() -> void:
	hide()
	message = ""
	_typed = 0
	_elapsed = 0.0

func advance(delta: float) -> void:
	if not visible: return
	_elapsed += delta
	if _elapsed >= _duration + CLOSE:
		dismiss()
		return
	var opened := smoothstep(0.0,OPEN,_elapsed)
	var closing := smoothstep(_duration,_duration+CLOSE,_elapsed)
	_extent = opened * (1.0-closing)
	modulate.a = smoothstep(0.0,0.15,_elapsed) * (1.0-closing)
	position = Vector2(roundf((get_parent().size.x-_width)*0.5), 79.0-9.0*(1.0-_extent))
	var count := clampi(floori((_elapsed-OPEN)*TYPE_RATE),0,message.length())
	if count != _typed or count == 0 or closing > 0 or _elapsed < OPEN+0.08:
		_typed = count
		queue_redraw()

func _draw() -> void:
	var gap := roundf((1.0-_extent)*(_width*0.5-14.0))
	var rect := Rect2(gap+10,5,_width-2*gap-20,H-10)
	for edge in [4.0,2.0,0.0]:
		var shade := rect.grow(edge)
		shade.position.y += 3.0
		draw_rect(shade, Color(0.01,0.03,0.055,0.15))
	draw_texture_rect(_paper,rect,false)
	draw_texture_rect(_linen,rect,false,Color(0.65,0.45,0.27,0.105))
	for side in [rect.position.y+4, rect.end.y-4]:
		draw_line(Vector2(rect.position.x,side),Vector2(rect.end.x,side),Color("#9469369c"),1)
	if _extent >= 0.995:
		_seal(Vector2(51,39))
		var printed := message.left(_typed).split("\n")
		for i in printed.size():
			var line := printed[i]
			if i == printed.size()-1 and _typed < message.length(): line += "▏"
			draw_string(_font,Vector2(87,33+23*i),line,HORIZONTAL_ALIGNMENT_LEFT,-1,15 if _small else 16,WRITING)
	for x in [gap+8, _width-gap-8]:
		draw_rect(Rect2(x-7,3,14,H-6),Color("#53391f"))
		draw_texture_rect(_roll,Rect2(x-6,2,12,H-4),false)
		for y in [1,H-5]:
			draw_rect(Rect2(x-7,y,14,4),Color("#553b23"))
			draw_line(Vector2(x-6,y+1),Vector2(x+6,y+1),Color("#e3b469"),1)

func _seal(c: Vector2) -> void:
	var ink := Color("#285052")
	draw_circle(c,20.5,ink,false,1.1,true)
	draw_arc(c,18,0,TAU,48,Color(ink,0.58),0.8,true)
	for i in 6:
		var axis := Vector2.UP.rotated(i*TAU/6)
		if _thaw:
			draw_line(c+axis*10,c+axis*14,ink,2,true)
		else:
			draw_line(c,c+axis*14,ink,1.7,true)
			for side in [-1,1]:
				draw_line(c+axis*7,c+axis*11+axis.orthogonal()*side*4,ink,1.6,true)
	if _thaw: draw_circle(c,6,ink,false,2,true)

