extends Control
## The land markers are projected from the same coordinates the player walks on.
const Geography := preload("res://outpost/geography.gd")
const Territories := preload("res://world/territories.gd")
signal chosen(id: String)
var holdings: Array = []
var secured: Array = []
var season := 1
var selected := "river"
var feet := Vector3.INF
var _areas := {}
const ROADS := {
	"pine": [Vector2(0,2),Vector2(-9,-3),Vector2(-14,-4)],
	"cove": [Vector2(23.5,2),Vector2(25,-4)],
	"flats": [Vector2(0,2),Vector2(0,15),Vector2(3,18)],
	"wharf": [Vector2(-20.5,19.8),Vector2(-22.7,12.1)],
	"river": [Vector2(0,2),Vector2(12.4,2),Vector2(22,2),Vector2(23.5,2)],
	"ridge": [Vector2(0,2),Vector2(0,10),Vector2(-1.5,13),Vector2(-7,14),Vector2(-8.59,15.1)],
	"harbour": [Vector2(0,2),Vector2(-5.6,0),Vector2(-9.4,-3.1),Vector2(-13.1,-3.2),Vector2(-16.8,9),Vector2(-18.1,15),Vector2(-20.5,19.8)],
	"pass": [Vector2(0,2),Vector2(-4.8,-1),Vector2(-6.07,-4.2),Vector2(-6.07,-9.26),Vector2(-4.3,-12.1),Vector2(-6.9,-17.2)]
}
class SignalRing extends Control:
	var tint := Color.WHITE
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= 0.04:
			_age = fmod(_age,0.04)
			queue_redraw()

	func _draw() -> void:
		var pulse := fposmod(Time.get_ticks_msec()*0.0006,1.0)
		draw_arc(Vector2.ZERO,10+pulse*19,0,TAU,48,Color(tint,1.0-pulse),2.0,true)

var _ring := SignalRing.new()
const Overhead := preload("res://assets/map/overhead.gd")
const SETTLEMENTS := preload("res://assets/map/settlements.webp")
var _source: Camera3D
var _layers := 0
var _font := SystemFont.new()

func _ready() -> void:
	_font.font_names = PackedStringArray(["Avenir Next","Roboto","sans-serif"])
	_font.font_weight = 700
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.hide()
	add_child(_ring)
	visibility_changed.connect(_release_photo)

# Keep the real camera projection for routes, selections and the player pin.
# Mobile composes the unlocked districts from the island's overhead render.
func frame(camera: Camera3D) -> void:
	queue_redraw()
	if not OS.has_feature("mobile") or DisplayServer.get_name()=="headless": return
	if camera == _source: return
	if is_instance_valid(_source): _source.cull_mask = _layers
	_source = camera
	_layers = camera.cull_mask
	camera.cull_mask = 0


func _chart(camera: Camera3D) -> void:
	var scale_m := size.y/camera.size
	var center := camera.unproject_position(Overhead.CENTRE)
	var extent := Vector2(Overhead.SIZE)*scale_m
	var start := center-extent*.5
	var rect := Rect2(start,extent)
	var whole := Rect2(Vector2.ZERO,Vector2(Overhead.SIZE)*Overhead.SCALE)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#10232d"))
	draw_texture_rect_region(SETTLEMENTS,rect,whole)
	var tiles := Overhead.tiles()
	for id: String in Overhead.AREAS:
		if id not in secured and id not in holdings: continue
		var area: Rect2i = Overhead.AREAS[id]
		var at := start+Vector2(area.position-Overhead.ORIGIN)*scale_m
		var piece := Rect2(at,Vector2(area.size)*scale_m)
		draw_texture_rect_region(SETTLEMENTS,piece,Rect2(tiles[id]))


func _release_photo() -> void:
	if is_visible_in_tree() or not is_instance_valid(_source): return
	_source.cull_mask = _layers
	_source = null

func _exit_tree() -> void:
	if is_instance_valid(_source): _source.cull_mask = _layers

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		for region: Rect2 in _areas:
			if region.has_point(event.position):
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		for region: Rect2 in _areas:
			if region.has_point(event.position):
				accept_event()
				chosen.emit(_areas[region])
				return

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	_areas.clear()
	if not camera or camera.projection != Camera3D.PROJECTION_ORTHOGONAL: return
	if is_instance_valid(_source): _chart(camera)
	_coast(camera)
	var pins := {}
	var tint := {}
	for id: String in Territories.catalog():
		if Territories.plot(id).get("season",1)>season and id not in secured: continue
		var at := camera.unproject_position(Territories.position_of(id, "entry"))
		pins[id] = at
		var earned := id in holdings or id in secured
		var ink := Color("#94e6d9") if earned else Color("#d2dbde")
		if id == selected: ink = Color("#ffca7c")
		tint[id] = ink
		var bounds: Array = Territories.plot(id).bounds
		var near := camera.unproject_position(Vector3(bounds[0],0,bounds[1]))
		var far := camera.unproject_position(Vector3(bounds[0]+bounds[2],0,bounds[1]+bounds[3]))
		_areas[Rect2(near,far-near).abs()] = id
		if not earned and id != selected: continue
		var route := PackedVector2Array()
		for mark: Vector2 in ROADS.get(id,[Vector2(0,2),Vector2(-2,3)]):
			route.append(camera.unproject_position(Vector3(mark.x,0.11,mark.y)))
		route.append(at)
		draw_polyline(route, Color("#14252fc2"), 4.1, true)
		if earned:
			draw_polyline(route,ink,2.0,true)
		else:
			for i in range(1,route.size()):
				draw_dashed_line(route[i-1],route[i],ink,1.65,6.5,true)
	_pin(camera.unproject_position(Vector3(0,0.3,2)),"Village",Color("#fffbf4"),"")
	for id: String in pins:
		_pin(pins[id],Territories.title(id),tint[id],id)
	if feet.is_finite():
		var spot := camera.unproject_position(feet)
		draw_circle(spot,8,Color("#081b28"),true,-1,true)
		draw_circle(spot,5,Color("#72f1ff"),true,-1,true)
		draw_arc(spot,12,0,TAU,28,Color("#cff9ff"),1.6,true)


func _coast(camera: Camera3D) -> void:
	# Each angular sample is connected to the same point on a distant outer
	# ring. Explicit triangles avoid clipping or self-intersections when the
	# viewport changes aspect ratio while the menu opens.
	if size.x < 2.0 or size.y < 2.0: return
	var edge := PackedVector2Array()
	var offshore := PackedVector2Array()
	var points := PackedVector2Array()
	var triangles := PackedInt32Array()
	var centre := camera.unproject_position(Vector3(3.2,-0.65,3.6))
	for n in 225:
		var angle := TAU * n / 224.0
		var point := camera.unproject_position(Geography.shore_point(angle,0.68,-0.65))
		edge.append(point)
		offshore.append(camera.unproject_position(Geography.shore_point(angle,1.65,-0.7)))
		points.append(point)
		points.append(centre + (point-centre).normalized()*size.length()*2.0)
		if n > 0:
			var i := n*2
			triangles.append_array(PackedInt32Array([i-2,i-1,i,i,i-1,i+1]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,PackedColorArray([Color("#10232dfb")]))
	draw_polyline(edge,Color("#adcace8a"),1.8,true)
	draw_polyline(offshore,Color("#adcace48"),1.3,true)


func _pin(at: Vector2, title: String, tint: Color, id: String) -> void:
	var chosen_now := selected == id
	if chosen_now and not id.is_empty():
		title = str(Territories.area(id)) + " m²"
	var offset := Vector2(0,-71)
	match id:
		"ridge": offset = Vector2(45,68)
		"harbour": offset = Vector2(-8,64)
		"river": offset = Vector2(31,-65)
		"pine": offset = Vector2(7,-64)
		"cove": offset = Vector2(0,-80)
		"flats": offset = Vector2(55,20)
		"wharf": offset = Vector2(7,-68)
		"pass": offset = Vector2(-32,-103)
	var width := _font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 26
	var rect := Rect2(Vector2(clampf(at.x+offset.x-width*0.5,size.x*0.36,size.x-width-8.0),
		clampf(at.y+offset.y,8.0,size.y-40.0)),Vector2(width,32))
	draw_line(at,rect.get_center(),Color("#101e27"),3,true)
	draw_line(at,rect.get_center(),tint,1.35,true)
	draw_circle(at,10,Color("#0b171e"),true,-1,true)
	if chosen_now:
		_ring.position = at
		_ring.tint = tint
		_ring.show()
	if id in secured or id in holdings:
		draw_circle(at,7,tint,true,-1,true)
		draw_polyline(PackedVector2Array([at+Vector2(-4,0),at+Vector2(-1,3),at+Vector2(4,-3)]),Color("#0b171e"),2.2,true)
	else:
		draw_arc(at,6,0,TAU,28,tint,2.0,true)
	var box := StyleBoxFlat.new()
	box.bg_color = tint if chosen_now else Color("#0e2029f5")
	box.set_corner_radius_all(5)
	draw_style_box(box,rect)
	draw_string(_font,rect.position+Vector2(13,22),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#13242c") if chosen_now else tint)
	if not id.is_empty():
		_areas[rect.grow(7)] = id
