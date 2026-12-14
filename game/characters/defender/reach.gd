extends RefCounted
## The interaction point lives on the prop. A short approach uses the normal
## capsule, then the palm follows the grip as the prop moves in world space.
const REST := 0.72
const LIMIT := 1.055
const PALM := Vector3(0.005, -0.038, -0.102)
const PAD := Vector3(0.004, -0.036, -0.135)
var point := Vector3.ZERO
var stance := Vector3.INF
var pivot := Vector3.INF
var grip_axis := Vector3.ZERO
var _forearm: Node3D
var _wrist := Vector3.ZERO
var _face := Vector3.INF
var requested := false
var contact := false
var mode := ""
var weight := 0.0
var grasp := 0.0
var lean := Vector3.ZERO
var _focus := Vector3.ZERO
var _pivoting := false
var _framing := 0.
var _time := 0.0
var _close := false
var _manual := 0.0
var _look_stroke := Vector2.ZERO
var _look_gap := 0.0
var _recover := 0.0
var _blocked := false
var _align := false

func release() -> void:
	_forearm = null
	_face = Vector3.INF
	# Hand and posture return through advance(), the view is free immediately.
	requested = false
	contact = false
	_align = false
	_framing = 0.
	_recover = 0.0
	_time = 0.0
	_look_stroke = Vector2.ZERO
	_look_gap = 0.0
	_close = false
	_manual = 0.0
	stance = Vector3.INF
	pivot = Vector3.INF

func reset() -> void:
	release()
	mode = ""
	grip_axis = Vector3.ZERO
	weight = 0.0
	grasp = 0.0
	lean = Vector3.ZERO

func support(forearm: Node3D, wrist: Vector3, eyes: Vector3) -> void:
	_forearm = forearm
	_wrist = wrist
	_face = eyes

func look_input(movement: Vector2) -> void:
	if movement.is_zero_approx(): return
	_recover = 0.0
	if _time <= 0: return
	if _look_gap > 0.26: _look_stroke = Vector2.ZERO
	_look_gap = 0.0
	_look_stroke += movement
	if _look_stroke.length_squared() > 0.008 * 0.008: _manual = 0.26

func turned_away() -> bool:
	return _manual > 0 and _look_stroke.length_squared() >= 0.38 * 0.38

func request(player: CharacterBody3D, target: Vector3, kind: String, align := true) -> bool:
	if not player.active or not target.is_finite(): return false
	if mode != kind or point.distance_squared_to(target) > 1.44:
		# The caller may have already supplied the stance for this grip.
		var spot := stance
		var hub := pivot
		reset()
		stance = spot
		pivot = hub
	mode = kind
	point = target
	# The bar moves with the trolley. Keep looking over it as it rolls
	# instead of turning back toward the place where the hand first landed.
	_pivoting = pivot.is_finite()
	if _pivoting:
		# Frame the spindle while the hand follows a moving handle.
		_focus = pivot
		pivot = Vector3.INF
	elif _time == 0.0 or kind in ["push","assist"] or (not contact and _manual<=0 and weight<=0.01):
		_focus = target
	_align = align
	requested = true
	var flat := target - player.global_position
	flat.y = 0
	var gap := flat.length()
	_blocked = false
	if gap > 0.28:
		var origin := player.global_position + Vector3.UP * clampf(target.y - player.global_position.y + 0.12,1.0,1.55)
		var ray := PhysicsRayQueryParameters3D.create(origin,target-flat.normalized()*0.09, 1|4)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			var tolerance := 0.48 if kind=="press" and hit.collider.has_meta("night_post") else 0.20
			_blocked = hit.position.distance_to(target) > tolerance
	_close = not _blocked and gap <= LIMIT
	return _close and contact

func advance(player: CharacterBody3D, input: Vector3, dt: float) -> Vector3:
	_look_gap += dt
	_manual = maxf(0.0,_manual-dt)
	if not player.active: reset()
	var engaged := requested
	var spot := stance
	stance = Vector3.INF
	requested = false
	var flat := point - player.global_position
	flat.y = 0
	var dist := flat.length()
	var direction := flat.normalized()
	var goal := Vector3.ZERO
	if engaged:
		_recover = 0.0
		_time += dt
		# Lean from the waist for a low case. Keep the eye on the player's
		# side of the target and avoid following every turn of a crank.
		var towards := (_focus-player.global_position)*Vector3(1,0,1) if _pivoting else flat
		var depth := clampf(towards.length() - (0.72 if _pivoting else 0.62),0.0,0.245) if not _blocked else 0.0
		var bend := clampf(player.global_position.y + 1.45 - _focus.y,0.0,0.56)
		goal = towards.normalized() * depth + Vector3.DOWN * bend * (0.25 if mode=="push" else 0.90)
		var lifting := mode=="assist" and _face.is_finite()
		if lifting:
			# Leave room between the two bodies as the injured person leans in.
			# Rise with their shoulders while the hand follows the wrist below.
			bend = clampf(player.global_position.y+1.50-lerpf(point.y,_face.y,.40),0.,.49)
			goal = direction*clampf(dist-.83,-.105,.18) + Vector3.DOWN*bend
		goal *= 1.0-smoothstep(1.05,1.65,dist)
		if _manual <= 0 and _align and dist > 0.10 and not _blocked:
			# Recover a stopped lever near the edge of its arc. Ease toward
			# the grip until it fits, then keep the view steady through contact.
			if _pivoting and _close and _time>.28 and not contact and not player.view_camera().is_position_in_frustum(point):
				_framing = move_toward(_framing,1.,dt*3.15)
			var aim := _focus.lerp(point,_framing) - player.global_position - Vector3.UP*1.65 - lean
			var yaw := atan2(-aim.x,-aim.z) - (0.0 if _pivoting else 0.095)
			var framing := 0.38 if mode=="push" else (0.32 if mode=="pull" else -0.070)
			if _pivoting or lifting: framing = 0.0
			var pitch := clampf(atan2(aim.y,Vector2(aim.x,aim.z).length())+framing,-1.10,0.30)
			if lifting:
				var upper := _face - player.global_position - Vector3.UP*1.65 - lean
				var center := aim.lerp(upper,0.55)
				yaw = atan2(-center.x,-center.z)
				var high := atan2(upper.y,Vector2(upper.x,upper.z).length())
				pitch = clampf(lerpf(pitch,high,.55),-1.10,.31)
			player._yaw_goal = rotate_toward(player._yaw_goal,yaw,dt * 5.8)
			player._pitch_goal = move_toward(player._pitch_goal,pitch,dt*3.6)
	else:
		if _time > 0.15 and _align and contact and _manual <= 0: _recover = 0.38
		if _recover > 0.0:
			_recover = maxf(0.0,_recover-dt)
			if player._pitch_goal < -0.17:
				player._pitch_goal = move_toward(player._pitch_goal,-0.17,dt*2.35)
		_time = 0.0
		_framing = 0.
		_look_stroke = Vector2.ZERO
		_close = false
	lean = lean.lerp(goal,1.0-exp(-12.0*dt))
	if lean.length_squared() < 0.0000001: lean = Vector3.ZERO
	var visible: bool = player.view_camera().is_position_in_frustum(point) if _close else false
	var stowing := mode in ["timber","tin"] and point.distance_to(_focus)>0.07
	var reach := engaged and _close and (visible or ((contact or stowing) and _manual<=0))
	weight = move_toward(weight,float(reach),dt * (5.3 if reach else 6.2))
	contact = reach and weight >= 1.0
	grasp = move_toward(grasp, float(contact), dt * (9.0 if contact else 14.0))
	if not engaged or not _align or _manual > 0.0: return input
	if stowing: return Vector3.ZERO
	if spot.is_finite():
		var step := spot-player.global_position
		step.y = 0
		if step.length() > 0.03: return (step*8).limit_length(3.6)
		return Vector3.ZERO
	if _blocked: return input.limit_length(1.5)
	# Walk the last half step, never write a position or phase through cover.
	if dist < 0.29 and grasp < 0.1: return -direction*1.25
	if dist > REST + 0.015 and grasp < 0.1:
		return direction * minf(3.6, (dist-REST)*10.0)
	return Vector3.ZERO

func palm() -> Vector3:
	match mode:
		"press","push": return PAD
		"pull": return Vector3(0.005,-0.031,-0.102)
		"tin": return Vector3(0.005,-0.028,-0.102)
	return PALM

func apply(camera: Camera3D, left: Node3D, right: Node3D, curl: float, night: bool) -> float:
	if weight <= 0: return curl
	if mode=="assist" and is_instance_valid(_forearm): point = _forearm.to_global(_wrist)
	var local := camera.to_local(point)
	if local.z >= -0.035: return curl
	var mix := smoothstep(0,1,weight)
	var pivot := camera.global_position - camera.global_basis.x*0.255 - Vector3.UP*0.26
	var forward := point - pivot
	forward.y = 0
	if forward.is_zero_approx(): return curl
	var orientation := Basis.looking_at(forward.normalized(), Vector3.UP)
	orientation = orientation.rotated(orientation.x, -0.16 if mode=="press" else -0.105)
	if mode in ["timber","tin"] and not grip_axis.is_zero_approx():
		var bar := grip_axis if grip_axis.dot(orientation.x) > 0 else -grip_axis
		var hand := Basis(bar,Vector3.UP,bar.cross(Vector3.UP)).orthonormalized()
		orientation = orientation.slerp(hand,0.85*smoothstep(0.2,0.95,mix))
	if mode=="pull": orientation = orientation.rotated(orientation.z,-1.12)
	var wrist := camera.global_basis.inverse()*orientation
	var end := local - wrist*palm()
	# Lead with the knuckles, clear the lip, then plant. No procedural
	# bob or drift survives in the hand once the grip is fully engaged.
	var arc := sin(mix*PI)
	left.position = left.position.lerp(end,mix)+Vector3(-0.044,0.079,0.034)*arc
	left.quaternion = left.quaternion.slerp(wrist.get_rotation_quaternion(),mix)
	right.position += Vector3(0.089,-0.26 if night else -0.11,0.022)*mix
	right.rotation.x -= (0.47 if night else 0.20)*mix
	return lerpf(curl,0.05+grasp*(0.14 if mode in ["press","push"] else 0.94),mix)
