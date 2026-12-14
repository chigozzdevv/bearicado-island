extends Node3D
## Camera-mounted sleeves and leather gloves fitted to the winter coat.

const Sword = preload("res://characters/defender/sword.gd")
const Sculpture = preload("res://characters/visuals/mesh.gd")
const Lens = preload("res://characters/defender/lens.gd")
const OPEN_GLOVE: ArrayMesh = preload("res://characters/defender/glove.res")
const SWORD_GLOVE: ArrayMesh = preload("res://characters/defender/grip.res")
const WRIST_IN_HILT := Vector3(0.075,-0.018,0.023)
const CLOTH = preload("res://characters/defender/sleeves.gdshader")
const WEAVE = preload("res://assets/textures/garments/weave.png")
const COAT := Color("#375461")
const WOOL := Color("#978e79")
const LEATHER := Color("#60402a")
const BRASS := Color("#988057")

var _arms: Array[Node3D] = []
var _sleeves: Array[Node3D] = []
const Reach := preload("res://characters/defender/reach.gd")
var reach: Reach
const Portage := preload("res://characters/defender/portage.gd")
var haul: Portage
var _depth: Array[ShaderMaterial] = []
var _shift := Vector3.ZERO
var _plant := 0.0
var _pace := 0.0
var _carrying := false
var _carry_weight := 0.0
var _contact_age := 1.0
var _left_glove := MeshInstance3D.new()
var _grip := MeshInstance3D.new()
var _lens := Lens.new()
var _stride := 0.0
var _breath := 0.0
var _work_left := 0.0
var _turn := 0.0
var _alert := false
var _ready_weight := 0.0
var guard := 0.
var _guard := 0.
const SWING_TIME := 0.54

var _swing_age := SWING_TIME
var _swing_side := false
var _charged_cut := false
var _powered := false
var _charge := 0.0
var _blade := Sword.new()
var _field := preload("res://characters/defender/field_kit.gd").new()
var _beam: Light3D
var _night_lantern := true
var _kit := ""
var _night := false
var _rifle_selected := false
var _rifle := preload("res://characters/defender/rifle.gd").new()
var _rifle_shot := 1.0
var _reload_age := 1.5
var _switch_left := 0.0
var _hitstop := 0.0
var _arc := ImmediateMesh.new()
var _ribbon := MeshInstance3D.new()
var _slices: Array[Vector3] = []
var _roots: Array[Vector3] = []
var _sample_times: Array[float] = []
var _finish := "steel"
var _narrow := 0.0


func _ready() -> void:
	var sculpt := Sculpture.new(true, "sleeves")
	for side: float in [-1.0, 1.0]:
		var arm := Sculpture.joint(self, Vector3.ZERO, "LeftGlove" if side < 0.0 else "RightGlove")
		_arms.append(arm)
		_make_sleeve(sculpt, arm, side)
	sculpt.bake(self)
	var material := ShaderMaterial.new()
	material.shader = CLOTH
	material.set_shader_parameter("fiber_map", WEAVE)
	var sleeve := material.duplicate() as ShaderMaterial
	_depth.append(sleeve)
	for arm in _arms:
		for skin: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
			skin.material_override = sleeve if arm==_arms[0] else material
			skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hide := material.duplicate() as ShaderMaterial
	hide.set_shader_parameter("glove",true)
	_left_glove.name = "WatchGlove"
	_left_glove.mesh = OPEN_GLOVE
	_grip.name = "SwordGrip"
	_grip.mesh = SWORD_GLOVE
	for glove: MeshInstance3D in [_left_glove, _grip]:
		glove.material_override = hide
		glove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var palm := hide.duplicate() as ShaderMaterial
	_left_glove.material_override = palm
	_depth.append(palm)
	_arms[0].add_child(_left_glove)
	_arms[1].add_child(_grip)
	_lens.name = "BeaconLens"
	_lens.view_model = true
	_arms[0].add_child(_lens)
	_lens.position = Vector3(0.0,-0.040,-0.104) + Basis.from_euler(Vector3(0.23,-0.33,-2.42)).inverse()*Vector3(0.004,0.038,0.024)
	_lens.basis = Basis.from_euler(Vector3(0.23,-0.33,-2.42)).inverse() * Basis.from_euler(Vector3(-0.48,0.28,0.1))
	_lens.visible = false
	_blade.name = "AuroraSword"
	_blade.view_model = true
	_arms[1].add_child(_blade)
	_arms[1].add_child(_rifle)
	_rifle.hide()
	_arms[1].add_child(_field)
	_field.hide()
	if OS.has_feature("mobile"):
		var glow := OmniLight3D.new()
		glow.position = Vector3(.19,-.29,-.23)
		glow.omni_range = 6.4
		glow.omni_attenuation = .91
		glow.light_energy = 0.94
		_beam = glow
	else:
		var spot := SpotLight3D.new()
		spot.position = Vector3(0.13,-0.13,-0.20)
		spot.light_energy = 1.45
		spot.spot_range = 14.0
		spot.spot_angle = 29.0
		spot.spot_angle_attenuation = 1.7
		spot.shadow_enabled = true
		_beam = spot
	_beam.light_color = Color("#ffe0a6")
	_beam.light_cull_mask = 1
	_beam.hide()
	add_child(_beam)
	get_viewport().size_changed.connect(_fit_viewport)
	_fit_viewport()
	_blade.set_finish(_finish)
	var film := ShaderMaterial.new()
	film.shader = preload("res://characters/defender/trail.gdshader")
	_ribbon.name = "CutTrail"
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon.mesh = _arc
	_ribbon.material_override = film
	add_child(_ribbon)
	# Equipment sits behind the lamp's reflector and only receives light from the scene.
	for part: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false):
		part.layers = 2
	_update_pose(0.0)


func _fit_viewport() -> void:
	var area := get_viewport().get_visible_rect().size
	_narrow = 1.0 - smoothstep(1.0, 1.55, area.x / maxf(area.y, 1.0))
	_blade.rotation = Vector3(-0.44 - _narrow*0.23, 0.12, -0.82 + _narrow*0.43)
	_blade.position = -(_blade.basis * WRIST_IN_HILT)
	if not _rifle_selected: _grip.transform = _blade.transform
	_field.transform = _blade.transform

func set_field_kit(kind: String) -> void:
	if _kit == kind: return
	_kit = kind
	_blade.visible = kind.is_empty() and not _rifle_selected
	_field.visible = not kind.is_empty()
	_field.lamp.visible = kind == "lamp"
	_field.case.visible = kind in ["case","stock"]
	_field.mark.visible = kind == "case"
	_field.bands.visible = kind == "stock"
	_field.timber.visible = kind == "timber"
	_beam.visible = (_night and _night_lantern) or kind == "lamp"


func set_night_lantern(enabled: bool) -> void:
	_night_lantern = enabled
	_beam.visible = (_night and enabled) or _kit == "lamp"


func night_weapon(enabled: bool, rifle: bool, animate_switch: bool) -> void:
	_night = enabled
	if not enabled:
		haul = null
		guard = 0.
		_guard = 0.
	_rifle_selected = enabled and rifle
	_switch_left = .22 if animate_switch else 0.0
	_reload_age = 1.5
	_rifle_shot = 1.0
	_rifle.visible = _rifle_selected
	_blade.visible = not _rifle_selected and _kit.is_empty()
	_grip.visible = true
	_grip.transform = Transform3D(Basis.from_euler(Vector3(-.11,-.18,1.23)),Vector3(.017,-.047,.067)) if _rifle_selected else _blade.transform
	_beam.visible = (_night and _night_lantern) or _kit == "lamp"
	if _beam is SpotLight3D:
		_beam.spot_range = 23.0 if enabled else 14.0
		_beam.spot_angle = 34.0 if enabled else 29.0
	elif _beam is OmniLight3D:
		_beam.omni_range = 9.0 if enabled else 6.4
		_beam.light_energy = 1.07 if enabled else 0.94

func rifle_discharge() -> void:
	_rifle_shot = 0.0
	_rifle.discharge()

func rifle_reload() -> void:
	_reload_age = 0.0

func freeze_contact() -> void:
	_hitstop = .05

func set_motion(gait: RefCounted, turn_rate: float) -> void:
	_stride = gait.phase
	_pace = gait.pace
	_shift = gait.shift
	_plant = gait.landing
	_turn = clampf(turn_rate * 0.024, -0.10, 0.10)


func set_alert(value: bool) -> void:
	_alert = value


func set_finish(id: String) -> void:
	_finish = id
	_blade.set_finish(id)


func set_powered(value: bool) -> void:
	_powered = value


func set_carrying_lens(value: bool) -> void:
	_carrying = value


func confirm_contact() -> void:
	if _swing_age < 0.29 and _contact_age > 0.18:
		_contact_age = 0.0


func swing(powered: bool) -> void:
	_swing_age = 0.0
	_swing_side = not _swing_side
	_charged_cut = powered
	_contact_age = 1.0
	_slices.clear()
	_roots.clear()
	_sample_times.clear()


func react() -> void:
	_work_left = 0.42


func _process(delta: float) -> void:
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	_update_pose(delta)


func _update_pose(delta: float) -> void:
	_breath += delta * 1.9
	_work_left = maxf(0.0, _work_left - delta)
	_ready_weight = lerpf(_ready_weight, 1.0 if _alert else 0.0, 1.0 - exp(-delta * 7.5))
	_swing_age = minf(SWING_TIME, _swing_age + delta)
	_contact_age += delta
	_carry_weight = move_toward(_carry_weight, float(_carrying), delta * 3.4)
	var cradle := smoothstep(0.0, 1.0, _carry_weight)
	_lens.visible = _carrying or _carry_weight > 0.0
	var curl := maxf(cradle, 0.14*_ready_weight)
	var impact := sin(minf(_contact_age / 0.12, 1.0)*PI) * (1.0-smoothstep(0.0, 0.12, _contact_age))
	var load := smoothstep(0.00, 0.080, _swing_age) * (1.0 - smoothstep(0.081, 0.198, _swing_age))
	var cut := smoothstep(0.080, 0.226, _swing_age) * (1.0 - smoothstep(0.255, SWING_TIME, _swing_age))
	var pulse := smoothstep(0.065, 0.13, _swing_age) * (1.0 - smoothstep(0.19, 0.44, _swing_age))
	var intensity := 1.0 if _powered else (pulse if _charged_cut else 0.0)
	_charge = lerpf(_charge, intensity, 1.0 - exp(-18.0 * delta))
	_blade.set_energy(_charge, pulse)
	var bob := cos(_stride * TAU - 0.41) * _pace
	var step := -cos(2.0*_stride*TAU - 1.04)*_pace - _plant*0.24
	var run := smoothstep(3.6,6.4,_shift.length())
	var stride := 0.056 if _kit == "lamp" else 0.031
	var swing := bob*(stride+0.040*run)
	var sway := sin(_stride*TAU-0.44)*_pace
	var inhale := sin(_breath) * 0.003 * (1.0 - _pace)
	var right := _arms[1]
	right.position = Vector3(0.229 - _narrow*0.075 - _ready_weight * 0.021, -0.183 + _ready_weight * 0.016, -0.454)
	right.position += Vector3(sway*0.014 - _turn*0.089, inhale + step*0.014 - 0.028*run - 0.18*swing, swing)
	right.rotation = Vector3(-0.15 - swing*1.35 + 0.017*step, 0.06 + sway*0.041, -0.025 - _turn + 0.32*swing)
	if _swing_side:
		right.position += Vector3(0.069, 0.036, 0.013)*load + Vector3(-0.246, -0.037, -0.139)*cut
		right.rotation += Vector3(-0.05, -0.21, -0.34)*load + Vector3(-0.34, 0.13, 1.54)*cut
	else:
		right.position += Vector3(0.013, -0.088, 0.020)*load + Vector3(-0.186, 0.052, -0.133)*cut
		right.rotation += Vector3(-0.29, -0.07, -0.63)*load + Vector3(-0.28, 0.24, 1.12)*cut
	var contact_direction := -1.0 if _swing_side else 1.0
	right.position += Vector3(0.013*contact_direction,0.009,0.029)*impact
	right.rotation += Vector3(-0.11,0.024,0.075*contact_direction)*impact
	if not _kit.is_empty():
		right.position += Vector3(0.010,-0.057,0.028) if _kit == "lamp" else Vector3(-0.02,0.048,-0.06)
		right.rotation.z -= 0.16
		if _kit=="timber":
			right.rotation.z -= 0.41
			right.position += Vector3(0.075,0.018,-0.055)
	var left := _arms[0]
	var flick := smoothstep(0.0, 0.13, 0.42 - _work_left) * smoothstep(0.0, 0.20, _work_left)
	left.position = Vector3(-0.234 + _narrow*0.060 + _ready_weight*0.024, -0.224 + inhale + step*0.009 + _ready_weight*0.019, -0.422 - swing)
	left.position += Vector3(-0.030,-0.040,0.016)*cut + Vector3(0.041,0.070,-0.154)*flick
	if _kit == "lamp": left.position += Vector3(-0.012,-0.083 - 0.52*swing,0.028)*(1.0-flick)
	left.rotation = Vector3(-0.10 + swing*1.32 - 0.17*flick, -0.47, -0.37 - 0.12*load)
	var carried_at := Vector3(-0.193 + _narrow*0.053, -0.170 + inhale + step*0.005, -0.433 + bob*0.008)
	left.position = left.position.lerp(carried_at + Vector3(-0.016,-0.019,0.016)*cut, cradle)
	left.rotation = left.rotation.lerp(Vector3(0.23,-0.33,-2.42-0.04*load), cradle)
	if _night:
		_switch_left = maxf(0.0,_switch_left-delta)
		var dip := sin(PI*_switch_left/.22)*.136
		_guard = lerpf(_guard,guard,1.-exp(-delta*(24. if guard>_guard else 9.)))
		if _rifle_selected:
			_rifle_shot += delta
			_reload_age = minf(1.5,_reload_age+delta)
			var kick := exp(-_rifle_shot*15.0)
			var mag := sin(PI*_reload_age/1.5)
			var lift := 0.004 * sin(_rifle_shot * 1.8) + inhale
			right.position = Vector3(.193 + bob*.009,-.257 + lift - dip - mag*.09 + step*.007,-.405+kick*.074)
			right.rotation = Vector3(.002+kick*.18-mag*.29,.104,-.085-mag*.41)
			var brace := _guard*(1.-.6*kick)*(1.-.6*mag)
			right.position += Vector3(.112,-.087,.078)*brace
			right.rotation += Vector3(-.27,-.32,-.22)*brace
			left.position = right.transform * Vector3(-.080,0.017-mag*.085,-.305+mag*.198)
			left.rotation = Vector3(0.23-0.30*mag,-1.20+0.15*mag,-2.76+0.28*mag)
			curl = 0.93 - 0.35*mag
			_rifle.animate(delta,_rifle_shot,_reload_age/1.5)
		elif dip > 0.0:
			right.position.y -= dip
	# Shoulder inertia trails the head on turns and on the loaded foot.
	var drift := Vector3(-0.005*_shift.x, -0.007*_plant, 0.004*_shift.z)
	if _rifle_selected:
		drift += Vector3(sway*0.010 - _turn*0.09, -0.022*run + step*0.004, bob*0.011)
	right.position += drift
	left.position += drift
	if reach != null:
		curl = reach.apply(get_parent(),left,right,curl,_night)
		for surface in _depth:
			surface.set_shader_parameter("world_contact",smoothstep(0.78,1.0,reach.weight))
	if haul: curl = haul.pose(delta,get_parent(),left,right,curl,self)
	_left_glove.set_blend_shape_value(0, curl)
	for i in _arms.size():
		var forearm := _sleeves[i]
		var arm := _arms[i]
		var end := Vector3(-0.37 if i == 0 else 0.38, -0.47, -0.035)
		var offset := arm.basis.inverse() * (end - arm.position)
		forearm.quaternion = Quaternion(Vector3.UP, offset.normalized())
		forearm.scale.y = maxf(0.76, offset.length() / 0.52)
	if not _rifle_selected: _update_trail()


func _update_trail() -> void:
	var active_cut := _swing_age > 0.085 and _swing_age < 0.25
	while not _sample_times.is_empty() and _swing_age - _sample_times[0] > 0.072:
		_sample_times.pop_front()
		_slices.pop_front()
		_roots.pop_front()
	if active_cut:
		var held := _arms[1].transform * _blade.transform
		_slices.append(held * Vector3(0.038, 0.89, 0.0))
		_roots.append(held * Vector3(0.004, 0.38, 0.0))
		_sample_times.append(_swing_age)
	if _arc.get_surface_count() > 0:
		_arc.clear_surfaces()
	if _slices.size() < 2:
		return
	var edge := Color("b7dbe4")
	if _powered or _charged_cut:
		edge = Color("ffae66") if _finish=="ember" else (Color("73caff") if _finish=="frost" else Color("76eed2"))
	var fade := 0.48 if _charged_cut or _powered else 0.19
	_arc.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _slices.size():
		var fresh := clampf(1.0-(_swing_age-_sample_times[i])/0.072,0,1)
		_arc.surface_set_color(Color(edge, fresh*fade))
		_arc.surface_add_vertex(_slices[i])
		_arc.surface_set_color(Color(edge, 0.0))
		_arc.surface_add_vertex(_roots[i])
	_arc.surface_end()


func _make_sleeve(sculpt: Sculpture, arm: Node3D, side: float) -> void:
	var sleeve := Sculpture.joint(arm, Vector3.ZERO, "Sleeve")
	_sleeves.append(sleeve)
	var elbow := Vector3(side * 0.159, -0.230, 0.488)
	sleeve.quaternion = Quaternion(Vector3.UP, elbow.normalized())
	# Keep every layer closed against the wrist. The sleeve steers toward
	# the elbow independently of the wrist, including during a work gesture.
	sculpt.tailored(sleeve, Vector3.ZERO, [
		Vector4(-0.018, 0.021, 0.021, 0.0), Vector4(-0.007, 0.036, 0.033, 0.0),
		Vector4(0.009, 0.045, 0.042, 0.0), Vector4(0.034, 0.049, 0.045, 0.0),
	], Color("#20282a"), Sculpture.Surface.LEATHER, 0.015, 1.0, 32)
	sculpt.tailored(sleeve, Vector3.ZERO, [
		Vector4(0.008, 0.040, 0.037, 0.0), Vector4(0.013, 0.049, 0.045, 0.0),
		Vector4(0.017, 0.050, 0.047, 0.0), Vector4(0.020, 0.049, 0.046, 0.0),
		Vector4(0.039, 0.053, 0.050, 0.0), Vector4(0.046, 0.057, 0.054, 0.0),
		Vector4(0.068, 0.062, 0.057, 0.0),
	], WOOL, Sculpture.Surface.KNIT, 0.026, 0.99, 40)
	sculpt.tailored(sleeve, Vector3.ZERO, [
		Vector4(0.043, 0.052, 0.049, 0.0), Vector4(0.046, 0.060, 0.057, 0.0),
		Vector4(0.050, 0.066, 0.062, 0.0), Vector4(0.060, 0.065, 0.061, 0.0),
		Vector4(0.085, 0.064, 0.060, 0.0), Vector4(0.093, 0.073, 0.067, 0.0),
		Vector4(0.104, 0.079, 0.072, 0.001), Vector4(0.116, 0.078, 0.071, -0.002),
		Vector4(0.128, 0.074, 0.068, -0.002), Vector4(0.145, 0.082, 0.074, -0.002),
		Vector4(0.170, 0.084, 0.076, 0.0), Vector4(0.181, 0.077, 0.073, -0.002),
		Vector4(0.191, 0.082, 0.076, -0.004), Vector4(0.215, 0.084, 0.081, -0.004),
		Vector4(0.233, 0.082, 0.078, -0.003), Vector4(0.265, 0.090, 0.084, 0.003),
		Vector4(0.305, 0.094, 0.090, 0.005), Vector4(0.361, 0.093, 0.088, 0.008),
		Vector4(0.448, 0.102, 0.098, 0.002), Vector4(0.566, 0.119, 0.109, 0.0),
	], COAT, Sculpture.Surface.WOOL, 0.103, 0.97, 40)
	# A buckle and a folded leather keeper sit on the strap. Both are
	# built directly into the same joint to avoid detached hardware.
	sculpt.tailored(sleeve, Vector3.ZERO, [
		Vector4(0.050, 0.061, 0.058, 0.0), Vector4(0.052, 0.068, 0.065, 0.0),
		Vector4(0.055, 0.070, 0.067, 0.0), Vector4(0.082, 0.070, 0.067, 0.0),
		Vector4(0.085, 0.069, 0.066, 0.0), Vector4(0.087, 0.063, 0.060, 0.0),
	], LEATHER, Sculpture.Surface.LEATHER, 0.004, 1.0, 40)
	for index in [-1.0, 1.0]:
		sculpt.box(sleeve, Vector3(-0.069, 0.068, index*0.016), Vector3(0.006,0.034,0.0045), BRASS, Vector3.ZERO, Sculpture.Surface.METAL)
		sculpt.box(sleeve, Vector3(-0.071, 0.068 + index*0.015, 0.0), Vector3(0.005,0.004,0.034), BRASS, Vector3.ZERO, Sculpture.Surface.METAL)
		sculpt.oval(sleeve, Vector3(-0.071, 0.068 + index*0.011, 0.016), Vector3(0.005,0.006,0.006), BRASS.lightened(0.14), Vector3.ZERO, Sculpture.Surface.METAL)
	sculpt.box(sleeve,Vector3(-0.070,0.068,0.002),Vector3(0.004,0.023,0.029),LEATHER.lightened(0.06),Vector3.ZERO,Sculpture.Surface.LEATHER)
	sculpt.box(sleeve,Vector3(-0.073,0.068,-0.004),Vector3(0.0035,0.0035,0.023),BRASS,Vector3.ZERO,Sculpture.Surface.METAL)
	sculpt.box(sleeve,Vector3(-0.063,0.068,0.032),Vector3(0.008,0.035,0.011),LEATHER.darkened(0.33),Vector3(0.0,0.53,0.0),Sculpture.Surface.LEATHER)
	sculpt.oval(sleeve,Vector3(-0.067,0.068,0.034),Vector3(0.003,0.008,0.008),BRASS,Vector3(0.0,0.53,0.0),Sculpture.Surface.METAL)
