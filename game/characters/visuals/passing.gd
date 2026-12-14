extends RefCounted
## Steer around the keeper without abandoning a post or skipping a path corner.

const SPACE := 0.79
const LOOK_AHEAD := 2.45
var diverted := false
var _via := Vector3.INF
var _exit := Vector3.INF
var _around := Vector3.INF
var _goal := Vector3.INF
var _query: PhysicsShapeQueryParameters3D

func clears(actor: Node3D, start: Vector3, end: Vector3) -> bool:
	if not _query:
		_query = PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = .245
		capsule.height = 1.31
		_query.shape = capsule
		_query.collision_mask = 1
	_query.transform.origin = start + Vector3.UP*.95
	_query.motion = end-start
	var world := actor.get_world_3d().direct_space_state
	var span := world.cast_motion(_query)
	if span.size()<1 or span[0]<.999: return false
	_query.transform.origin = end + Vector3.UP*.95
	_query.motion = Vector3.ZERO
	return world.intersect_shape(_query,1).is_empty()

# A keeper can stand on a corner, unlike a final hand-off where the worker
# can stop short. Trace an arc into the next lane and test every chord.
var _bend := Vector3.INF
var _keeper := Vector3.INF
var _path := PackedVector3Array()
var _step := 0

func _around_bend(actor: Node3D, at: Vector3, keeper: Vector3, goal: Vector3, onward: Vector3) -> void:
	_bend = goal
	_keeper = keeper
	_path.clear()
	_step = 0
	var out := goal.move_toward(onward,1.66) if keeper.distance_squared_to(goal)<1.07 else goal
	out.y = at.y
	var from := (at-keeper).normalized()
	var along := (out-keeper).normalized()
	var short := from.signed_angle_to(along,Vector3.UP)
	for angle: float in [short,short-TAU if short>0. else short+TAU]:
		var pieces := maxi(1,ceili(absf(angle)/.57))
		var prev := at
		for i in range(0 if at.distance_squared_to(keeper)<.81 else 1,pieces+1):
			var point := keeper+from.rotated(Vector3.UP,angle*i/pieces)*.738
			if not clears(actor,prev,point):
				_path.clear()
				break
			_path.append(point)
			prev = point
		if not _path.is_empty() and clears(actor,prev,out) and (out.is_equal_approx(onward) or clears(actor,out,onward)):
			_path.append(out)
			return
		_path.clear()


func approach(actor: Node3D, goal: Vector3, keeper: Vector3, onward := Vector3.INF) -> Vector3:
	diverted = false
	var at := actor.global_position
	if not keeper.is_finite() or at.distance_squared_to(keeper)>LOOK_AHEAD*LOOK_AHEAD:
		_via = Vector3.INF
		_bend = Vector3.INF
		return goal
	keeper.y = at.y
	var bend := onward.is_finite() and (keeper.distance_squared_to(goal)<1.07 or
		keeper.distance_squared_to(Geometry3D.get_closest_point_to_segment(keeper,at,goal)) < .61)
	if bend or (_bend==goal and _step<_path.size() and _keeper.distance_squared_to(keeper)<=.04):
		if _bend!=goal or _keeper.distance_squared_to(keeper)>.04:
			_around_bend(actor,at,keeper,goal,onward)
		if _step<_path.size():
			if _step+1<_path.size() and at.distance_squared_to(_path[_step])<.0036: _step+=1
			diverted = _step+1<_path.size()
			return _path[_step]
	else:
		_bend = Vector3.INF
	var lane := goal - at
	lane.y = 0.0
	var offset := keeper - at
	var gap := offset.length()
	var heading := lane.normalized()
	var across := heading.cross(Vector3.UP)
	var lateral := across.dot(offset)
	if _via.is_finite() and _goal.distance_squared_to(goal)<.08 and _around.distance_squared_to(keeper)<.04:
		if at.distance_squared_to(_via)<.016:
			_via = _exit
			_exit = Vector3.INF
		if _via.is_finite():
			diverted = true
			return _via
	if lane.is_zero_approx() or lane.dot(offset)<=0.0: return goal
	if absf(lateral)>=SPACE or heading.dot(offset)>lane.length()+SPACE: return goal
	# If the keeper is standing where the worker needs to stop, deliver from
	# the near side. Otherwise lead the turn until the trailing foot is past.
	if keeper.distance_squared_to(goal)<SPACE*SPACE:
		var near := keeper - offset.normalized()*SPACE
		near.y = goal.y
		return near
	var side := across if lateral<=0 else -across
	for pass_side: Vector3 in [side,-side]:
		var radius := 1.08 if gap>1.3 else .96
		var waypoint := keeper + pass_side*radius
		if gap<1.24: waypoint -= heading*(1.24-gap)*.82
		waypoint.y = goal.y
		if not clears(actor,at,waypoint): continue
		var leaving := waypoint.move_toward(goal,1.8)
		_exit = Vector3.INF
		if not clears(actor,waypoint,leaving):
			# Tuck back into the lane between the keeper and a nearby tree.
			var corner := keeper + pass_side * .43 + heading * .68
			if not clears(actor,waypoint,corner) or not clears(actor,corner,corner.move_toward(goal,1.25)): continue
			_exit = corner
		_around = keeper
		_goal = goal
		_via = waypoint
		diverted = true
		return _via
	diverted = gap<SPACE+.08
	return at if diverted else goal
