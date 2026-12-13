extends RefCounted
## A single planted-foot phase feeds the camera, sleeve swing, sound and snow.
## Integrate measured travel so pushing against a wall never walks in place.
var phase := 0.0
var pace := 0.0
var landing := 0.0
var side := 1.0
var shift := Vector3.ZERO
var offset := Vector3.ZERO
var roll := 0.0
var _plant := 0.0
var _lateral := 0.0
var _drive := 0.0
var _stopped := true
var _last_speed := 0.0
var _fall_speed := 0.0
var _settle := 0.0
var _settle_rate := 0.0

func reset() -> void:
	phase = 0.0
	pace = 0.0
	landing = 0.0
	shift = Vector3.ZERO
	offset = Vector3.ZERO
	roll = 0.0
	_plant = 0.0
	_lateral = 0.0
	_drive = 0.0
	_last_speed = 0.0
	_fall_speed = 0.0
	_stopped = true
	_settle = 0.0
	_settle_rate = 0.0

func advance(dt: float, travel: Vector3, grounded: bool, surface: String, pushing: bool) -> bool:
	var speed := Vector2(travel.x,travel.z).length()
	var run := smoothstep(3.3,6.5,speed)
	var moving := grounded and speed > 0.14 and (pushing or speed > 1.25)
	var planted := false
	var blend := 1.0-exp(-dt*13.0)
	var velocity := Vector3(travel.x,0,travel.z) if grounded else Vector3.ZERO
	_lateral = lerpf(_lateral,clampf(velocity.x/4.2,-1,1),blend)
	_drive = lerpf(_drive,clampf(-velocity.z/4.2,-1,1),blend)
	shift = shift.lerp(velocity,1.0-exp(-dt*7.5))
	landing = move_toward(landing,0.0,dt*5.7)
	pace = lerpf(pace, smoothstep(0.06,3.25,speed) if moving else 0.0,blend)
	if moving:
		# At walking speed the heel lands under a shorter stride than in a run.
		var length := lerpf(0.53,1.25,smoothstep(0.0,3.8,speed)) + 0.57*run
		if surface == "ice": length *= 0.92
		if _stopped:
			_plant = 0.58
			_stopped = false
		_plant += speed*dt / length
		if _plant >= 1:
			_plant = fmod(_plant,1.0)
			side *= -1
			landing = 0.67+0.33*run
			planted = true
		phase = (_plant + (1.0 if side > 0 else 0.0))*0.5
	elif speed < 0.075:
		_stopped = true
	if not grounded:
		_fall_speed = maxf(-travel.y,_fall_speed)
	elif _fall_speed > 0:
		if _fall_speed > 1.65:
			_settle_rate -= minf(1.8,_fall_speed*0.29)
			landing = 1.0
			planted = true
		_fall_speed = 0.0
	# Damped suspension catches the weight on braking and landing.
	_settle_rate -= clampf(_last_speed-speed,0.0,1.15)*0.13
	_last_speed = speed
	_settle_rate += (-340.0*_settle - 26.0*_settle_rate)*dt
	_settle = clampf(_settle+_settle_rate*dt,-0.065,0.015)
	var t := phase*TAU
	var transfer := -sin(t-0.24)
	var compression := -cos(2.0*t-0.72) - 0.16*cos(4.0*t-1.06)
	var amplitude := pace * (0.78 if surface=="ice" else 1.0)
	offset.x = transfer*0.022*amplitude + 0.017*_lateral
	offset.y = _settle + amplitude * (compression*lerpf(0.016,0.027,run) - 0.012*run)
	offset.z = (0.009*sin(2.0*t-0.8)*amplitude - 0.018*run)*_drive
	roll = -0.0042*transfer*amplitude - 0.009*_lateral
	return planted
