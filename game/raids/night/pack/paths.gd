extends RefCounted
## Local recovery for a bear caught behind a lodge, net or load. Scan the
## actual island progressively during the approach. Open snow stays on the
## usual steering path and never asks for a route.
const Geography := preload("res://outpost/geography.gd")
const CELL := 0.78
const EXTENT := 21
const WIDTH := EXTENT*2+1
var _grid := AStarGrid2D.new()
var _origin: Vector3
var _checked := 0
var _waiting := false
var _probe := PhysicsShapeQueryParameters3D.new()
var _tracks := {}
var recoveries := 0
var _pending := Vector3.INF

func _init(center: Vector3, on_demand := false) -> void:
	_origin=Vector3(center.x,0,center.z)
	_waiting=on_demand
	_grid.region=Rect2i(-EXTENT,-EXTENT,WIDTH,WIDTH)
	_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_probe.collision_mask=1|4
	var shape:=SphereShape3D.new()
	shape.radius=0.57
	_probe.shape=shape

func _point(cell: Vector2i) -> Vector3:
	return _origin + Vector3(cell.x*CELL,0,cell.y*CELL)

func _cell(at:Vector3) -> Vector2i:
	var local := (at-_origin)/CELL
	return Vector2i(clampi(roundi(local.x),-EXTENT,EXTENT),clampi(roundi(local.z),-EXTENT,EXTENT))

func _test(space:PhysicsDirectSpaceState3D, cell:Vector2i) -> void:
	var at:=_point(cell)
	var shore:=at-Vector3(3.2,0,3.6)
	var edge:=Geography.shore_point(atan2(shore.z/30.9,shore.x/34.4),-0.85)
	_probe.transform.origin=at+Vector3.UP*0.83
	var outside:=shore.length_squared()>(edge-Vector3(3.2,0,3.6)).length_squared()
	_grid.set_point_solid(cell,outside or not space.intersect_shape(_probe,1).is_empty())

func refresh(center: Vector3) -> void:
	_pending = center
	_tracks.clear()

func scan(space:PhysicsDirectSpaceState3D) -> void:
	if _waiting: return
	if _pending.is_finite():
		var center := _cell(_pending)
		for y in range(-2,3):
			for x in range(-2,3):
				var cell := center+Vector2i(x,y)
				if _grid.is_in_boundsv(cell): _test(space,cell)
		_pending = Vector3.INF
		return
	# Spread the initial survey over many frames. Refresh moving freight
	# later at a lower rate. No scanning when the night is paused.
	var count := 14 if _checked<WIDTH*WIDTH else 3
	for i in count:
		var n:=_checked%(WIDTH*WIDTH)
		_test(space,Vector2i(n%WIDTH-EXTENT,n/WIDTH-EXTENT))
		_checked+=1

func _open(point:Vector3) -> Vector2i:
	var cell := _cell(point)
	if not _grid.is_point_solid(cell): return cell
	var best:=INF
	var out:=cell
	for x in range(-3,4):
		for z in range(-3,4):
			var other:=cell+Vector2i(x,z)
			if not _grid.is_in_boundsv(other) or _grid.is_point_solid(other): continue
			var distance:=_point(other).distance_squared_to(point)
			if distance<best:
				best=distance
				out=other
	return out

func spawn(at: Vector3,approach: Vector3) -> Vector3:
	if _checked<WIDTH*WIDTH: return at
	# Work outwards from the playable clearing. A passable cell beyond a
	# cliff or a closed gate may still be cut off from the entire fight.
	var start := _open(approach)
	var end := _cell(at)
	if _grid.is_point_solid(start): return at
	var path := _grid.get_id_path(start,end,true)
	if path.is_empty(): return at
	var landing := path[path.size()-1]
	if landing==end: return at
	return _point(landing)+Vector3.UP*.08

func waypoint(bear, goal:Vector3,delta:float) -> Vector3:
	if not _waiting and _checked<WIDTH*WIDTH: return goal
	var id:int=bear.id
	var at:Vector3=bear.global_position
	var distance:=at.distance_to(goal)
	if not _tracks.has(id):
		_tracks[id]={"best":distance,"delay":0.0,"timeout":0.0,"goal":goal,"path":[],"anchor":at,"held":0.0}
	var trace:Dictionary=_tracks[id]
	# Watch displacement independently of the quarry. A running target
	# can keep changing the goal while the hunter is pinned on one corner.
	if at.distance_squared_to(trace.anchor)>.046:
		trace.anchor=at
		trace.held=0.
	else:
		trace.held+=delta
	trace.timeout-=delta
	if trace.goal.distance_to(goal)>3.0 or trace.timeout<=0 or trace.held>.58:
		trace.path.clear()
	while not trace.path.is_empty() and at.distance_to(trace.path[0])<0.62:
		trace.path.pop_front()
	if not trace.path.is_empty():
		return trace.path[0]
	if distance<trace.best-0.48 or trace.goal.distance_to(goal)>3.0:
		trace.delay=0.0
		trace.goal=goal
		trace.best=distance
	trace.delay+=delta
	if trace.delay<1.08 and trace.held<.39: return goal
	if _waiting:
		# Keep short open flanks cheap when a cub pivots at a rail.
		if trace.held<.72 and trace.delay<1.37: return goal
		_waiting=false
		return goal
	trace.delay=0.0
	trace.held=0.
	trace.goal=goal
	trace.best=distance
	trace.timeout=3.85
	var start:=_open(at)
	var end:=_open(goal)
	if _grid.is_point_solid(start) or _grid.is_point_solid(end) or start==end: return goal
	var route:=_grid.get_id_path(start,end,true)
	for cell in route:
		var step:=_point(cell)
		if trace.path.is_empty() and at.distance_to(step)<0.57: continue
		trace.path.append(step)
	if trace.path.is_empty(): return goal
	recoveries+=1
	return trace.path[0]
