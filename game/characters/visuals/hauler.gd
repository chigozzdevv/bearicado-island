extends "res://characters/visuals/crew.gd"
## Hauling across the river runs on the same physics ticks as the tow load.
## Roots face -X. Each boot keeps its own position on the crossing until lifted.

const TOE := 0.202
const HEEL := 0.096
var _duration := 0.52
var _ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _soles: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _ground: Array[float] = [0.0,0.0]
var planted: Array[float] = []
var swing := -1
var _next := 0
var _time := 0.0
var _settling := false
var _start := 0.0
var _land := 0.0
var _weight_side := 0.0
var push := 0.0
var _floor: Callable
var _stumble := 0.0
var _spray: CPUParticles3D
var _shoulder := 0.0
var _glance := 0.0
var _check_side := 1.0
var _waiting := 0.0

func _ready() -> void:
	super._ready()
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.one_shot = true
	_spray.explosiveness = 0.96
	_spray.amount = 10
	_spray.lifetime = 0.23
	_spray.local_coords = false
	_spray.direction = Vector3(0, 0.9, -0.3)
	_spray.spread = 58.0
	_spray.gravity = Vector3(0, -9.8, 0)
	_spray.initial_velocity_min = 0.4
	_spray.initial_velocity_max = 1.2
	_spray.scale_amount_min = 0.25
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.011, 0.021, 0.012)
	var frost := StandardMaterial3D.new()
	frost.albedo_color = Color("#b9d6e4")
	fleck.material = frost
	_spray.mesh = fleck
	add_child(_spray)

func hitch(origin: Vector3, surface: Callable) -> void:
	_floor = surface
	position = origin
	rotation.y = PI * 0.5
	planted.assign([position.x + 0.107, position.x - 0.093])
	set_pose("haul")
	advance_pull(0.0, 0.0, 0.0, 0.0)

func grip(side: int) -> Vector3:
	return _elbows[side].to_global(Duties.PALM)

func jolt() -> void:
	_stumble = 1.0

func _step(delta: float) -> void:
	# The grounded foot passes behind the hips before the heel peels up.
	# Let each step cover the distance pulled at this speed, including on
	# approach to the ramp where the load is slowing down.
	if swing == -1:
		var trailing := planted[_next] - position.x
		# After an interruption both feet can be close together. Push
		# off before the support foot also passes behind the pelvis.
		var lead := position.x - planted[1-_next]
		var step := _speed > 0.035 and (trailing >= 0.117 + 0.064*_pace or lead < 0.048*_pace)
		# A stop halfway through a pull can leave the rear foot stretched
		# behind the body. Bring it under the hip without pulling the sled.
		_settling = _speed < 0.012 and (trailing > 0.193 or trailing < -0.054)
		if step or _settling:
			swing = _next
			_time = 0.0
			_start = planted[swing]
			_duration = 0.34 if _settling else lerpf(0.58, 0.52, smoothstep(0.12,0.42,_speed))
			_land = position.x + 0.064 if _settling else position.x - (0.108 + 0.052*_pace + _duration*_speed)
	if swing >= 0:
		_time = minf(1.0, _time + delta/_duration)
		# On a sudden stop, set down within reach. Once the toe clears
		# the ice, the boot passes the support leg, then lands heel first.
		if not _settling and _time < 0.78:
			var arrival := position.x - _duration*(1.0-_time)*_speed
			_land = clampf(_land, arrival-0.185, arrival-0.102-0.040*_pace)
		planted[swing] = lerpf(_start,_land,smoothstep(0.125,0.875,_time))
		if _time >= 1.0:
			if _spray and _floor.call(_land) < 0.09:
				_spray.global_position = _boots[swing].global_position + Vector3(-0.10, -0.026, 0.0)
				_spray.restart()
			_next = int(planted[1] > planted[0])
			swing = -1
	var stance := 1.0 if _next == 0 else -1.0
	if swing >= 0:
		stance *= 1.0 - 2.0*smoothstep(0.76,1.0,_time)
	_weight_side = lerpf(_weight_side,stance*_pace,1.0-exp(-delta*10.0))
	push = _motion.haul(_time if swing >= 0 and not _settling else 0.0)

func _ankle(i: int, base: float) -> void:
	var side := -1.0 if i==0 else 1.0
	var roll := 0.0
	var lift := 0.0
	if swing == i:
		var toe := smoothstep(0.0,0.19,_time)*(1.0-smoothstep(0.22,0.58,_time))
		var heel := smoothstep(0.48,0.76,_time)*(1.0-smoothstep(0.80,1.0,_time))
		roll = (-0.155*toe + 0.103*heel) * (0.38 + 0.62*_pace)
		lift = (0.022+0.017*_pace)*smoothstep(0.08,0.48,_time)*(1.0-smoothstep(0.48,0.92,_time))
	# Local -Z is world -X on the towpath. Sample the two ends of the
	# boot independently so the sole follows the planks on an incline.
	var toe_y:float = _floor.call(planted[i]-TOE)
	var heel_y:float = _floor.call(planted[i]+HEEL)
	var center_y:float = _floor.call(planted[i])
	var slope := asin(clampf((toe_y-heel_y)/(TOE+HEEL),-0.46,0.46))
	var tilt := slope+roll
	var foot_y := maxf(center_y,maxf(toe_y-TOE*sin(tilt),heel_y+HEEL*sin(tilt)))
	var pivot := -TOE if roll<0.0 else HEEL
	var pivot_z := pivot*(1.0-cos(roll)) + SOLE_HEIGHT*sin(roll)
	_ankles[i] = Vector3(side*0.104,foot_y-base+SOLE_HEIGHT*cos(tilt)+lift,planted[i]-position.x+pivot_z)
	_soles[i] = Basis(Vector3.UP,-side*0.064)*Basis(Vector3.RIGHT,tilt)
	_ground[i] = _floor.call(planted[i]-0.049)-base

func _fit_pelvis(base: float, sway: float) -> float:
	# Carry the pelvis over the supporting leg. Reserve a small bend for
	# the knee even if one boot is on the ramp and the other is on ice.
	var hip := 0.886 - 0.012*_load + _motion.transfer.y
	hip -= alarm.bend*0.058 + _stumble*0.026
	for i in 2:
		_ankle(i,base)
		var side := -1.0 if i==0 else 1.0
		_legs[i].position = Vector3(0.099*side+sway,0.0,0.0)
	var twist := 0.045*clampf(_ankles[1].z-_ankles[0].z,-0.26,0.26)
	for i in 2:
		_legs[i].position.z = -0.012*_load + (twist if i==1 else -twist)
		var d := _ankles[i]-_legs[i].position
		var reach := THIGH+SHIN-0.006
		var limit := _ankles[i].y + sqrt(maxf(0.0, reach*reach-d.x*d.x-d.z*d.z))
		# Ease into the reach limit so a lifting heel cannot snap the knee.
		var margin := maxf(0.0, 0.009 - absf(limit-hip))
		hip = minf(hip, limit) - margin*margin / 0.036
	return hip

func _plant(i: int, hip: float) -> void:
	_legs[i].position.y = hip
	var offset := _ankles[i]-_legs[i].position
	var down := Vector2(offset.x,offset.y).length()
	var angles := Stride.joint_angles(-offset.z,down,THIGH,SHIN)
	_legs[i].basis = Basis(Vector3.BACK,atan2(offset.x,-offset.y))*Basis(Vector3.RIGHT,angles.x)
	_knees[i].rotation.x = angles.y
	_boots[i].basis = (_legs[i].basis*_knees[i].basis).inverse()*_soles[i]
	_fit_trousers(i)
	_update_boot_contact(i,_ground[i])

func advance_pull(delta: float, speed: float, effort: float, tension: float) -> void:
	_clock += delta
	alarm.step(self,delta)
	_speed = speed
	_pace = lerpf(_pace, smoothstep(0.01, 0.26, speed), 1.0 - exp(-delta * 10.0))
	_load = lerpf(_load, effort * 0.55 + tension * 0.45, 1.0 - exp(-delta * 6.0))
	_stumble *= exp(-delta * 5.5)
	_step(delta)
	_update_breath(delta)
	var floor_y: float = _floor.call(position.x)
	position.y = floor_y
	_waiting = _waiting + delta if speed < 0.025 else 0.0
	# Check the actual escort over the nearer shoulder. Keep that shoulder
	# when the keeper crosses right behind the load instead of snapping round.
	if not is_instance_valid(_watcher):
		_watcher = get_tree().get_first_node_in_group("island_defenders") as Node3D
	var look_back := 0.0
	if _watcher and alarm.focus < .99:
		var escort := to_local(_watcher.global_position)
		if absf(escort.x) > .42: _check_side = -signf(escort.x)
		var beside := smoothstep(-1.3, .06, escort.z)
		var check := smoothstep(.64,.99,sin(_clock*1.27))*(1.0-push*.56)*_pace
		var waiting := smoothstep(.25,.91,_waiting)*(.89+.08*sin(_clock*1.7))
		look_back = _check_side * beside * maxf(check*.79,waiting)*(1.0-alarm.focus)
	_glance = lerpf(_glance,look_back,1.0-exp(-delta*5.8))
	_shoulder = lerpf(_shoulder,_weight_side,1.0-exp(-delta*7.1))
	var sway := _weight_side * (0.028 + _motion.transfer.x)
	var hip := _fit_pelvis(floor_y,sway)
	var lean := 0.036 + alarm.flinch*0.18 + 0.265*_load - _motion.rotation.x + _stumble*0.14
	var breath := 0.009 * sin(2.4 * _clock + 0.37 * _load)
	_body.position = Vector3(sway, hip + 0.06 + breath, 0.013 - _load * 0.024)
	_body.rotation = Vector3(-lean,(0.085+_motion.rotation.y)*_shoulder+0.46*_glance+alarm.focus*alarm.turn*0.39,-sway*1.25-alarm._side*alarm.bend*0.12)
	_drape(delta)
	_update_face(delta,0.0,Vector2(1.19*_glance,-.16*_stumble+.05*push))
	if _backpack:
		_backpack.rotation = Vector3(-0.024 - 0.06*push, -0.035*_shoulder, 0.043*_weight_side)
		_backpack.position.y = 0.354+0.009*push-0.012*_stumble
	for i in 2:
		var sign_side := -1.0 if i == 0 else 1.0
		_plant(i,hip)
		# The grip pulls rearwards under load, yielding slightly on each planted
		# foot. The raised elbow clears the hip instead of passing through it.
		var drop := 0.470 - 0.085*alarm.flinch - 0.031*_load + 0.013*sign_side*_shoulder
		var reach := 0.205 + 0.132*_load + 0.03*push - 0.057*_stumble
		# Hands yield to the pull without swinging sideways with the chest.
		var grip_at := Vector3(sign_side*(0.319+0.013*_load)-.108*_glance,0.518-drop,reach+.091*sign_side*_glance)
		Duties.reach(_arms[i],_elbows[i],grip_at,sign_side,1.0)
