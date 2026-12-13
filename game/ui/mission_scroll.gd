extends "res://ui/river_scroll.gd"

signal accepted
signal closed

const Profile := preload("res://outpost/profile.gd")
const Cycle := preload("res://world/island_cycle.gd")
const Land := preload("res://world/territories.gd")
const INK := Color("#172d33")
const MISSIONS := {
	"river": "Bring Mara and her timber sled home.",
	"ridge": "Tova’s patrol never came back. Light the three signal fires, find her and keep the pack off her trail.",
	"harbour": "The medicine boat can’t see the shore. Fit the beacon lens, then help bring the cargo in.",
	"pass": "The village needs iron for the gate. Raise the ore, fire up the forge and guard it while you cast the iron.",
	"pine": "The logging trolley is stranded. Release the brake, push the logs to the mill and lock the trolley.",
	"cove": "The catch is still in the ice. Haul in both nets and carry the fish to the shed before the bears reach it.",
	"flats": "The salt pans are freezing over. Open both sluices, light the kiln and keep the bears away.",
	"wharf": "Cargo hangs over open water. Raise the load and follow it along the wharf. Lower it onto the dock."
}
var _key := ""
var _title := Label.new()
var _body := Label.new()
var _task := Label.new()
var _forecast := Label.new()
var _plan := {}
var _go := Button.new()

func _ready() -> void:
	super._ready()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Avenir Next","Roboto","sans-serif"])
	face.font_weight = 580
	var heading := SystemFont.new()
	heading.font_names = PackedStringArray(["Georgia","Noto Serif","serif"])
	heading.font_weight = 760
	for line: Label in [_title,_body,_task,_forecast]:
		add_child(line)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_font_override("font",heading if line==_title else face)
		line.add_theme_font_size_override("font_size",39 if line==_title else (22 if line==_body else 20))
		line.add_theme_color_override("font_color",Color("#70411b") if line==_forecast else INK)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body.add_theme_constant_override("line_spacing",4)
	_go.text = "Proceed"
	_go.add_theme_font_override("font",face)
	_go.add_theme_font_size_override("font_size",24)
	for state: String in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = INK if state=="normal" else Color("#284852")
		style.set_corner_radius_all(6)
		if state=="focus":
			style.draw_center = false
			style.set_border_width_all(2)
			style.border_color = Color("#e1a047")
		_go.add_theme_stylebox_override(state, style)
		_go.add_theme_color_override("font_"+state+"_color",Color("#fff2d0"))
	_go.pressed.connect(proceed)
	add_child(_go)
	resized.connect(_layout)
	_layout()
	set_process(false)

func _layout() -> void:
	var c := size*0.5
	_title.position = c-Vector2(345,174)
	_title.size = Vector2(690,64)
	_forecast.position = c-Vector2(354,108)
	_forecast.size = Vector2(708,40)
	_body.position = c-Vector2(334,61)
	_body.size = Vector2(668,111)
	_task.position = c+Vector2(-347,57)
	_task.size = Vector2(694,45)
	_go.position = c+Vector2(-121,124)
	_go.size = Vector2(242,62)
	queue_redraw()

func refresh(reading: Dictionary) -> void:
	if _plan.is_empty(): return
	var outlook := Cycle.Ice.plan(_plan,reading.kind)
	var change := int(outlook.change)
	var pack := "%d bears" % outlook.count
	if change: pack += "  (%+d)" % change
	var source := "SOL offline"
	if reading.fresh:
		source = Cycle.Weather.price_text(reading)
		if reading.snapshot: source += "  Daily"
		if reading.live and not reading.recent: source += "  ·  Cached"
		elif reading.kind == "thaw": source += "   %.1f%% above 24h low" % reading.recovery
		else: source += "   %.1f%% below 24h high" % reading.drop
	_forecast.text = source + "     ·     " + pack if outlook.count > 0 else source


func present(spec: Dictionary, reading: Dictionary = {}) -> bool:
	if not spec.get("island",false) or not spec.get("gather",false) or spec.get("replay",false) or spec.has("sortie"): return false
	var id: String = spec.get("territory","") if spec.has("journey") else spec.get("relief","")
	var aid := spec.has("relief") and not spec.has("route")
	_key = ("aid_" if aid else "route_") + id
	if id not in MISSIONS or Profile.data().get_value("briefing",_key,false): return false
	_plan = spec
	refresh(reading if not reading.is_empty() else Cycle.Weather.reading({}))
	_title.text = "Bring Mara home" if id == "river" and not aid else Land.title(id)
	message = MISSIONS[id]
	if aid:
		message = Land.relief_task(id) + ". Keep the route open so the village can collect supplies at dawn."
	elif id == "river":
		message = "When SOL falls, more bears cross the ice.\n" + message
	var packed := Cycle.provisions(spec)
	var touch := OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	if packed.size() == 2:
		_task.text = "Supplies delivered. Follow the trail to " + Land.title(id) + "."
	elif packed.has("timber"):
		_task.text = "Timber delivered. Pick up supplies and ring the bell."
	elif id == "river" and not aid:
		_task.text = ("Tap the timber" if touch else "Press E at the timber") + " to brace Mara’s sled. The bell starts the rescue."
	else:
		_task.text = "Pick up timber before leaving the village."
	_body.text = message
	_body.visible_characters = 0
	_elapsed = 0.0
	show()
	set_process(true)
	_go.grab_focus()
	return true

func _process(delta: float) -> void:
	_elapsed += delta
	_body.visible_characters = mini(message.length(),floori(_elapsed*47))
	if _body.visible_characters == message.length(): set_process(false)

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_body.visible_characters = -1
		set_process(false)
		accept_event()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


func cancel() -> void:
	if not visible: return
	hide()
	set_process(false)
	closed.emit()

func proceed() -> void:
	if not visible: return
	hide()
	set_process(false)
	Profile.data().set_value("briefing",_key,true)
	Profile.persist()
	accepted.emit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#06111b99"))
	var c := size*0.5
	var paper := Rect2(c-Vector2(385,220),Vector2(770,440))
	draw_rect(paper.grow(4),Color("#130e0955"))
	draw_texture_rect(_paper,paper,false)
	draw_texture_rect(_linen,paper,false,Color(0.61,0.42,0.24,0.105))
	draw_rect(paper.grow(-16),Color("#81562d78"),false,1.4)
	for side in [-1,1]:
		var y: float = c.y+side*218
		draw_rect(Rect2(c.x-406,y-9,812,18),Color("#63381f"))
		draw_set_transform(Vector2(c.x+396,y-14),PI/2)
		draw_texture_rect(_roll,Rect2(0,0,28,792),false)
		draw_set_transform(Vector2.ZERO)
		var axis: Vector2 = Vector2.RIGHT*side
		draw_line(c+axis*34+Vector2.UP*185,c+axis*145+Vector2.UP*185,Color("#9b6c40"),1.5)
	_seal(c+Vector2.UP*185)
