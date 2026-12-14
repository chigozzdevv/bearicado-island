extends RefCounted
## Routes around the palisade and through its physical openings. The same path feeds the compass and radar.
const JETTY_TOE := Vector2(-22.88,24.06)
const JETTY_HEAD := Vector2(-21.42,30.51)
const JETTY_LAND := Vector2(-21.41,20.77)
const POINTS := [
	Vector2(-9,13), Vector2(0,13), Vector2(8,13), Vector2(13.8,12.8),
	Vector2(14,7), Vector2(13.4,2), Vector2(10.2,2), Vector2(7,2),
	Vector2(5.4,6.7), Vector2(1.0,7.6), Vector2(-5,6.8), Vector2(-9,-3.8),
	Vector2(-14,-3.8), Vector2(-14,12.8), Vector2(-14,-13), Vector2(-4.3,-13),
	Vector2(-4.3,-8.6), Vector2(13.8,-13), Vector2(20,2),
	Vector2(-7,17), Vector2(-13,16), Vector2(-18,17), Vector2(-17.65,21.95), Vector2(-20.8,22.35),
	Vector2(-20.8,18.1), Vector2(-22.2,20.3),
	Vector2(-19.73,18.55), Vector2(-21.41,20.77), Vector2(-22.81,24.06),
	Vector2(-22.53,25.59), Vector2(-22.15,27.31), Vector2(-21.53,29.85),
	Vector2(-13.2,1.0), Vector2(-17.2,1.6), Vector2(-17.5,12.0),
	Vector2(-2.7,-13.5), Vector2(4.8,-13.9), Vector2(8.8,-13.4), Vector2(11.5,-17),
	Vector2(-14.2,-3.75), Vector2(-10.6,-3.75), Vector2(-9.15,-3.15),
	Vector2(-6.14,.24), Vector2(-6.17,-3.67), Vector2(-6.06,-9.21),
	Vector2(-12.49,-5.75), Vector2(-12.49,-9.6), Vector2(-13.05,-12.71),
	Vector2(23.41,1.97), Vector2(26.66,-.83), Vector2(26.34,-3.93),
	Vector2(12.52,-8.8), Vector2(12.52,-2.6), Vector2(12.52,2.0),
	Vector2(12.52,4.1), Vector2(12.52,8.15),
	Vector2(-8.94,0.2), Vector2(-9.06,5.4), Vector2(-7.65,6.48), Vector2(-4.1,6.52),
	Vector2(-3.1,5.93), Vector2(1.05,3.8)
]
var _graph := AStar2D.new()
var _cooldown := 0.0
var _route := PackedVector2Array()
var _previous := Vector2(INF,INF)
var next_point := Vector2.ZERO
var _clearance := PhysicsShapeQueryParameters3D.new()

func _init() -> void:
	var shoulder := SphereShape3D.new()
	shoulder.radius = 0.33
	_clearance.shape = shoulder
	_clearance.collision_mask = 1 | 4

func reset() -> void:
	_graph.clear()
	_route.clear()
	_cooldown = 0.0
	_previous = Vector2(INF,INF)

func _clear(space: PhysicsDirectSpaceState3D, a: Vector2, b: Vector2) -> bool:
	if a.distance_squared_to(b) < 0.10:
		return true
	# The raised bridge can be entered from its ramps at either end. Its long
	# edges are below the waist-high clearance used elsewhere on the island.
	for edge_z: float in [0.92,3.14]:
		if Geometry2D.segment_intersects_segment(a,b,Vector2(12.79,edge_z),Vector2(22.30,edge_z)) != null:
			return false
	# Cast the full width of the player through the corridor. A thin timber
	# upright can fit between ray samples and still catch the player's shoulder.
	_clearance.transform = Transform3D(Basis.IDENTITY,Vector3(a.x,0.76,a.y))
	_clearance.motion = Vector3(b.x-a.x,0.0,b.y-a.y)
	return space.cast_motion(_clearance)[0] >= 1.0

func _build() -> void:
	# Keep every possible shortcut until it actually lies on a candidate
	# path. Most pairs never need a physics query.
	for i in POINTS.size():
		_graph.add_point(i,POINTS[i])
		for j in i:
			if POINTS[i].distance_squared_to(POINTS[j]) < 360:
				_graph.connect_points(i,j)

func _find_path(space: PhysicsDirectSpaceState3D, start: int, end: int) -> PackedVector2Array:
	# Test in travel order. A cast starting inside a closed gate may
	# ignore it. Restore blocked edges after the search so an opened gate
	# or a moving load can clear the route on the next request.
	var cut := PackedInt32Array()
	var result := PackedVector2Array()
	var checked := PackedByteArray()
	checked.resize((end + 1) * (end + 1))
	var ids := _graph.get_id_path(start,end)
	while not ids.is_empty():
		var clear := true
		for i in range(1,ids.size()):
			var from := ids[i-1]
			var to := ids[i]
			var key := from * (end+1) + to
			if checked[key]: continue
			if _clear(space,_graph.get_point_position(from),_graph.get_point_position(to)):
				checked[key] = 1
			else:
				_graph.disconnect_points(from,to)
				if from < start and to < start:
					cut.append(from)
					cut.append(to)
				clear = false
		if clear:
			for id in ids: result.append(_graph.get_point_position(id))
			break
		ids = _graph.get_id_path(start,end)
	for index in range(0,cut.size(),2):
		_graph.connect_points(cut[index],cut[index+1])
	return result

func _on_jetty(point: Vector2) -> bool:
	return point.y >= JETTY_TOE.y - 0.4 and point.distance_to(Geometry2D.get_closest_point_to_segment(point,JETTY_TOE,JETTY_HEAD)) < 1.18

func advance(delta: float, space: PhysicsDirectSpaceState3D, at: Vector3, target: Vector3) -> void:
	var pos := Vector2(at.x,at.z)
	var goal := Vector2(target.x,target.z)
	var dock_goal := _on_jetty(goal)
	var on_boards := _on_jetty(pos)
	# Both sides have solid rails below the level of the village. Enter and
	# leave along the boardwalk even when the shore is close across the rail.
	if on_boards and (dock_goal or pos.distance_to(JETTY_TOE) > 0.53):
		var approach := goal if dock_goal else JETTY_TOE
		var center := Geometry2D.get_closest_point_to_segment(approach,JETTY_TOE,JETTY_HEAD)
		next_point = center if pos.distance_to(center)>0.42 else approach
		_route = PackedVector2Array([pos,next_point])
		if not dock_goal: _route.append(JETTY_LAND)
		_route.append(goal)
		_cooldown = 0.0
		return
	if not dock_goal and pos.distance_to(JETTY_TOE)<1.45 and goal.distance_to(JETTY_TOE)>3.8:
		next_point = JETTY_LAND
		_route = PackedVector2Array([pos,next_point,goal])
		_cooldown = 0.0
		return
	# The bell has two angled uprights. Approach the head of the gangway
	# around its village side before turning towards the sea.
	if dock_goal and not on_boards and pos.x > -19.46 and pos.x < -15.5 and pos.y < 21.3:
		var corner := Vector2(-19.91,18.24)
		if pos.y < 19.6 and _clear(space,pos,corner):
			next_point = corner
			_route = PackedVector2Array([pos,corner,JETTY_LAND,JETTY_TOE,goal])
			_cooldown = 0.0
			return
	var final_goal := goal
	if dock_goal and not on_boards:
		goal = JETTY_TOE
	_cooldown -= delta
	if _cooldown > 0 and goal.distance_squared_to(_previous) < 0.5 and (_route.size() < 3 or pos.distance_squared_to(next_point) > 0.36):
		return
	# Recheck a stationary route occasionally in case a barrier fell.
	if not _route.is_empty() and pos.distance_squared_to(_route[0]) < 0.01 and goal.distance_squared_to(_previous) < 0.01 and _cooldown > -0.65:
		return
	_cooldown = 0.28
	_previous = goal
	# A passer-by yields locally. Planning a detour around them can
	# reverse the compass twice in a single stride.
	var nearby: Array[RID] = []
	var tree := Engine.get_main_loop() as SceneTree
	for body: CollisionObject3D in tree.get_nodes_in_group(&"walking_crew"):
		if body.collision_layer & _clearance.collision_mask:
			nearby.append(body.get_rid())
	for gate: CollisionObject3D in tree.get_nodes_in_group(&"opening_gate"):
		nearby.append(gate.get_rid())
	_clearance.exclude = nearby
	next_point = goal
	_route = PackedVector2Array([pos,goal])
	if _clear(space,pos,goal):
		if goal != final_goal: _route.append(final_goal)
		return
	if _graph.get_point_count() == 0:
		_build()
	var start := POINTS.size()
	var end := start+1
	_graph.add_point(start,pos)
	_graph.add_point(end,goal)
	for i in POINTS.size():
		var waypoint: Vector2 = POINTS[i]
		if waypoint.distance_squared_to(pos) < 740:
			_graph.connect_points(start,i)
		if waypoint.distance_squared_to(goal) < 740:
			_graph.connect_points(end,i)
	var path := _find_path(space,start,end)
	_graph.remove_point(start)
	_graph.remove_point(end)
	if path.size() > 1:
		_route = path
		# Reaching a graph vertex can make it the first point of the newly
		# computed route again. Follow the outgoing segment in that case.
		next_point = path[2] if path.size() > 2 and pos.distance_squared_to(path[1]) < 0.13 else path[1]
	if goal != final_goal: _route.append(final_goal)

func path() -> PackedVector2Array:
	return _route
