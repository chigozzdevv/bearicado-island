extends RefCounted

const Profile := preload("res://outpost/profile.gd")
const MODES := ["Performance","Balanced","High"]
const PHONE_WIDTHS := [960,1440,1920]
const MIN_WIDTH := 720

var current := 2
var _viewport: Viewport
var _phone := false
var _width := 0
var _span := 0.0
var _frames := 0
var _slow := 0
var _steady := 0
var _late := 0

static func selected(phone := OS.has_feature("mobile")) -> int:
	var fallback := 0 if phone else 2
	var saved = Profile.data().get_value("graphics","mode",fallback)
	return saved if saved is int and saved >= 0 and saved < MODES.size() else fallback


func apply(view: Viewport, phone: bool, mode: int) -> void:
	current = mode
	view.set_meta(&"graphics_mode",mode)
	_phone = phone
	if OS.has_feature("mobile"):
		Engine.max_fps = 60
		# Bound catch-up work after a stall without changing the 60 Hz simulation.
		Engine.max_physics_steps_per_frame = 4 if mode == 0 else 8
	_viewport = view
	if phone and view is Window:
		var output := DisplayServer.window_get_size()
		var compact := mode==0 and mini(output.x,output.y)>720
		view.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if compact else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	_width = PHONE_WIDTHS[mode]
	_span = 0.0
	_frames = 0
	_steady = 0
	_slow = 0
	_late = 0
	view.msaa_3d = Viewport.MSAA_2X if not phone and mode==2 else Viewport.MSAA_DISABLED
	view.mesh_lod_threshold = [3.0,1.8,1.0][mode]
	resize()


func resize() -> void:
	if not _phone:
		_viewport.scaling_3d_scale = [0.70,0.85,1.0][current]
		return
	var size := DisplayServer.window_get_size()
	# The HUD is composited at the design resolution on high-density phones.
	# Scale the world relative to that render target, avoiding a second reduction.
	if _viewport is Window and _viewport.content_scale_mode==Window.CONTENT_SCALE_MODE_VIEWPORT:
		size = Vector2i(_viewport.get_visible_rect().size)
	_viewport.scaling_3d_scale = scale_for(_width, maxi(size.x,size.y))


static func scale_for(width: int, screen: int) -> float:
	return clampf(float(width)/maxi(1,screen),0.25,1.0)


func sample(delta: float) -> void:
	# Keep the interface stable. Change only the scene after sustained slow frames.
	if not _phone or current!=0 or delta<=0.0: return
	_span += minf(delta,0.1)
	_frames += 1
	if delta > 0.040: _late += 1
	if _span < 1.0: return
	var rate := _frames/_span
	_span = 0
	_frames = 0
	# A fast average can hide a burst of frames that missed two refreshes.
	_slow = _slow+1 if rate < 45 or _late >= 4 else 0
	_steady = _steady+1 if rate > 54 and _late == 0 else 0
	var next := _width
	if rate < 30 or _late >= 8: next = MIN_WIDTH
	elif _slow >= 2: next = maxi(MIN_WIDTH,_width-120)
	_late = 0
	if _steady >= 8: next = mini(PHONE_WIDTHS[0],_width+120)
	if next != _width:
		_width = next
		_slow = 0
		_steady = 0
		resize()
