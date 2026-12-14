extends RefCounted
## Only active over uneven ground. The two ends of the torso follow
## the ground more slowly than a planted paw climbing the same step.
const STEP := preload("res://world/footing.gd").STEP
var active := 0.
var rise := 0.
var tilt := 0.
var _heights := Vector4.INF
var _rate := .0
var _support := Vector2.INF
var _cast := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
var _body := Transform3D.IDENTITY
var _size := 1.

func _init() -> void:
	_cast.collision_mask = 1 | STEP

func tracking() -> bool:
	return _support.is_finite()

func reset() -> void:
	active = 0.
	rise = 0.
	tilt = 0.
	_heights = Vector4.INF
	_support = Vector2.INF
	_space = null

func _height(at: Vector3) -> float:
	var point := _body*Vector3(at.x,0.,at.z)
	_cast.from = point+Vector3.UP*.68
	_cast.to = point-Vector3.UP*.46
	var ground := _space.intersect_ray(_cast)
	if ground.is_empty() or ground.normal.y < .55: return _body.origin.y
	return ground.position.y+.018

func support(body: Node3D, size: float, delta: float) -> void:
	_space = body.get_world_3d().direct_space_state
	_body = body.global_transform
	_size = size
	_rate = delta*maxf(5.46,5.9*size)
	var surface := Vector2(minf(_heights.x,_heights.y),minf(_heights.z,_heights.w))
	if not surface.is_finite():
		var front := minf(_height(Vector3(-.41,0,-.47)),_height(Vector3(.41,0,-.47)))
		var rear := minf(_height(Vector3(-.285,0,.91)),_height(Vector3(.285,0,.91)))
		surface = Vector2(front,rear)
	if not _support.is_finite(): _support=surface
	_support = _support.lerp(surface,1.-exp(-delta*32.))
	var grade := (_support.x-_support.y)/size
	rise = (_support.y-_body.origin.y)/size+.13*grade-.045*minf(1.,absf(grade)*10.)
	tilt = clampf(grade*.685,-.25,.25)

func offset(at: Vector3, index: int) -> float:
	var ground := _height(at-Vector3.BACK*.1)
	if is_finite(_heights[index]):
		ground = move_toward(_heights[index],ground,_rate)
	_heights[index] = ground
	return (ground-_body.origin.y)/_size
