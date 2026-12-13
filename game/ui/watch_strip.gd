extends Control
## Painted under the labels, with a transparent lower edge to keep the horizon open.
const GOLD := Color("#ffd493")
const MINT := Color("#99eddb")
var health: Control
var bears: Control
var price: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wash := GradientTexture2D.new()
	wash.fill_from = Vector2(0,0)
	wash.fill_to = Vector2(0,1)
	wash.width = 4
	wash.height = 128
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.0,0.39,0.72,1.0])
	wash.gradient.colors = PackedColorArray([Color("#060f19e6"),Color("#081625b8"),Color("#09162359"),Color("#08142000")])
	var backdrop := TextureRect.new()
	backdrop.texture = wash
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.show_behind_parent = true

func bind(ally: Control, pack: Control, market: Control) -> void:
	health = ally
	bears = pack
	price = market
	for item in [ally,pack,market]:
		item.visibility_changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(health): return
	if health.visible:
		var cross := Vector2(123,33)
		draw_rect(Rect2(cross-Vector2(7,2),Vector2(14,4)),MINT)
		draw_rect(Rect2(cross-Vector2(2,7),Vector2(4,14)),MINT)
	if bears.visible:
		var paw := Vector2(123,62)
		for i in 5:
			var ray := Vector2.UP.rotated((i-2)*0.51)
			draw_circle(paw+ray*7.3,1.62,GOLD,true,-1,true)
		draw_circle(paw,4,GOLD,true,-1,true)
		for side in [-1,1]: draw_circle(paw+Vector2(3*side,1.5),2.4,GOLD,true,-1,true)
	if price.visible:
		var start := Vector2(size.x-110-price.get_combined_minimum_size().x, 19)
		for i in 3:
			var offset := start+Vector2(0,i*5.4)
			var skew := 3.5 if i==1 else -3.5
			draw_colored_polygon(PackedVector2Array([offset,offset+Vector2(15,0),offset+Vector2(15+skew,3.3),offset+Vector2(skew,3.3)]), [MINT,Color("#9ed9ea"),Color("#c3c3f8")][i])
