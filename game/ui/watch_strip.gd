extends Control
## Painted under the labels, with a transparent lower edge to keep the horizon open.
const Art := preload("res://ui/instruments.gd")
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
		Art.paint(self, Art.CROSS, Vector2(123,33))
	if bears.visible:
		Art.paint(self, Art.PAW, Vector2(123,62))
	if price.visible:
		Art.paint(self, Art.SOL, Vector2(size.x - 102.5 - price.get_combined_minimum_size().x, 26))
