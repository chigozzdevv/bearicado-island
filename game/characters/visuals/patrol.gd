extends RefCounted
## The lost scout answers each lit fire, then holds the lamp low for the walk back.
const Duties := preload("res://characters/visuals/duties.gd")
const Watchfire := preload("res://world/scenery/watchfire.gd")
const Batch := preload("res://world/scenery/batch.gd")
var lamp: MeshInstance3D
var _wick: OmniLight3D
var _time := 0.
var _reply := 5.
var _flare := 2.
var _answering := false
var shield := 1.
var _searching := false
var _amplitude := 0.
var _swing := Vector2.ZERO
var _spin := Vector2.ZERO
var _pivot := Vector3.INF
var _speed := Vector3.ZERO
var _guiding := 0.
var _scan := 0.
var _quiet := 0.
var lift := 0.
var turn := 0.
var glance := 0.


func equip(person, palette: Dictionary) -> void:
	lamp = Batch.mount(person._elbows[1],palette,"StormLamp",Watchfire.lantern)
	lamp.position = Duties.PALM
	_wick = OmniLight3D.new()
	_wick.position = Vector3(0.,-.246,0.)
	_wick.omni_range = 2.92
	_wick.light_color = Color("#ffb764")
	_wick.light_energy = .95
	lamp.add_child(_wick)


func answer(last: bool) -> void:
	_searching = last
	_answering = last
	if last: _flare = 0.
	_amplitude = 1. if last else .78
	_reply = 0.


# A single flash at the top of the first real lift. Later waves of the
# lamp help the keeper find her, but the bears have seen it by then.
func flash() -> Vector3:
	if not _answering or lift<.64 or _flare>1.45: return Vector3.INF
	_answering = false
	return _wick.global_position


func found() -> void:
	_searching = false


func advance(person, delta: float, danger: float) -> void:
	_time += delta
	_reply += delta
	_flare = minf(2.,_flare+delta)
	shield = 1.-smoothstep(.0,.42,_flare)*(1.-smoothstep(1.16,1.94,_flare))
	if _searching and _reply>4.66: _reply = 0.
	var up := smoothstep(.16,.88,_reply)*(1.-smoothstep(2.42,3.54,_reply))
	var safe := 1.-clampf(danger,0.,1.)*shield
	_quiet = lerpf(_quiet,safe,1.-exp(-10.*delta))
	_guiding = lerpf(_guiding,float(person._pose=="limp"),1.-exp(-5.*delta))
	lift = lerpf(lift,up*_quiet*_amplitude,1.-exp(-12.*delta))
	_scan = sin(_reply*4.05-1.6)*lift
	var target := 0.
	var near := false
	if is_instance_valid(person._watcher):
		var eye: Vector3 = person.to_local(person._watcher.global_position)
		near = eye.length_squared()<30. and eye.z<.24
		target = clampf(atan2(-eye.x,-eye.z),-1.14,1.14)
	var looking := target if near else -.27+.41*cos(_time*1.72)
	turn = lerpf(turn,looking,1.-exp(-4.2*delta))
	var notice := 1. if near else maxf(lift,.39)
	glance = lerpf(glance,notice*_quiet*(1.-.84*_guiding),1.-exp(-6.*delta))


func torso() -> Vector3:
	return Vector3(.195*lift,turn*glance*.35,-.061*_scan)


func place(person, i: int) -> void:
	var arm: Node3D = person._arms[i]
	var elbow: Node3D = person._elbows[i]
	if i==1:
		var cycle: float = sin(person._cycle*TAU+.71)*_guiding
		var rest := Vector3(.43,.198+.019*sin(_time*3.13),-.364)
		var walk := Vector3(.44,.027-.026*cycle,-.235+.118*cycle)
		var reply := Vector3(.486+.133*_scan,1.085-.051*absf(_scan),-.154)
		var hand: Vector3 = person._body.transform*rest.lerp(walk,_guiding)
		# Brace the lamp during the forward bend, then lower it into the gait.
		var lift_clear := smoothstep(.015,.39,_guiding)*smoothstep(.0,.52,person._kneel)
		hand.y = maxf(.607,lerpf(hand.y,.698,lift_clear))
		var aim: Vector3 = person._body.transform.affine_inverse()*hand
		Duties.reach(arm,elbow,aim.lerp(reply,lift),1.,1.)
	else:
		# Keep the free forearm available when the player helps her stand.
		var brace := Vector3(-.25,.04-.02*sin(_time*3.15),-.422)
		var sling := Vector3(.047,.219+.024*sin(_time*4.05),-.284)
		Duties.reach(arm,elbow,brace.lerp(sling,_guiding),-1.,_quiet)


func hang(person, delta: float) -> void:
	var pivot: Vector3 = person.to_local(lamp.global_position)
	if _pivot.is_finite() and delta>0.:
		var speed := ((pivot-_pivot)/delta).limit_length(2.92)
		var change := (speed-_speed).limit_length(1.2)
		# Let the frame lag the hand's acceleration. Clamp large animation steps.
		_spin += Vector2(change.z,-change.x)*1.12
		var left := minf(delta,.147)
		while left>.00001:
			var dt := minf(.01667,left)
			_spin -= (38.*_swing+5.33*_spin)*dt
			_swing = (_swing+_spin*dt).limit_length(.455)
			left -= dt
		_speed = speed
	_pivot = pivot
	var pulse := smoothstep(.49,.73,_flare)*(1.-smoothstep(.73,1.37,_flare))
	_wick.light_energy = .89+.35*lift+.079*cos(_time*14.27)+1.88*pulse
	_wick.omni_range = 2.92+2.25*pulse
	var base: Basis = person._body.basis * person._arms[1].basis * person._elbows[1].basis
	lamp.basis = base.inverse() * Basis(Vector3.RIGHT,_swing.x) * Basis(Vector3.BACK,_swing.y) * Basis(Vector3.UP,.587)
