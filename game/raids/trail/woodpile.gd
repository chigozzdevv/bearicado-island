extends RefCounted
## Both stacks draw from the same supply you see in the racks.
const Batch := preload("res://world/scenery/batch.gd")
const Mill := preload("res://world/scenery/mill.gd")
const Watchfire := preload("res://world/scenery/watchfire.gd")
const HANDLE := Vector3(0,.176,0)
const SIZE := 6
const HEIGHT := 1.128
var _racks: Array[MultiMeshInstance3D] = []
var _lift: MeshInstance3D
var _ash: MeshInstance3D
var _elapsed := 0.
var _side := 0


func build(field: Node3D, winter, piles: Array) -> void:
	_lift = Batch.mount(field,winter._materials,"BirchBundle",Mill.kindling)
	_ash = Batch.mount(field,winter._materials,"BirchBundle",Mill.kindling)
	_lift.hide()
	_ash.hide()
	for pos: Vector3 in piles:
		var frame := Batch.mount(field,winter._materials,"WoodCrib",Watchfire.crib)
		frame.position = pos
		var body: StaticBody3D = winter._solid(field,pos+Vector3.UP*.481,Vector3(.906,.996,.966))
		body.set_meta(&"rack",true)
		var stack := MultiMesh.new()
		stack.transform_format = MultiMesh.TRANSFORM_3D
		stack.mesh = _lift.mesh
		stack.instance_count = SIZE
		stack.visible_instance_count = SIZE
		for i in SIZE:
			stack.set_instance_transform(i,_slot(i))
		var rack := MultiMeshInstance3D.new()
		rack.name = "SplitBirch"
		rack.multimesh = stack
		rack.material_override = _lift.material_override
		frame.add_child(rack)
		_racks.append(rack)


static func _slot(i: int) -> Transform3D:
	var centre := Vector3(.012*cos(i*2.7),.503+.294*(i/2),-.161 if i%2==0 else .161)
	return Transform3D(Basis(Vector3.UP,.071*sin(i*4.3)),centre)


func remaining(side: int) -> int:
	return _racks[side].multimesh.visible_instance_count


func empty() -> bool:
	return remaining(0)+remaining(1)==0


func _top() -> Transform3D:
	var rack := _racks[_side]
	return rack.global_transform * _slot(remaining(_side)-1)


func handle() -> Vector3:
	return Vector3.INF if empty() else _top()*HANDLE


func choose(feet: Vector3) -> Vector3:
	# Leave the marker in place during a fight, but accept either rack.
	var other := 1-_side
	if remaining(other)>0 and (remaining(_side)==0 or feet.distance_to(_racks[other].global_position)<3.15):
		_side = other
	return _racks[_side].global_position


func lift(haul) -> void:
	_lift.global_transform = _top()
	_lift.show()
	_racks[_side].multimesh.visible_instance_count -= 1
	haul.take(_lift,HANDLE,Vector3(-.337,-.133,-.65),Basis(Vector3.UP,-1.34),.75)


func drop() -> Vector3:
	var spent := _ash
	_ash = _lift
	_lift = spent
	_lift.hide()
	_elapsed = 0.
	# Propose the fuller pile. The player can still use the closer one.
	if remaining(1-_side)>remaining(_side): _side = 1-_side
	return _racks[_side].global_position


func burn(delta: float, base: Vector3) -> void:
	if not _ash.visible: return
	_elapsed += delta
	var heat := smoothstep(.31,6.45,_elapsed)
	_ash.scale = Vector3.ONE*(1.-heat*.54)
	_ash.position.y = base.y+HEIGHT-.162*heat
	if _elapsed>=6.45: _ash.hide()
