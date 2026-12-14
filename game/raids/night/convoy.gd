extends Node3D
## The runner pulls independently. The timber moves only when the lines take up slack.
const Hauler := preload("res://characters/visuals/hauler.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Landing := preload("res://raids/night/landing.gd")
const Scenery := preload("res://outpost/mobile_scenery.gd")
const Fittings := preload("res://characters/visuals/mesh.gd")
const Prints := preload("res://outpost/bootprints.gd")
const DEPARTURE := Vector3(17.25, 0.14, -4.12)
const START := Vector3(27.85, 0.04, -6.2)
const HAVEN := Rescue.SHELTER+Vector3.RIGHT*1.04
const BANK := Vector3(14.61, 0.04, -6.2)
const RAMP_STOP := 19.12
const ESCORT_RANGE := 5.25
const RELEASE_SECONDS := 1.1
const SPEED := 0.36
const HITCH_DISTANCE := 2.22
const LINE_SECTIONS := 6
const PULL_SPRING := 20.0
const DAMPING := 4.4

const LATCH := Vector3(15.3, 0.135, -3.13)
var _tracks := Prints.new()
var _landing := Landing.new()
var story := false
var lowered := false
var endangered := false
var ramp: Node3D
var control: Node3D
var _lever: Node3D
var _lower := 0.0
var _turn := 0.0
var _rigging: Array[MeshInstance3D] = []
var _handles: Array[Node3D] = []
var _drops: Array[Transform3D] = []
var _released := 0.0
var threat := Vector3.INF
var _escape := 0
var _lines: MultiMesh
var _runner_speed := 0.0
var _effort := 0.0
var _tension := 0.0

func needs_ramp() -> bool:
	return story and not lowered and sled.position.x <= RAMP_STOP


func on_approach() -> bool:
	return lowered and sled.position.x <= RAMP_STOP


func beside(at: Vector3) -> bool:
	return minf(at.distance_squared_to(runner.position),at.distance_squared_to(sled.position)) <= ESCORT_RANGE*ESCORT_RANGE


func can_lower(at: Vector3) -> bool:
	return story and not lowered and near_latch(at) and _hold >= RELEASE_SECONDS


func escort_point(at: Vector3) -> Vector3:
	var side := -1.0 if at.z < sled.position.z else 1.0
	return sled.position + Vector3(-1.0,0,side*1.52)


func near_latch(at: Vector3) -> bool:
	return at.distance_to(LATCH) < 2.05


func _ramp() -> void:
	ramp = Node3D.new()
	control = Node3D.new()
	add_child(ramp)
	ramp.position = Vector3(14.30,0.06,START.z)
	ramp.rotation.z = 1.32
	for i in 7:
		_winter._box(ramp,Vector3(0.105+i*0.22,0.01,0),Vector3(0.215,0.062,1.74),"wood" if i%2 else "pale")
	for side: float in [-1.0,1.0]:
		_winter._box(ramp,Vector3(0.76,0.01,0.84*side),Vector3(1.58,0.12,0.06),"iron")
		_winter._box(ramp,Vector3(1.4,0.06,0.75*side),Vector3(0.18,0.06,0.16),"cloth")
	add_child(control)
	control.position = LATCH
	_winter._box(control,Vector3.UP*0.4,Vector3(0.39,0.8,0.22),"log")
	_winter._cylinder(control,Vector3.UP*0.88,0.13,0.11,0.23,"core",14)
	_lever = _winter._branch(control, "Lever", Vector3(0,0.55,0.12))
	_winter._beam(_lever, Vector3.ZERO, Vector3(0.41,0.48,0), 0.05, "iron")
	_winter._sphere(_lever, Vector3(0.41,0.48,0), Vector3(0.19,0.19,0.19), "cloth")
	_winter._solid(control,Vector3.UP*0.45, Vector3(0.4,0.9,0.22))
	_winter._solid(ramp,Vector3(0.77,0,0),Vector3(1.52,0.05,1.68)).set_meta("footing","boards")
	_landing.rig(_winter, ramp, control)
	if _winter._mobile:
		if _winter._mode == 0:
			_join_fittings([ramp, _lever, _landing._wheel, _landing])
			Scenery.rigid(_landing)
		else:
			Scenery.rigid(_landing._wheel)
		Scenery.rigid(ramp)


var sled := Node3D.new()
var runner := Hauler.new()
var cargo := Node3D.new()
var _jam := Node3D.new()
var _loops: Array[Node3D] = []
var _pulling := -1
var _tow := Node3D.new()
var _cargo_body: StaticBody3D
var _winter
var _thaw := ShaderMaterial.new()
var _lumber := {}
var _speed := 0.0
var _hold := 0.0
var _jolt := 0.0
var _broken := false
var blocked := false
var _old_mask := 0

func _log(parent: Node3D, start: Vector3, end: Vector3, radius: float) -> void:
	var variation := 0 if _winter._mobile else posmod(roundi(start.y * 13.0 + start.z * 9.0), 7)
	var key := Vector2(radius, variation)
	if not _lumber.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/materials/mobile_log.gdshader") if _winter._mobile else preload("res://raids/night/timber.gdshader")
		material.set_shader_parameter("grain", _winter.TIMBER_SCAN)
		material.set_shader_parameter("radius", radius)
		if not _winter._mobile:
			material.set_shader_parameter("bumps", load(_winter.TIMBER_NORMAL))
			material.set_shader_parameter("seed", variation / 7.0)
		_lumber[key] = material
	var trunk: MeshInstance3D = _winter._cylinder(parent, (start + end) / 2.0, radius, radius, start.distance_to(end), "log", 12 if _winter._mobile else 26)
	trunk.quaternion = Quaternion(Vector3.UP, start.direction_to(end))
	trunk.material_override = _lumber[key]
	trunk.set_meta("bark",true)


func build(winter: Node3D) -> void:
	_winter = winter
	sled.name = "TimberSled"
	add_child(sled)
	sled.position = START
	sled.position.y = _surface(START.x) - 0.024
	sled.add_child(cargo)
	sled.add_child(_tow)
	add_child(_jam)
	add_child(_tracks)
	add_child(_landing)
	_landing.build(_winter, START, BANK)
	_jam.position = START
	runner.role = "runner"
	runner.identity = "Mara"
	add_child(runner)
	runner.hitch(START - Vector3.RIGHT * (HITCH_DISTANCE - 0.095), _surface)
	var runner_body: AnimatableBody3D = runner.get_node("VillagerBody")
	runner_body.collision_layer = 16
	runner_body.collision_mask = 0
	_thaw.shader = preload("res://assets/materials/mobile_river.gdshader") if winter._mobile else preload("res://raids/night/thaw.gdshader")
	_thaw.set_shader_parameter("snow", preload("res://assets/textures/snow.jpg"))
	_thaw.set_shader_parameter("rime", winter.RIME)
	_thaw.set_shader_parameter("wind_map", winter.CHOP)
	var lamp := OmniLight3D.new()
	cargo.add_child(lamp)
	lamp.position = Vector3(0.96, 1.63, 0.82)
	lamp.light_color = Color("#ffb161")
	lamp.light_energy = 1.55
	lamp.omni_range = 4.0
	winter._cylinder(cargo, lamp.position, 0.065, 0.075, 0.21, "core")
	for height: float in [-0.12, 0.12]:
		winter._cylinder(cargo, lamp.position + Vector3.UP * height, 0.09, 0.106, 0.04, "iron")
	winter._beam(cargo, Vector3(1.05, 1.86, 0.52), lamp.position + Vector3.UP * 0.15, 0.02, "iron")
	for side: float in [-1, 1]:
		var z := side * 0.45
		winter._box(sled, Vector3(0, 0.085, z), Vector3(2.62, 0.12, 0.11), "dark")
		winter._beam(sled, Vector3(-1.29, 0.08, z), Vector3(-1.58, 0.34, z), 0.068, "pale")
		var hand: Node3D = runner._elbows[0 if side<0 else 1]
		var handle: Node3D = winter._branch(hand,"TowHandle",Hauler.Duties.PALM)
		_handles.append(handle)
		winter._beam(handle,Vector3.LEFT*0.072,Vector3.RIGHT*0.072,0.018,"pale")
		for edge: float in [-1,1]:
			var end := Vector3.RIGHT*0.061*edge
			winter._beam(handle,end-Vector3.RIGHT*0.009,end+Vector3.RIGHT*0.009,0.022,"iron")
		if not winter._mobile:
			for segment in LINE_SECTIONS:
				_rigging.append(winter._cylinder(_tow, Vector3.ZERO, 0.016, 0.016, 1.0, "cut", 8))
		for x: float in [-0.88, 0.88]:
			winter._box(sled, Vector3(x, 0.28, z), Vector3(0.12, 0.36, 0.12), "wood")
			winter._box(cargo, Vector3(x, 0.68, side * 0.56), Vector3(0.08, 0.61, 0.092), "iron")
		winter._beam(_jam, Vector3(-1.22, -0.1, z), Vector3(-1.43, 0.32, z), 0.13, "ice")
	for index in 7:
		winter._box(sled, Vector3((index - 3) * 0.37, 0.4, 0), Vector3(0.349, 0.11, 1.19), "pale")
	for row in 3:
		for index in 4 - row:
			var z := (index - (3 - row) * 0.5) * 0.275
			var y := 0.59 + row * 0.238
			var end := 1.38 + 0.09 * sin(index * 2.3 + row)
			_log(cargo, Vector3(-1.32, y, z), Vector3(end, y, z), 0.137)
		winter._beam(cargo, Vector3(-1.29, 1.15, 0.09 * row - 0.09), Vector3(1.28, 1.15, 0.09 * row - 0.09), 0.055, "snow")
	for x: float in [-0.85, 0.85]:
		for side: float in [-1, 1]:
			winter._beam(cargo, Vector3(x, 0.44, side * 0.58), Vector3(x, 1.25, 0), 0.038, "cloth")
			var loop: Node3D = winter._branch(cargo,"ReleaseLoop",Vector3(x,0.83,side*0.31))
			loop.rotation.y = 0 if side>0 else PI
			for edge: float in [-1,1]:
				winter._beam(loop,Vector3.ZERO,Vector3(0.115*edge,0.12,0.27),0.018,"cloth")
			winter._beam(loop,Vector3(-0.12,0.12,0.27),Vector3(0.12,0.12,0.27),0.022,"cut")
			_loops.append(loop)
	winter._beam(cargo, Vector3(1.05, 0.35, 0.52), Vector3(1.05, 2.13, 0.52), 0.036, "wood")
	winter._pennant(cargo, Vector3(1.05, 2.13, 0.52), 0.8)
	_cargo_body = winter._solid(sled, Vector3(0, 0.61, 0), Vector3(2.75, 1.19, 1.14))
	_cargo_body.set_meta("night_post", "sled")
	# Orient the rack behind the towpath, clear of the walk out to Mara.
	var rack: Node3D = winter._branch(self, "TimberRack", Vector3(29.63, 0, -8.64))
	for i in 6:
		for z: float in [-0.33, 0.0, 0.33]:
			var h := 0.17 + i * 0.32
			var uneven := 0.052 * cos(i * 2.83 - z * 7.0)
			_log(rack, Vector3(-1.68 + uneven, h, z), Vector3(1.58 + 0.14 * sin(i * 3.6 + z), h, z), 0.165)
	for x: float in [-1.19, 1.23]:
		for z: float in [-0.55, 0.55]:
			winter._box(rack, Vector3(x, 1.02, z), Vector3(0.14, 2.06, 0.13), "dark")
			winter._box(rack, Vector3(x, 1.68, z), Vector3(0.16, 0.18, 0.16), "iron")
	winter._sphere(rack, Vector3(0, 1.91, 0), Vector3(3.82, 0.3, 1.37), "snow")
	winter._solid(rack, Vector3(0, 0.99, 0), Vector3(3.35, 1.98, 1.12))
	# A snow-covered pile shields the sawmill approach on its south flank.
	# Keep a walkable gap between this stack and the timber hoist.
	var logs: Node3D = winter._branch(self, "SouthStack", Vector3(23.28,0,-2.62))
	for i in 6:
		var h := 0.17+i*0.32
		var overhang := sin(1.89*i)*0.095
		_log(logs,Vector3(-2.29+overhang,h,0),Vector3(2.27+overhang,h,0),0.165)
	for sign_side: float in [-1,1]:
		winter._box(logs,Vector3(sign_side*1.77,0.86,0.22),Vector3(0.12,1.85,0.094),"log")
	winter._sphere(logs,Vector3(0,1.93,0),Vector3(4.75,0.18,0.51),"snow")
	winter._solid(logs,Vector3(0,0.95,0),Vector3(4.57,1.9,0.32))
	_mark_channel()
	if winter._mobile:
		_lines = MultiMesh.new()
		_lines.transform_format = MultiMesh.TRANSFORM_3D
		_lines.mesh = winter._unit_cone(0.016,0.016,8)
		_lines.instance_count = LINE_SECTIONS * 2
		var ropes := MultiMeshInstance3D.new()
		ropes.multimesh = _lines
		ropes.material_override = winter._materials.cut
		_tow.add_child(ropes)
		if winter._mode == 0:
			_join_fittings([cargo, _landing, _landing.get_node("Hoist"), _landing.get_node("ReceivingBay")] + _loops + _handles)
			Scenery.rigid(_jam)
			# The ice ridges straddle four scenery cells but form one short strip.
			var ridges: Node3D = winter._branch(_landing,"Ridges",Vector3(20,0,START.z))
			for piece in _landing.get_children():
				if piece is MeshInstance3D and piece.material_override == winter._materials.ice:
					piece.reparent(ridges)
			Scenery.rigid(ridges)
		Scenery.rigid(_landing,true)
		for part: Node3D in [self,sled,cargo,rack,logs]: Scenery.rigid(part)
	_draw_ropes()

func _join_fittings(pivots: Array) -> void:
	# Keep one surface per moving part. Handles can still glow, turn and
	# disappear independently. The lift cable changes length as the ramp falls.
	var fittings := Fittings.new()
	var palette: Dictionary = _winter._materials
	for pivot: Node3D in pivots:
		for piece in pivot.get_children():
			if not piece is MeshInstance3D or not piece.visible or piece == _landing._lift: continue
			var material: Material = piece.material_override
			var tint: Color
			if material in [palette.iron, palette.cut, palette.cloth]:
				tint = material.albedo_color
			elif material == palette.pale and pivot in _handles:
				tint = material.get_meta("stain")
			else:
				continue
			fittings._emit(pivot, piece.mesh, piece.transform, tint)
			piece.free()
	fittings.bake()

func _mark_channel() -> void:
	# Leave the gate end open for the turn from both banks. The player
	# needs a full stride of clearance on the approach to the boards.
	const SPAN := 2.10
	for index in 4:
		var x:=15.46+index*SPAN
		for z: float in [0.88, 3.18]:
			var foot := Vector3(x, -0.15, z)
			_winter._beam(self, foot, foot + Vector3.UP * 1.12, 0.088, "log")
			_winter._cylinder(self, foot + Vector3.UP * 1.12, 0.103, 0.11, 0.07, "snow")
			_winter._solid(self, foot + Vector3.UP * 0.6, Vector3(0.16, 1.12, 0.16))
			if index<3:
				var middle := foot + Vector3(SPAN*0.5,0.78,0)
				for end:float in [0.0,SPAN]:
					var tip:=foot+Vector3(end,1,0)
					_winter._beam(self,tip,middle,0.027,"cut")
					var line: StaticBody3D = _winter._solid(self,(tip+middle)*0.5,Vector3(tip.distance_to(middle),0.054,0.054))
					line.rotation.z=atan2(tip.y-middle.y,tip.x-middle.x)
	for n in 27:
		var at := Vector3(17.5 + 2.85 * sin(n * 8.37), 0.008, -3.55 - cos(n * 4.09) * 1.36)
		var floe: MeshInstance3D = _winter._cylinder(self, at, 0.34, 0.36, 0.17, "ice", 6)
		floe.scale = Vector3(0.53 + 0.41 * cos(n), 1, 0.7 + 0.46 * sin(n * 3.6))
		floe.rotation.y = n * 1.67

func launch(player: CharacterBody3D, face_sled := true) -> void:
	if story:
		_ramp()
		if face_sled and player.has_method("set_view"):
			var focus := sled.global_position - player.global_position
			player.set_view(atan2(-focus.x,-focus.z), -0.064, true)
	_thaw.set_shader_parameter("tow_path", true)
	_old_mask = player.collision_mask
	player.collision_mask |= 16
	_winter.get_node("FrozenRiver/Channel").material_override = _thaw


func retire(player: CharacterBody3D) -> void:
	if _old_mask != 0:
		player.collision_mask = _old_mask


func _surface(x: float) -> float:
	# Mean ice height after the channel shader displacement. Ease the heel
	# over the planks at the landing and down onto the snowy bank.
	var y := 0.066 * smoothstep(13.69, 13.96, x) * (1.0 - smoothstep(25.31, 25.75, x))
	if lowered:
		var plank := smoothstep(14.19, 14.36, x) * (1.0 - smoothstep(15.74, 15.94, x))
		y = lerpf(y, 0.103, plank)
	var dock := 1.0 - smoothstep(14.22,14.40,x)
	return lerpf(y, 0.104, dock)

func _draw_ropes() -> void:
	# The eyes stay tied to their own mitten even when the runner shifts weight.
	for i in 2:
		var palm := sled.to_local(_handles[i].global_position)
		var eye := Vector3(-1.46, 0.246, 0.45 if i == 0 else -0.45)
		var fall := lerpf(0.23, 0.008, _tension)
		var lag := (1.0-_tension)*sin(runner._clock*2.42+i)*0.026
		var previous := eye
		for part in LINE_SECTIONS:
			var u := float(part + 1) / LINE_SECTIONS
			var pt := eye.lerp(palm, u) - Vector3.UP * (4.0 * fall * u * (1.0 - u))
			if _released > 0.0: pt.y = maxf(pt.y,0.04)
			pt.z += lag * sin(PI*u)
			var index := i * LINE_SECTIONS + part
			var axis := Basis(Quaternion(Vector3.UP, previous.direction_to(pt)))
			axis.y *= previous.distance_to(pt) + 0.002
			var pose := Transform3D(axis, (previous + pt) * 0.5)
			if _lines: _lines.set_instance_transform(index, pose)
			else: _rigging[index].transform = pose
			previous = pt

func _unhitch(delta: float, player: Vector3) -> void:
	if _drops.is_empty():
		for handle in _handles:
			handle.reparent(_tow)
			_drops.append(handle.transform)
		runner.recovery = Hauler.Recovery.new(false)
		runner.set_pose("idle")
		runner.set_process(true)
	runner.recovery.notice(runner,player)
	if _released < 1.0:
		_released = minf(1.0, _released + delta/0.43)
		for i in 2:
			var rest := Transform3D(Basis(Vector3.UP,PI/2),Vector3(-2.01,0.048,0.43 if i==0 else -0.43))
			_handles[i].transform = _drops[i].interpolate_with(rest,_released*_released)
		_draw_ropes()
		return
	_escape = Rescue.retreat(runner, threat, _escape, delta, player, HAVEN)
	if runner.position.z>-8.58:
		runner.position.y = lerpf(.012,.104,smoothstep(-7.87,-7.54,runner.position.z))
	runner.follow_ground(runner.position.z>-8.58)

func ashore(delta: float, player: Vector3) -> bool:
	_effort = move_toward(_effort,0.,delta*2.)
	if _effort > 0. or runner.swing != -1:
		runner.advance_pull(delta,0.,_effort,0.)
	else:
		_unhitch(delta,player)
	return _escape >= Rescue.RETREAT.size()


func _pull(delta: float, moving: bool, damaged: bool) -> void:
	# The snow at both landings yields under the runners. The middle
	# section glides and requires less of a push between footfalls.
	var channel := smoothstep(16.1,17.4,sled.position.x) * (1.0 - smoothstep(24.4,25.72,sled.position.x))
	var pace := SPEED * lerpf(0.80,1.08,channel)
	if damaged:
		pace *= 0.91
	pace *= lerpf(0.28, 1.0, smoothstep(0.0, 0.32, sled.position.x - BANK.x))
	_effort = move_toward(_effort, 1.0 if moving else 0.0, delta * 3.5)
	# Brace first, then drive from the planted foot. The sled has enough
	# inertia to continue between the runner's alternating pushes.
	var drive := pace * (0.91 + 0.24 * runner.push) * smoothstep(0.30, 1.0, _effort)
	var stretch := sled.position.x - runner.position.x - HITCH_DISTANCE
	if stretch > 0.115:
		drive *= 1.0 - smoothstep(0.115, 0.19, stretch)
	_runner_speed = move_toward(_runner_speed, drive if moving else 0.0, delta * (0.76 if moving else 1.65))
	runner.position.x -= _runner_speed * delta
	stretch = sled.position.x - runner.position.x - HITCH_DISTANCE
	# A slack trace cannot push the load. When the slack returns, friction
	# takes the sled the last few centimetres to rest without reversing it.
	var pull := maxf(0.0, PULL_SPRING * stretch + DAMPING * (_runner_speed - _speed)) if stretch > 0.0 else 0.0
	var drag := lerpf(0.49,0.33,channel) + 0.43 * _speed
	if lowered and sled.position.x < 16.0:
		drag += 0.17
	_tension = lerpf(_tension, smoothstep(0.0, 0.48, pull), 1.0 - exp(-delta * 13.0))
	_speed = maxf(0.0, _speed + delta * (pull - drag))
	sled.position.x = maxf(BANK.x, sled.position.x - _speed * delta)
	# Both ends of each skid ride up onto the wooden ramp independently.
	var nose := _surface(sled.position.x - 1.24)
	var tail := _surface(sled.position.x + 1.24)
	sled.position.y = (nose + tail) * 0.5 - 0.024
	sled.rotation.z = atan2(tail - nose, 2.48)


func release_stance(at: Vector3, grip: Vector3) -> Vector3:
	# Step around the end of the load before reaching across the runner.
	var offset := at - sled.position
	var side := signf(grip.z - sled.position.z)
	var spot := Vector3(grip.x,sled.position.y,sled.position.z + side*1.27)
	if absf(offset.x) > 1.36 and absf(offset.z) < 1.0:
		spot.x = sled.position.x + signf(offset.x)*1.78
	return spot


func hand_position(at: Vector3, freed: bool) -> Vector3:
	if needs_ramp() or can_lower(at): return _lever.to_global(Vector3(0.41,0.48,0))
	if freed: return Vector3.INF
	var grip := Vector3(0,0.12,0.27)
	var side := at.z - sled.position.z
	var changed_sides := _pulling >= 0 and absf(side) > .65 and side * (_loops[_pulling].global_position.z - sled.position.z) < 0.
	if _hold == 0 or _pulling < 0 or changed_sides:
		_pulling = 0
		for i in _loops.size():
			if at.distance_squared_to(_loops[i].to_global(grip)) < at.distance_squared_to(_loops[_pulling].to_global(grip)):
				_pulling = i
	return _loops[_pulling].to_global(grip)

func near_sled(at: Vector3) -> bool:
	return at.distance_to(sled.position) < 2.55

func progress() -> float:
	return _lower / 1.25 if _hold >= RELEASE_SECONDS else _hold / RELEASE_SECONDS

func advance(delta: float, state, player: Node3D, holding: bool) -> void:
	var at := player.global_position
	_thaw.set_shader_parameter("sled", Vector2(sled.position.x, sled.position.z))
	if not _winter._mobile:
		_thaw.set_shader_parameter("boots", Vector2(at.x, at.z))
		_thaw.set_shader_parameter("tow_speed", _speed / SPEED)
		_thaw.set_shader_parameter("stride", clampf(player.velocity.length() / 4.0, 0, 1))
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - delta)
		cargo.rotation.z = sin(_jolt * 34.0) * _jolt * 0.27
	if _broken:
		return
	if not state.sled_freed:
		# A bear forces you to let go, but ice already chipped away stays broken.
		if holding and near_sled(at): _hold = minf(RELEASE_SECONDS, _hold + delta)
		for i in _loops.size():
			var lift := smoothstep(0.0,RELEASE_SECONDS,_hold) if i==_pulling else 0.0
			_loops[i].rotation.x = -0.74*lift
		if _hold >= RELEASE_SECONDS:
			state.sled_freed = true
			_jam.hide()
			for loop in _loops: loop.hide()
	elif not state.delivered:
		# Include the runner and her stopping distance in the blocked lane.
		var offset := at - sled.position
		blocked = offset.x < 0.0 and absf(offset.z) < 0.81 and at.x > runner.position.x - 0.82
		if can_lower(at) and holding:
			_lower = minf(1.25, _lower + delta)
			_lever.rotation.z = lerpf(0.0, 1.46, smoothstep(0.0, 1.25, _lower))
			if _lower >= 1.25:
				lowered = true
		if lowered and _turn < 1.0:
			_turn = minf(1.0, _turn + delta * 1.25)
			ramp.rotation.z = 1.32 * (1.0 - smoothstep(0.0, 1.0, _turn))
			_landing.lower(_turn)
		# Once the ramp is down, the keeper can cover the bank while
		# Mara finishes the approach. A close bear still makes her stop.
		var ready := sled.position.x > RAMP_STOP or not story or _turn >= 1.0
		var guarded := beside(at) or on_approach() or (lowered and near_latch(at))
		var moving := ready and guarded and not blocked and not endangered
		_pull(delta, moving, state.sled_health < 50)
		if sled.position.x <= BANK.x:
			state.delivered = true
			_speed = 0.0
			_runner_speed = 0.0
	else:
		_effort = move_toward(_effort, 0.0, delta * 2.0)
		_tension = move_toward(_tension, 0.0, delta * 2.0)
	if story and state.sled_freed:
		var stage := 1
		if state.delivered: stage = 4
		elif on_approach(): stage = 3
		elif sled.position.x <= (START.x + RAMP_STOP) * 0.5: stage = 2
		state.work_changed(stage, state.delivered)
	if state.delivered and _effort <= 0.0 and runner.swing == -1:
		_unhitch(delta, at)
		return
	var foot := runner.swing
	runner.advance_pull(delta, _runner_speed, _effort, _tension)
	if foot >= 0 and runner.swing == -1:
		_tracks.plant(runner,foot)
	_draw_ropes()

func hit(hp: int) -> void:
	_jolt = 0.33
	runner.jolt()
	if hp > 0 or _broken:
		return
	_broken = true
	_speed = 0.0
	_runner_speed = 0.0
	_tow.hide()
	for handle in _handles: handle.hide()
	runner.set_pose("brace")
	runner.set_motion(0.0)
	runner.set_process(true)
	_cargo_body.collision_layer = 0
	cargo.hide()
	for i in 7:
		var log_piece := RigidBody3D.new()
		add_child(log_piece)
		log_piece.position = sled.position + Vector3(0, 0.6 + 0.28 * (i / 3), (i % 3 - 1) * 0.3)
		log_piece.collision_mask = 1
		log_piece.collision_layer = 0
		var shape := CollisionShape3D.new()
		var bounds := CylinderShape3D.new()
		bounds.radius = 0.13
		bounds.height = 2.6
		shape.shape = bounds
		shape.rotation.z = PI / 2
		log_piece.add_child(shape)
		_log(log_piece, Vector3.LEFT * 1.3, Vector3.RIGHT * 1.3, 0.13)
		log_piece.linear_velocity = Vector3(sin(i), 0.7 + i * 0.16, cos(i * 2.4) * 2.3)
		log_piece.angular_velocity = Vector3(2.4, sin(i * 6.7), 0.1)
