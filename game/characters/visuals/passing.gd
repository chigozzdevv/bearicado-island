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

func _clear(actor: Node3D, start: Vector3, end: Vector3) -> bool:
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

func approach(actor: Node3D, goal: Vector3, keeper: Vector3) -> Vector3:
	diverted = false
	var at := actor.global_position
	if not keeper.is_finite() or at.distance_squared_to(keeper)>LOOK_AHEAD*LOOK_AHEAD:
		_via = Vector3.INF
		return goal
	keeper.y = at.y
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
		if not _clear(actor,at,waypoint): continue
		var onward := waypoint.move_toward(goal,1.8)
		_exit = Vector3.INF
		if not _clear(actor,waypoint,onward):
			# Tuck back into the lane between the keeper and a nearby tree.
			var corner := keeper + pass_side * .43 + heading * .68
			if not _clear(actor,waypoint,corner) or not _clear(actor,corner,corner.move_toward(goal,1.25)): continue
			_exit = corner
		_around = keeper
		_goal = goal
		_via = waypoint
		diverted = true
		return _via
	diverted = gap<SPACE+.08
	return at if diverted else goal
