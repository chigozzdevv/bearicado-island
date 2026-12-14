extends RefCounted
## Follow the open road from the bell. Swing the real barrier and its
## collisions together, leaving room for the keeper to turn back.
var crossing: bool
var travelling := true
var goal: Vector3
var _door: Node3D
var _rest: Transform3D
var _hinge: Vector3
var _swing := 0.0
var _shut := false
var _opening: Array[Node] = []


func _init(winter: Node3D, posts, east: bool) -> void:
	crossing = east
	_door = posts.wicket if east else winter.get_node("GateFront")
	_rest = _door.transform
	# Route through the opening while the boards are still swinging.
	# Movement and contact keep using the real collision shapes.
	_opening = _door.find_children("*","CollisionObject3D",true,false)
	for barrier in _opening: barrier.add_to_group(&"opening_gate")
	_hinge = Vector3.RIGHT * (1.23 if east else -1.865)


func _bridge(at: Vector3) -> Vector3:
	# Dusk can catch the keeper west of the storehouse, well short of the bell.
	if at.x < 2.92 and at.z > 3.4 and at.z < 6.42:
		return Vector3(2.36,0,6.82) if at.z >= 4.85 else Vector3(2.36,0,3.05)
	if at.x < 7.35 and at.z >= 6.42: return Vector3(8.46,0,6.76)
	if at.x >= 7.35 and at.x < 9.91 and at.z > 2.45: return Vector3(9.05,0,1.96)
	if at.x < 7.07 and at.z > 3.91: return Vector3(7.46,0,4.71)
	if at.x < 9.91 and at.z > 2.45: return Vector3(8.41,0,1.96)
	if at.x < 12.02: return Vector3(13.45,.12,2.03)
	if at.x < 22.19: return Vector3(23.62,.12,2.03)
	# The old pier projects out into the lane between the ice and the sled.
	return Vector3(26.87,.05,-.27)


func _south(at: Vector3) -> Vector3:
	if at.x > 3.12 and at.z < 4.04: return Vector3(2.27,0,2.81)
	if at.x > 3.12 and at.z < 6.35: return Vector3(6.31,0,7.23)
	if absf(at.x) > 1.22 and at.z < 9.94: return Vector3(0,0,8.35)
	return Vector3(.3,0,13.13)


func advance(night, delta: float) -> void:
	var feet: Vector3 = night._player.global_position
	if travelling:
		goal = _bridge(feet) if crossing else _south(feet)
		travelling = (feet.x < 25.97 and (feet.z > -3.51 or feet.x < 15.)) if crossing else feet.z < 12.35
	if _shut: return
	var target := 1. if travelling else 0.
	if not travelling and absf(feet.x - 12.6 if crossing else feet.z - 10.05) < 1.15:
		return
	var before := _swing
	_swing = move_toward(_swing,target,delta*.83)
	if before == _swing: return
	if before == 0. or before == 1.: night._cue("gate",_door.global_position,-7.)
	var rotation := Basis(Vector3.UP,(-PI if crossing else PI)*.5*smoothstep(0.,1.,_swing))
	_door.transform = _rest * Transform3D(rotation,_hinge - rotation*_hinge)
	if _swing == 0. or _swing == 1.: _finish_turn()
	if _swing == 0.: _shut = true


func guide(hud, camera: Camera3D) -> void:
	hud.objective("Cross the bridge to Mara" if crossing else "Leave by the south gate")
	hud.context_action("")
	hud.guide(camera,goal+Vector3.UP*1.35)


func _finish_turn() -> void:
	for barrier in _opening:
		if is_instance_valid(barrier): barrier.remove_from_group(&"opening_gate")
	_opening.clear()


func close() -> void:
	_finish_turn()
	if is_instance_valid(_door): _door.transform = _rest
