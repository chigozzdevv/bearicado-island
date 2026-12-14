extends Node3D
## The south watch's working harbor. Distances and headings use the old jetty in winter.gd.
const Sculpt := preload("res://characters/visuals/mesh.gd")
const Cartridge := preload("res://characters/defender/lens.gd")
const Deckhand := preload("res://characters/visuals/human.gd")
const FogBell := preload("res://outpost/watch_bell.gd")
const SLED := Vector3(-7.40, 0.0, 14.65)
const BEACON := Vector3(-19.70, -0.05, 20.0)
const MOOR := Vector3(-22.17, -0.88, 30.12)
const BERTH := Vector3(-23.75, -2.06, 31.55)
const OFFSHORE := Vector3(-48, -2.06, 52)
const APPROACH_SECONDS := 12.0
const DECK_CARGO := [Vector3(-0.42, 0.75, 0.81), Vector3(0.42, 0.75, 0.81), Vector3(-0.37, 0.75, 1.66)]

const WOOD := Color("#765539")
const PINE := Color("#b49367")
const TAR := Color("#302e2d")
const STEEL := Color("#697879")
const BRASS := Color("#c39757")
const OCHRE := Color("#ce5c31")
const BLUE := Color("#325968")
const CREAM := Color("#e5d9b9")
const FROST := Color("#e4edf0")
const ROPE := Color("#bfa780")
const RUBBER := Color("#282e33")

var _sled_lens: Node3D
var _lit_lens: Node3D
var _cold_lens: Node3D
var _fitted_cartridge: Node3D
var _lamp: OmniLight3D
var _shutter: Node3D
var _ship: Node3D
var _towline: Node3D
var _bow_line: Node3D
var _cases: Array[Node3D] = []
var _deckwork := 0.0
var _cargo := 3
var _deckhand: Deckhand
var _bell: FogBell
var _stage := "salvage"
var _travel := 0.0
var _time := 0.0
var _ring_time := 0.0
var water: ShaderMaterial


func _ready() -> void:
	var sculpt := Sculpt.new()
	_build_sled(sculpt)
	_build_beacon(sculpt)
	_build_kestrel(sculpt)
	_build_mooring(sculpt)
	sculpt.bake()
	_finish_surfaces()
	set_stage(_stage)


func reset_harbor() -> void:
	_cargo = 3
	_travel = 0.0
	_time = 0.0
	_ring_time = 0.0
	set_stage("salvage")


func set_stage(stage: String, unload_all := true) -> void:
	if stage == "inbound" and _stage != stage:
		_travel = 0.0
	_stage = stage
	if _ship == null:
		return
	var lit := stage in ["inbound", "moor", "secured"]
	_sled_lens.visible = stage == "salvage"
	_lit_lens.visible = lit
	_cold_lens.visible = not lit
	_fitted_cartridge.visible = lit
	_shutter.visible = lit
	_lamp.visible = lit
	_towline.visible = stage == "secured"
	_deckwork = 1.3 if stage == "secured" else 0.0
	_deckhand.set_pose("interact" if stage == "moor" else "idle", 0.55)
	_deckhand.rotation.y = -1.35 if stage in ["moor", "secured"] else -0.6
	if stage in ["moor", "secured"]:
		_travel = APPROACH_SECONDS
	elif stage != "inbound":
		_travel = 0.0
	if unload_all: set_cargo(_cargo)
	advance(0.0)


func set_cargo(count: int) -> void:
	_cargo = clampi(count, 0, 3)
	var secured := _stage == "secured"
	for i in _cases.size():
		var crate := _cases[i]
		crate.visible = i < _cargo
		var carrier: Node3D = self if secured else _ship
		if crate.get_parent() != carrier:
			crate.reparent(carrier, false)
		crate.position = Vector3(-22.7 + 0.68*i, -0.10, 24.32) if secured else DECK_CARGO[i]


func ship_berthed() -> bool:
	return _travel >= APPROACH_SECONDS


func ring_bell() -> void:
	_ring_time = 2.4


func advance(delta: float) -> void:
	if _ship == null:
		return
	_time += delta
	if _stage == "inbound":
		_travel = minf(APPROACH_SECONDS, _travel + delta)
	# The skipper bleeds off speed over the final boat length and brings the bow alongside.
	var progress := _travel / APPROACH_SECONDS
	var t := 1.0 - pow(1.0 - progress, 1.55)
	var turn := Vector3(-20.6, -2.06, 41.2)
	var lead := BERTH + Vector3(sin(0.24), 0.0, cos(0.24)) * 3.95
	var pos := OFFSHORE.bezier_interpolate(turn, lead, BERTH, t)
	var forward := OFFSHORE.bezier_derivative(turn, lead, BERTH, t)
	var swell := lerpf(1.0, 0.38, t)
	_ship.position = pos + Vector3.UP * sin(_time * 1.9) * 0.065 * swell
	_ship.rotation = Vector3(0.018*sin(_time*1.15)*swell, atan2(-forward.x, -forward.z), 0.034*sin(_time*1.48+0.6)*swell)
	if water:
		water.set_shader_parameter("vessel",Vector2(pos.x,pos.z))
		water.set_shader_parameter("bow",Vector2(forward.x,forward.z).normalized())
		water.set_shader_parameter("headway",(1.0-smoothstep(0.72,1.0,progress)) if _stage=="inbound" else 0.0)
	_shutter.rotation.y = fmod(_time * 1.35, TAU)
	_lamp.light_energy = 1.7 + 0.4 * pow(maxf(0, cos(_shutter.rotation.y)), 6)
	if _deckwork > 0.0:
		_deckwork = maxf(0, _deckwork - delta)
		_deckhand.set_pose("work", sin(PI * _deckwork / 1.3))
	# The heaving line clears the outer rail and drops within reach before the crew ties it off.
	var throw_phase := clampf((_travel - APPROACH_SECONDS + 0.82) / 0.82, 0.0, 1.0)
	_bow_line.visible = _stage != "secured" and throw_phase > 0.01
	if _bow_line.visible:
		_bow_line.position = _ship.position + Vector3(0.98, 0.95, -1.66).rotated(Vector3.UP, _ship.rotation.y)
		_bow_line.position.y += 0.17 * sin(PI*throw_phase)
		_bow_line.scale = Vector3.ONE * maxf(0.01, smoothstep(0.0, 1.0, throw_phase))
	_ring_time = maxf(0.0, _ring_time - delta)
	_bell.set_swing(0.52 * sin((2.4 - _ring_time) * 11.5) * pow(_ring_time / 2.4, 1.4))


func _build_sled(s: Sculpt) -> void:
	var sled := Sculpt.joint(self, SLED, "FishersSledge")
	sled.rotation.y = -0.43
	_solid(sled, Vector3(0, 0.39, 0.07), Vector3(1.02, 0.77, 2.35))
	for side: float in [-1, 1]:
		var x := side * 0.43
		var curve: Array[Vector3] = [Vector3(x, 0.065, -1.41), Vector3(x, 0.10, -1.58),
			Vector3(x, 0.22, -1.75), Vector3(x, 0.41, -1.78), Vector3(x, 0.49, -1.73)]
		_plank(s, sled, Vector3(x, 0.075, 1.27), curve[0], 0.095, 0.105, WOOD)
		for j in range(curve.size() - 1):
			_plank(s, sled, curve[j], curve[j+1], 0.098, 0.092, PINE)
		for z: float in [-1.02, 0.02, 0.96]:
			_plank(s, sled, Vector3(x, 0.1, z+0.11), Vector3(x, 0.43, z), 0.083, 0.11, WOOD)
		s.strand(sled, [Vector3(x, 0.49, -1.73), Vector3(x*0.8, 0.26, -2.0), Vector3(x*0.55, 0.02, -2.21), Vector3(0.03, 0.03, -2.45)], 0.017, ROPE)
	for i in 5:
		s.box(sled, Vector3(-0.40 + 0.20*i, 0.42, -0.04), Vector3(0.183, 0.08, 2.63), PINE.darkened(0.035*(i%3)))
	for z: float in [-0.57, 0.58]:
		s.box(sled, Vector3(0, 0.5, z), Vector3(0.92, 0.075, 0.95), WOOD)
		for row in 3:
			for side: float in [-1, 1]:
				s.box(sled, Vector3(side*0.47, 0.56 + row*0.105, z), Vector3(0.063, 0.088, 1), PINE)
				s.box(sled, Vector3(0, 0.56 + row*0.105, z+side*0.47), Vector3(0.92, 0.088, 0.058), PINE.darkened(0.12))
		for x: float in [-0.43, 0.43]:
			for end: float in [-0.44, 0.44]:
				s.box(sled, Vector3(x, 0.66, z+end), Vector3(0.065, 0.34, 0.065), WOOD)
	# Exposed fasteners and a diagonal brace break up the long slats.
	for side: float in [-1, 1]:
		for z: float in [-1.01, -0.13, 0.13, 1.00]:
			for y: float in [0.56, 0.77]:
				s.oval(sled, Vector3(side*0.505, y, z), Vector3(0.013, 0.026, 0.026), TAR)
	var catch := Sculpt.joint(sled, Vector3.ZERO, "HerringCatch")
	# Silver herring lie head-to-tail in the open front crate.
	for i in 7:
		var at := Vector3(-0.31+0.103*i, 0.77 + 0.011*(i%3), -0.58+0.049*sin(i))
		var dir := 1 if i%2 == 0 else -1
		s.oval(catch, at, Vector3(0.11, 0.125, 0.64), Color("#b4c6bc"))
		s.oval(catch, at+Vector3(0, 0.022, 0), Vector3(0.091, 0.091, 0.50), Color("#688779"))
		for side: float in [-1, 1]:
			s.taper(catch, at+Vector3(0, 0.012, 0.24*dir), at+Vector3(side*0.07, 0.016, 0.36*dir), 0.018, 0.004, STEEL, 5)
		s.oval(catch, at+Vector3(0.038, 0.029, -0.21*dir), Vector3.ONE*0.021, TAR)
	# The mechanic's open tool roll exposes the missing cartridge at hand height.
	var roll := Sculpt.joint(sled, Vector3(0.08, 0.81, 0.57), "ToolRoll")
	var canvas := Color("#a96745")
	s.box(roll, Vector3(0, -0.028, 0), Vector3(0.67, 0.092, 0.63), Color("#44403a"), Vector3(-0.03, 0.02, 0.015))
	s.box(roll, Vector3(0, 0.019, 0), Vector3(0.58, 0.033, 0.55), canvas)
	for side: float in [-1, 1]:
		s.taper(roll, Vector3(-0.29, 0.048, 0.227*side), Vector3(0.29, 0.048, 0.227*side), 0.036, 0.044, canvas.lightened(0.08), 12)
		s.box(roll, Vector3(-0.21, 0.035, 0.155*side), Vector3(0.105, 0.025, 0.056), WOOD)
	_sled_lens = Cartridge.new()
	_sled_lens.name = "CratedFresnelLens"
	_sled_lens.position = Vector3(0.12, 0.91, 0.55)
	_sled_lens.quaternion = Quaternion(Vector3.BACK, Vector3(0.48, 0.86, 0.15).normalized())
	sled.add_child(_sled_lens)


func _lens(s: Sculpt, parent: Node3D, powered: bool) -> void:
	for y: float in [0.08, 0.54]:
		s.taper(parent, Vector3.UP*(y-0.035), Vector3.UP*(y+0.026), 0.264, 0.255, BRASS, 28)
	for i in 9:
		var y := 0.13+i*0.045
		var radius := 0.19+0.048*sin(PI*float(i+1)/10.0)
		var tint := Color("#f9e4ab") if powered else Color("#87b9af")
		s.taper(parent, Vector3.UP*y, Vector3.UP*(y+0.025), radius-0.012, radius, tint, 28)
		s.taper(parent, Vector3.UP*(y+0.025), Vector3.UP*(y+0.044), radius, radius-0.018, tint.darkened(0.15), 28)
	for i in 4:
		var radial := Vector3(sin(TAU*i/4.0), 0, cos(TAU*i/4.0))*0.243
		s.taper(parent, radial+Vector3.UP*0.09, radial+Vector3.UP*0.52, 0.012, 0.012, BRASS, 8)
	if powered:
		s.glow(parent, Vector3.UP*0.31, Vector3(0.34, 0.36, 0.34), Color("#ffd397"))


func _build_beacon(s: Sculpt) -> void:
	var tower := Sculpt.joint(self, BEACON, "SouthLeadingLight")
	_solid(tower, Vector3(0, 1.05, 0), Vector3(0.91, 2.1, 0.91))
	s.taper(tower, Vector3.DOWN*0.13, Vector3.UP*0.16, 0.66, 0.57, STEEL, 8)
	s.taper(tower, Vector3.UP*0.16, Vector3.UP*1.36, 0.49, 0.32, OCHRE, 12)
	s.taper(tower, Vector3.UP*1.36, Vector3.UP*1.76, 0.32, 0.295, CREAM, 12)
	s.taper(tower, Vector3.UP*1.76, Vector3.UP*2.01, 0.295, 0.44, OCHRE, 12)
	s.taper(tower, Vector3.UP*2.0, Vector3.UP*2.12, 0.49, 0.45, TAR, 20)
	for i in 6:
		var radial := Vector3(sin(TAU*i/6.0), 0, cos(TAU*i/6.0))*0.386
		s.taper(tower, radial+Vector3.UP*2.1, radial+Vector3.UP*2.83, 0.019, 0.025, STEEL, 8)
	s.taper(tower, Vector3.UP*2.82, Vector3.UP*2.89, 0.505, 0.51, TAR, 24)
	s.taper(tower, Vector3.UP*2.89, Vector3.UP*3.12, 0.51, 0.06, OCHRE, 24)
	s.taper(tower, Vector3.UP*3.095, Vector3.UP*3.19, 0.097, 0.041, BRASS, 12)
	_lit_lens = Sculpt.joint(tower, Vector3.UP*2.15, "BeaconLens")
	_lens(s, _lit_lens, true)
	_cold_lens = Sculpt.joint(tower, Vector3.UP*2.15, "UnlitHousing")
	_lens(s, _cold_lens, false)
	# The cartridge clips into the service port below the fixed lantern drum.
	var port := Sculpt.joint(tower, Vector3(0.16, 1.5, -0.29), "FocusPort")
	port.rotation.y = 2.64
	s.box(port, Vector3(0, 0, -0.006), Vector3(0.25, 0.29, 0.045), TAR)
	s.taper(port, Vector3.ZERO, Vector3.BACK*0.040, 0.090, 0.089, BRASS, 32)
	s.taper(port, Vector3.BACK*0.040, Vector3.BACK*0.043, 0.071, 0.071, TAR, 28)
	_fitted_cartridge = Cartridge.new()
	_fitted_cartridge.name = "FittedCartridge"
	_fitted_cartridge.position = Vector3.BACK*0.057
	port.add_child(_fitted_cartridge)
	_shutter = Sculpt.joint(tower, Vector3.UP*2.45, "RotatingReflector")
	s.oval(_shutter, Vector3(0, 0, 0.19), Vector3(0.39, 0.40, 0.088), BRASS)
	_light_cone()
	_lamp = OmniLight3D.new()
	_lamp.position.y = 2.46
	_lamp.light_color = Color("#ffce80")
	_lamp.omni_range = 8
	tower.add_child(_lamp)
	_bell = FogBell.new()
	_bell.name = "HarborFogBell"
	_bell.position = Vector3(1.02, 0.0, -0.04)
	_bell.rotation.y = 0.30
	tower.add_child(_bell)


func _light_cone() -> void:
	# A single translucent shell catches the mist along the rotating beam.
	var mist := SurfaceTool.new()
	mist.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LAYERS := [Vector3(.34,.168,.56),Vector3(2.6,.59,.22),Vector3(8.8,1.98,.058),Vector3(16.,3.5,0.)]
	for i in 18:
		for n in LAYERS.size()-1:
			# The sweep is visible from within as well as across the harbour.
			for corner in [0,1,2,2,1,3,2,1,0,3,1,2]:
				var level: Vector3 = LAYERS[n+corner/2]
				var angle := TAU*float(i+corner%2)/18.
				mist.set_normal(Vector3(sin(angle),cos(angle),.22-.175*cos(angle)).normalized())
				mist.set_color(Color(1.,.79,.44,level.z))
				mist.add_vertex(Vector3(level.y*sin(angle),level.y*cos(angle)-level.x*.175,-level.x))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/materials/glow.gdshader")
	mat.set_shader_parameter("beam",true)
	mist.set_material(mat)
	mist.index()
	var cone := MeshInstance3D.new()
	cone.name = "Sweep"
	cone.mesh = mist.commit()
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shutter.add_child(cone)


func _build_mooring(s: Sculpt) -> void:
	var mooring := Sculpt.joint(self, MOOR, "JettyBitt")
	mooring.rotation.y = 0.24
	s.taper(mooring, Vector3.DOWN*0.29, Vector3.UP*0.78, 0.104, 0.13, TAR, 12)
	s.taper(mooring, Vector3.UP*0.73, Vector3.UP*0.81, 0.138, 0.14, STEEL, 12)
	s.taper(mooring, Vector3(0, 0.65, -0.29), Vector3(0, 0.65, 0.29), 0.036, 0.036, STEEL, 10)
	_solid(mooring, Vector3(0, 0.29, 0), Vector3(0.25, 0.92, 0.25))
	for level in 3:
		_rope_loop(s, mooring, Vector3.UP*(0.41+level*0.043), 0.145, 0.019)
	_towline = Sculpt.joint(self, Vector3.ZERO, "SecuredMooringLine")
	var cleat := BERTH + Vector3(0.98, 0.95, -1.66).rotated(Vector3.UP, 0.24)
	var bitt := MOOR+Vector3.UP*0.53
	s.strand(_towline, [bitt, bitt.lerp(cleat, 0.42)+Vector3.DOWN*0.19, cleat], 0.025, ROPE)
	_bow_line = Sculpt.joint(self, cleat, "HeavingLine")
	var rail := MOOR + Vector3.UP*0.84
	var end := MOOR + Vector3(0.44, 0.04, -0.10)
	s.strand(_bow_line, [Vector3.ZERO, rail.lerp(cleat, 0.55)-cleat+Vector3.DOWN*0.16,
		rail-cleat, rail-cleat+Vector3(0.12, 0.01, -0.03), end-cleat], 0.022, ROPE)
	_rope_loop(s, _bow_line, end-cleat+Vector3.RIGHT*0.08, 0.086, 0.016)


func _rope_loop(s: Sculpt, parent: Node3D, at: Vector3, radius: float, thickness: float) -> void:
	var points: Array[Vector3] = []
	for i in 17:
		var angle := TAU*i/16.0
		points.append(at+Vector3(cos(angle), 0, sin(angle))*radius)
	s.strand(parent, points, thickness, ROPE)


func _build_kestrel(s: Sculpt) -> void:
	_ship = Sculpt.joint(self, OFFSHORE, "Kestrel")
	_hull()
	# A narrow forward wheelhouse leaves a clear working deck for the delivery.
	s.box(_ship, Vector3(0, 1.0, -0.66), Vector3(1.67, 0.65, 1.69), CREAM)
	var windows := MeshInstance3D.new()
	windows.name = "PilothouseGlazing"
	var glass_box := BoxMesh.new()
	glass_box.size = Vector3(1.54, 0.54, 1.51)
	windows.mesh = glass_box
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#425f65")
	glass.metallic = 0.55
	glass.roughness = 0.13
	windows.material_override = glass
	windows.position = Vector3(0, 1.55, -0.66)
	_ship.add_child(windows)
	for side: float in [-1, 1]:
		var x := 0.79*side
		for z: float in [-1.45, -0.79, -0.45, 0.12]:
			_plank(s, _ship, Vector3(x*1.05, 1.27, z), Vector3(x, 1.85, z), 0.071, 0.065, CREAM)
		s.box(_ship, Vector3(x, 1.29, -0.66), Vector3(0.095, 0.085, 1.72), PINE)
		s.box(_ship, Vector3(x, 1.82, -0.66), Vector3(0.10, 0.105, 1.74), CREAM)
		s.box(_ship, Vector3(x*1.055, 1.06, -0.77), Vector3(0.044, 0.05, 0.21), BRASS)
		for position_z: float in [-1.85, 0.98, 1.89]:
			var edge := Vector3(side*1.035, 0.68, position_z)
			s.strand(_ship, [edge+Vector3.UP*0.15, edge+Vector3(side*0.103, -0.10, 0.03)], 0.013, ROPE)
			s.oval(_ship, edge+Vector3(side*0.118, -0.27, 0.035), Vector3(0.165, 0.43, 0.18), RUBBER, Vector3(0.12, 0, side*-0.1))
		# Bulwark and bow rails follow the hull's narrowing shoulders.
		var top: Array[Vector3] = [Vector3(side*1.025, 1.09, 2.25), Vector3(side*1.05, 1.08, 1.04),
			Vector3(side*1.06, 1.15, -0.87), Vector3(side*0.92, 1.26, -1.94), Vector3(side*0.59, 1.39, -2.61),
			Vector3(side*0.09, 1.53, -3.16)]
		s.strand(_ship, top, 0.023, STEEL)
		for point in top:
			s.taper(_ship, point-Vector3.UP*0.39, point, 0.021, 0.017, STEEL, 8)
		s.box(_ship, Vector3(side*0.79, 1.96, -0.58), Vector3(0.19, 0.12, 0.26), TAR)
		var nav_color := Color("#e05b47") if side < 0 else Color("#70d29d")
		s.glow(_ship, Vector3(side*0.86, 1.99, -0.59), Vector3(0.083, 0.10, 0.15), nav_color)
	s.box(_ship, Vector3(0, 1.89, -0.67), Vector3(1.93, 0.135, 1.99), OCHRE)
	s.box(_ship, Vector3(0, 1.97, -0.66), Vector3(1.86, 0.035, 1.88), FROST)
	for x: float in [-0.73, 0, 0.73]:
		s.box(_ship, Vector3(x, 1.55, -1.45), Vector3(0.072, 0.61, 0.065), CREAM)
	s.taper(_ship, Vector3(0.19, 1.98, -0.46), Vector3(0.19, 3.59, -0.46), 0.052, 0.028, STEEL, 10)
	s.taper(_ship, Vector3(-0.31, 2.91, -0.46), Vector3(0.68, 2.91, -0.46), 0.031, 0.031, STEEL, 8)
	s.taper(_ship, Vector3(-0.24, 2.01, -0.08), Vector3(-0.27, 2.66, -0.04), 0.108, 0.088, TAR, 16)
	s.taper(_ship, Vector3(-0.27, 2.64, -0.04), Vector3(-0.27, 2.69, -0.04), 0.102, 0.111, STEEL, 16)
	s.taper(_ship, Vector3(0.48, 1.99, -0.11), Vector3(0.58, 3.26, 0.04), 0.011, 0.005, STEEL, 6)
	s.strand(_ship, [Vector3(0.19, 3.35, -0.46), Vector3(0, 2.23, 0.69), Vector3(0, 1.05, 2.22)], 0.007, TAR)
	s.strand(_ship, [Vector3(0.19, 3.34, -0.46), Vector3(0.10, 2.36, -1.68), Vector3(0, 1.38, -2.85)], 0.007, TAR)
	s.glow(_ship, Vector3(0.19, 3.51, -0.46), Vector3(0.091, 0.12, 0.091), Color("#ffdda1"))
	_life_ring(s)
	_deckhand = Deckhand.new()
	_deckhand.name = "Deckhand"
	_deckhand.role = "runner"
	_deckhand.position = Vector3(0.46, 0.735, 1.72)
	_ship.add_child(_deckhand)
	var bight := Sculpt.joint(_deckhand.left_mitten(), Vector3(0, -0.39, -0.005), "HeavingLine")
	bight.rotation.z = 1.26
	for loop in 3:
		_rope_loop(s, bight, Vector3(0.10, 0.016*loop, 0), 0.109-0.005*loop, 0.009)
	for at: Vector3 in DECK_CARGO:
		var crate := Sculpt.joint(_ship, at, "MedicineCase")
		_medicine_case(s, crate)
		_cases.append(crate)
	_rope_loop(s, _ship, Vector3(0, 0.90, -2.05), 0.23, 0.023)
	_rope_loop(s, _ship, Vector3(0, 0.925, -2.05), 0.20, 0.023)
	s.taper(_ship, Vector3(0.96, 0.82, -1.65), Vector3(0.98, 0.95, -1.65), 0.044, 0.040, STEEL, 10)
	var nameplate := Label3D.new()
	nameplate.text = "KESTREL"
	nameplate.font_size = 64
	nameplate.pixel_size = 0.0029
	nameplate.outline_size = 0
	nameplate.modulate = CREAM
	nameplate.position = Vector3(1.076, 0.52, -0.46)
	nameplate.rotation.y = PI/2
	_ship.add_child(nameplate)


func _life_ring(s: Sculpt) -> void:
	var at := Vector3(0.85, 1.30, -0.22)
	for i in 28:
		var a := TAU*i/28.0
		var b := TAU*(i+1)/28.0
		var start := at + Vector3(0, cos(a), sin(a))*0.201
		var end := at + Vector3(0, cos(b), sin(b))*0.201
		s.taper(_ship, start, end, 0.051, 0.051, CREAM if i%7 < 2 else OCHRE, 10)


func _medicine_case(s: Sculpt, crate: Node3D) -> void:
	var color := Color("#5e715d")
	s.box(crate, Vector3.UP*0.16, Vector3(0.64, 0.33, 0.59), color)
	s.box(crate, Vector3.UP*0.34, Vector3(0.68, 0.075, 0.62), color.lightened(0.09))
	for side: float in [-1, 1]:
		s.box(crate, Vector3(side*0.23, 0.38, 0), Vector3(0.052, 0.016, 0.61), ROPE)
		s.box(crate, Vector3(side*0.23, 0.21, 0.303), Vector3(0.052, 0.32, 0.02), ROPE)
		s.box(crate, Vector3(side*0.23, 0.21, 0.319), Vector3(0.069, 0.068, 0.022), STEEL)
	s.strand(crate,[Vector3(-.23,.38,0),Vector3(-.071,.493,0),Vector3(.112,.493,0),Vector3(.23,.38,0)],.017,ROPE)
	# Cold-chain cases carry a blue snowflake stenciled on their lids.
	for angle: float in [0, PI/3, -PI/3]:
		s.box(crate, Vector3.UP*0.383, Vector3(0.023, 0.006, 0.23), FROST, Vector3(0, angle, 0))


func _hull() -> void:
	# Station offsets describe a hard-chine working launch. Each cross-section
	# has its own sheer height and beam; the raised stem cuts down into a V keel.
	var stations: Array[Vector3] = [Vector3(-3.27, 0.033, 1.15), Vector3(-2.91, 0.42, 1.00),
		Vector3(-2.44, 0.76, 0.88), Vector3(-1.75, 0.984, 0.78), Vector3(-0.8, 1.075, 0.74),
		Vector3(0.38, 1.09, 0.73), Vector3(1.40, 1.06, 0.73), Vector3(2.27, 0.98, 0.74), Vector3(2.58, 0.88, 0.76)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull_points := PackedVector3Array()
	for i in range(stations.size()-1):
		var a := stations[i]
		var b := stations[i+1]
		for side: float in [-1, 1]:
			var left := _station(a, side)
			var right := _station(b, side)
			for j in range(left.size()-1):
				var enamel: Color = [Color("#703f37"), Color("#9b5148"), Color("#ded2b2"), Color("#244353"), BLUE, TAR][j]
				var outward := Vector3(side, -0.32 if j < 2 else 0.0, 0)
				_quad(surface, left[j], left[j+1], right[j+1], right[j], outward, enamel)
			hull_points.append_array(left)
			if i == stations.size()-2:
				hull_points.append_array(right)
				for j in range(right.size()-1):
					_quad(surface, right[j], right[j+1], Vector3(0, right[j+1].y, b.x), Vector3(0, right[j].y, b.x), Vector3.BACK, BLUE)
		_quad(surface, _station(a, -1)[6], _station(a, 1)[6], _station(b, 1)[6], _station(b, -1)[6], Vector3.UP, Color("#8f8470"))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.62
	surface.set_material(paint)
	var hull := MeshInstance3D.new()
	hull.name = "PaintedChineHull"
	hull.mesh = surface.commit()
	_ship.add_child(hull)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var contact := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull_points
	contact.shape = shape
	body.add_child(contact)
	_ship.add_child(body)


func _station(station: Vector3, side: float) -> PackedVector3Array:
	var width := side*station.y
	var h := station.z
	return PackedVector3Array([Vector3(width*0.06, -0.59, station.x), Vector3(width*0.65, -0.33, station.x),
		Vector3(width*0.86, 0.026, station.x), Vector3(width*0.88, 0.11, station.x), Vector3(width*0.975, h*0.70, station.x),
		Vector3(width, h-0.05, station.x), Vector3(width*1.012, h, station.x)])


func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tint: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	var vertices := PackedVector3Array([a, c, b, a, d, c])
	if normal.dot(out) < 0:
		normal = -normal
		vertices = PackedVector3Array([a, b, c, a, c, d])
	for point in vertices:
		s.set_normal(normal)
		s.set_color(tint)
		s.add_vertex(point)


func _plank(s: Sculpt, parent: Node3D, a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	var axis := (b-a).normalized()
	var rotation := Quaternion(Vector3.UP, axis)
	s.box(parent, (a+b)*0.5, Vector3(width, a.distance_to(b)+0.014, depth), tint, rotation.get_euler())


func _finish_surfaces() -> void:
	# Map the island's scanned timber directly onto batched local geometry, so the
	# grain on the sled and the salt streaks on the launch travel with the object.
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
	uniform sampler2D abrasion : repeat_enable, filter_linear_mipmap;
	uniform float timber = 0.0;
	varying vec3 pos;
	varying vec3 n;
	void vertex() { pos = VERTEX; n = NORMAL; }
	void fragment() {
		vec3 w = pow(abs(normalize(n)), vec3(5.0));
		w /= max(0.001, w.x + w.y + w.z);
		float fiber = texture(grain, pos.zy * vec2(0.82, 2.8)).r*w.x;
		fiber += texture(grain, pos.zx * vec2(0.82, 2.8)).r*w.y;
		fiber += texture(grain, pos.xy * vec2(0.82, 2.8)).r*w.z;
		float salt = texture(abrasion, pos.xy * vec2(1.7, 0.28) + pos.zy * vec2(0.6, 0.1)).r;
		float pitting = texture(abrasion, pos.zx*8.3 + pos.yy*4.7).r;
		vec3 base = COLOR.rgb;
		float edge = smoothstep(0.62, 0.87, fiber) * (0.20 + 0.80 * timber);
		ALBEDO = base * (0.68 + 0.54*fiber + 0.21*salt);
		ALBEDO = mix(ALBEDO, ALBEDO*0.77 + vec3(0.14, 0.12, 0.085), edge*0.60);
		ALBEDO += 0.047*smoothstep(0.60, 0.84, salt)*(0.4 + 0.6*pitting);
		ROUGHNESS = clamp(0.46 + 0.36*salt + 0.17*timber, 0.36, 0.97);
	}
	"""
	var weathering := ShaderMaterial.new()
	weathering.shader = shader
	weathering.set_shader_parameter("grain", preload("res://assets/textures/timber.jpg"))
	weathering.set_shader_parameter("abrasion", preload("res://assets/textures/masonry.jpg"))
	var wood: ShaderMaterial = weathering.duplicate()
	wood.set_shader_parameter("timber", 1.0)
	get_node("FishersSledge/Mesh").material_override = wood
	get_node("SouthLeadingLight/Mesh").material_override = weathering
	for c in _cases:
		c.get_node("Mesh").material_override = weathering
	_ship.get_node("Mesh").material_override = weathering


func _solid(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
