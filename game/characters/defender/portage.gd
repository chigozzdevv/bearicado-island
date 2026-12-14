extends RefCounted
## Keep one world object through pickup, travel and delivery. The handle
## drives the glove, so neither the load nor its contents jump to a new rig.
const PALM := preload("res://characters/defender/reach.gd").PALM
var item: Node3D
var handle := Vector3.ZERO
var _lift_from := Transform3D.IDENTITY
var _hold_from := Transform3D.IDENTITY
var _grip := Vector3.ZERO
var _pose := Basis.IDENTITY
var _swing := 0.0
var _lift := 0.0
var _weight := 0.0
var _aim := 0.0
var _end := Transform3D.IDENTITY
var _arc := 0.0
var _unload := 0.0

func take(prop: Node3D, at: Vector3, hold: Vector3, face := Basis.IDENTITY, sway := 1.0) -> void:
	item = prop
	handle = at
	_lift_from = prop.global_transform
	# Lift relative to the eye from the instant of pickup. A quick turn
	# must carry the handle along with the hand on the very first frame.
	var eye := prop.get_viewport().get_camera_3d()
	_hold_from = eye.global_transform.affine_inverse()*_lift_from if eye else Transform3D(face,hold-face*at)
	_grip = hold
	_pose = face
	_swing = sway
	_weight = 1.0
	_lift = 0.0
	_aim = 0.0
	_unload = 0.0
	_end = _lift_from

func lower(place: Vector3, fraction: float, arc: float, face := Basis.IDENTITY) -> void:
	if not is_instance_valid(item): return
	_unload = smoothstep(0,1,fraction)
	_end = Transform3D(face.scaled_local(_lift_from.basis.get_scale()),place)
	_arc = arc
	if fraction >= 1.0:
		item.global_transform = _end
		item = null

func ready() -> bool:
	return is_instance_valid(item) and item.is_inside_tree() and item.visible

func pose(dt: float, camera: Camera3D, left: Node3D, right: Node3D, curl: float, hands) -> float:
	if not ready(): return curl
	_lift = minf(1.0,_lift+dt*1.98)
	var t := smoothstep(.0,1.,_lift)
	var action: bool = hands._switch_left > .0 or hands._reload_age < 1.49 or hands._rifle_shot < .58 or hands._swing_age < hands.SWING_TIME
	# When the player takes up a grip, bring the load back with the glove
	# even if the feedback from the previous action is still fading out.
	var reaching: bool = hands.reach.weight>0.0
	if reaching: _aim = 0.
	elif action: _aim = .3
	_aim = maxf(0.0,_aim-dt)
	_weight = move_toward(_weight,float(_aim<=0),dt*(6.55 if reaching else (4.4 if _aim<=0 else 9.5)))
	var cradle := smoothstep(.0,1.,_weight)
	var stride: float = sin(hands._stride*TAU) * hands._pace
	var landing := float(hands._plant)
	var balance: float = float(hands._turn)*.67 + stride*.027*_swing
	var sway := Vector3(balance*.3,.006*sin(hands._breath)+stride*.012-landing*.022,.022*stride)
	var local := _grip+sway
	local.x += .093*hands._narrow
	var rotation := Basis(Vector3.FORWARD,balance)*Basis(Vector3.RIGHT,stride*.055*_swing)*_pose
	# Lower to the strap while both hands are busy, without losing the item.
	local += Vector3(-.14,-.585,.067)*(1.-cradle)*t
	var world := camera.global_basis*rotation.scaled_local(_lift_from.basis.get_scale())
	var anchor := camera.to_global(local)
	var pose_at := Transform3D(world,anchor-world*handle)
	if t<1.0:
		var start := camera.global_transform*_hold_from
		pose_at = start.interpolate_with(pose_at,t)
		pose_at.origin = (start*handle).lerp(anchor,t)-pose_at.basis*handle
		pose_at.origin += camera.global_basis.y*.082*sin(PI*t)
	if _unload>0.0:
		pose_at=pose_at.interpolate_with(_end,_unload)
		pose_at.origin+=Vector3.UP*_arc*sin(_unload*PI)
	item.global_transform = pose_at
	var palm := camera.to_local(pose_at*handle)
	if palm.z>-.08: return curl
	var fist := Basis.from_euler(Vector3(-.1,-.28,-1.23-balance))
	var contact := cradle
	# Keep the wrist reachable if a player turns during the handoff.
	contact *= 1.-smoothstep(.88,1.08,palm.distance_to(Vector3(-.28,-.20,.04)))
	left.quaternion = left.quaternion.slerp(fist.get_rotation_quaternion(),contact)
	left.position = left.position.lerp(palm-fist*PALM,contact)
	var tilt: float = contact*(1.-hands.reach.weight)
	right.position += Vector3(.045,-.081,.051)*tilt
	right.rotation.x -= .24*tilt
	return lerpf(curl,.99,contact)
