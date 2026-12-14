extends Node3D
## One world-space target and one prompt. A goal can be walked to, gripped
## or guarded. Only the prop's actual contact point can advance a hold.
const Works := preload("res://world/workshops.gd")
const RANGE := 1.90
signal startled(at: Vector3, radius: float)
var task := ""
var objective := Vector3.ZERO
var instruction := ""
var stage := 0
var work := 0.0
var verb := ""
var gesture := "grip"
var cue: Callable
var world: Node3D
var clock := 0.0
var complete := false
var cargo := Vector3.INF
var cargo_name := ""
var capacity := 100
var strength := 100
var alarm := 0.0
var _chips: CPUParticles3D
var _state
var _stocked := false
var _belt := Vector3.ZERO
var _bundle: Node3D
var _sling_from: Vector3
var _lifted := 0.0
var _offset := 0.0

func start(winter, sound: Callable, spec: Dictionary) -> void:
	task = spec.relief
	cue = sound
	world = winter
	supply(spec)
	build()

func supply(spec: Dictionary) -> void:
	_stocked = bool(spec.get("stores",{}).get("timber",false))
	capacity = 145 if _stocked else 100
	strength = capacity

func build() -> void:
	pass

func defend(spot: Vector3, label: String) -> void:
	if cargo_name != label:
		strength = capacity
		alarm = 0.0
	cargo = spot
	cargo_name = label

func pulse(spot: Vector3, radius: float) -> void:
	cue.call("thud",spot,-4.0,0.81)
	startled.emit(spot,radius)

func strike(damage: int) -> void:
	if not cargo.is_finite() or not _state or _state.phase == "complete": return
	strength = maxi(0,strength-damage)
	alarm = 2.25
	cue.call("gate" if strength else "break",cargo,-5.0)
	if not _chips:
		_chips = CPUParticles3D.new()
		_chips.one_shot = true
		_chips.explosiveness = 0.91
		_chips.amount = 19
		_chips.lifetime = 0.72
		_chips.direction = Vector3.UP
		_chips.spread = 76
		_chips.gravity = Vector3.DOWN*9.8
		_chips.initial_velocity_min = 1.6
		_chips.initial_velocity_max = 4.6
		_chips.angular_velocity_max = 260
		var chip := BoxMesh.new()
		chip.size = Vector3(0.04,0.097,0.035)
		chip.material = world._materials.cut
		_chips.mesh = chip
		add_child(_chips)
	_chips.global_position = cargo+Vector3.UP*0.7
	_chips.restart()
	if strength == 0:
		_state._end(false,"cargo")

func goal(at: Vector3, label: String, action := "", hand := "grip") -> void:
	objective = at
	instruction = label
	verb = action
	gesture = hand

func step(at: Vector3, label: String, action := "", hand := "grip") -> void:
	cue.call("gate",objective+Vector3.UP,-13.0)
	stage += 1
	work = 0.0
	goal(at,label,action,hand)

func earned(state, label: String, timber: int) -> void:
	if complete: return
	complete = true
	stage += 1
	work = 0
	goal(cargo if cargo.is_finite() else objective,label)
	state.objective_done = true
	state.landing_yield += timber
	cue.call("bell",objective+Vector3.UP,-10.0)

func advance(delta: float, state, player, use: bool) -> void:
	_state = state
	clock += delta
	alarm = maxf(0.0,alarm-delta)
	var at: Vector3 = player.global_position
	world.get_node("Snowfall").position = at+Vector3.UP*7.05
	if _bundle:
		# Hang the load at the left hip, independent of vertical aim.
		var right: Vector3 = player.view_camera().global_basis.x
		right = Vector3(right.x,0,right.z).normalized()
		var side := at-right*0.39+Vector3.UP.cross(right)*0.27
		side.y += _offset + 0.022*sin(clock*8.4)
		_belt = _belt.lerp(side,1.0-exp(-delta*13.5)) if _lifted>0 else side
		_lifted = minf(1.0,_lifted+delta*1.65)
		_bundle.global_position = _sling_from.lerp(_belt,smoothstep(0,1,_lifted))+Vector3.UP*sin(PI*_lifted)*0.43
	tick(delta,state,at,use and at.distance_to(objective)<RANGE and not verb.is_empty())

func sling(item: Node3D, height: float) -> void:
	_bundle=item
	_sling_from=item.global_position
	_lifted=0
	_offset=height

func unload(place: Vector3, amount: float, arc: float, loud := true) -> void:
	if not _bundle: return
	var t := smoothstep(0,1,amount)
	_bundle.global_position = _bundle.global_position.lerp(place,t)+Vector3.UP*arc*sin(PI*t)
	if amount>=1.0:
		_bundle=null
		if loud: cue.call("board_step",place,-8.0,0.74)

func tick(_delta: float, _round, _at: Vector3, _using: bool) -> void:
	pass

func progress(delta: float, using: bool, seconds: float, decay := 0.0) -> bool:
	work = clampf(work + (delta/seconds if using else -decay*delta),0.0,1.0)
	return work >= 1

func stance(_at: Vector3) -> Vector3:
	return Vector3.INF

func hand_position(at: Vector3) -> Vector3:
	return rim(objective,at,0.28,0.93)

func rim(point: Vector3, at: Vector3, radius: float, height: float) -> Vector3:
	var side := (at-point)*Vector3(1,0,1)
	return point+side.normalized()*radius+Vector3.UP*height

func draw_status(hud, camera: Camera3D, feet: Vector3) -> void:
	var near := feet.distance_to(objective)<RANGE
	var busy := near and not verb.is_empty()
	var alert := alarm > 0 and not busy and cargo.is_finite()
	var focus := cargo if alert else objective
	if complete and not alert and (not cargo.is_finite() or feet.distance_to(focus)<4.5):
		hud.clear_guide()
	else:
		hud.guide(camera,focus+Vector3.UP*1.63,busy or feet.distance_to(focus)<1.04)
	if busy:
		hud._condition.text = hud.hold_prompt(verb,work)
	else:
		hud.context_action("")
		hud._condition.text = instruction
	if alert or (complete and cargo.is_finite() and strength<capacity):
		hud._condition.text = "Protect the %s  ·  %d%%" % [cargo_name,ceili(strength*100.0/capacity)]

func wheel(at: Vector3, color := "red_boards", reverse := false) -> Node3D:
	var stand: Node3D = world._branch(self,"Handwheel",at)
	if reverse: stand.rotation.y = PI
	world._box(stand,Vector3.UP*0.5,Vector3(0.23,1.05,0.24),"dark")
	world._solid(stand,Vector3.UP*0.49,Vector3(0.25,1.0,0.26))
	var drum: Node3D = world._branch(stand,"Axle",Vector3(0,0.98,0.17))
	world._cylinder(drum,Vector3.ZERO,0.1,0.1,0.28,"iron",12).rotation.x=PI*0.5
	for i in 6:
		var arm := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/6)
		world._beam(drum,Vector3.BACK*0.10,arm*0.285+Vector3.BACK*0.10,0.025,"iron")
	var ring := TorusMesh.new()
	ring.inner_radius=0.255
	ring.outer_radius=0.319
	ring.rings=21
	ring.ring_segments=8
	world._show_mesh(drum,Vector3.BACK*0.10,ring,color).rotation.x=PI*0.5
	world._beam(drum,Vector3(0.285,0,0.1),Vector3(0.285,0,0.33),0.046,"cut")
	return drum

# Approach from either side without walking through the axle support.
func wheel_stance(drum: Node3D, at: Vector3, lane := 0.0) -> Vector3:
	var stand := drum.get_parent_node_3d()
	var pos := stand.to_local(at)
	if pos.z < 0.34:
		var side := signf(pos.x) if lane == 0.0 else lane
		if side == 0.0: side = 1.0
		if pos.x * side < 0.63:
			return stand.to_global(Vector3(side * 0.79, 0, minf(-0.54, pos.z * 0.8)))
		return stand.to_global(Vector3(side * 0.79, 0, 0.62))
	return stand.to_global(Vector3(0,0,0.98))

func grip_key() -> String:
	return "work%d" % stage

func focus() -> Vector3:
	return Vector3.INF

func wheel_center(drum: Node3D) -> Vector3:
	return drum.to_global(Vector3(0,0,0.235))

func wheel_grip(drum: Node3D) -> Vector3:
	return drum.to_global(Vector3(0.285,0,0.235))

func cable(line: MeshInstance3D, start_at: Vector3, end_at: Vector3) -> void:
	var dir := end_at-start_at
	line.position = start_at+dir*0.5
	line.scale.y = maxf(0.001,dir.length())
	line.quaternion = Quaternion(Vector3.UP,dir.normalized())
