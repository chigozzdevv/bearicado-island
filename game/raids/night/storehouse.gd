extends Node3D

const CENTER := Vector3(4.65, 0.02, 4.85)
const Dressings := preload("res://world/scenery/dressings.gd")
const ENTRY := CENTER + Vector3(0, 0, 1.22)
const BOARD_HP := [90, 70, 57, 44, 34, 30, 21, 14, 8, 0]
var integrity := 100
var debris_count := 0
var _pieces: Array[MeshInstance3D] = []
var _roof: Array[MeshInstance3D] = []
var _walls: StaticBody3D
var _tag: Label3D
var _sign: MeshInstance3D
var _whole: MeshInstance3D
var shelf: Node3D

func build(materials: Dictionary) -> void:
	position = CENTER
	_walls = StaticBody3D.new()
	var footprint := BoxShape3D.new()
	footprint.size = Vector3(2.74, 1.82, 2.11)
	var collider := CollisionShape3D.new()
	collider.shape = footprint
	collider.position.y = 0.95
	_walls.add_child(collider)
	add_child(_walls)
	_box(Vector3(0, 0.10, 0), Vector3(2.88, 0.19, 2.24), materials.stone)
	_box(Vector3(0, 0.28, -0.97), Vector3(2.60, 0.28, 0.24), materials.dark)
	for z: float in [-1.03, 1.03]:
		for x: float in [-1.26, 1.26]:
			_pieces.append(_box(Vector3(x, 0.97, z), Vector3(0.19, 1.91, 0.20), materials.log))
	for x: float in [-1.27, 1.27]:
		_box(Vector3(x, 0.95, 0), Vector3(0.12, 1.73, 1.94), materials.wood)
	_box(Vector3(0, 0.96, -1.01), Vector3(2.50, 1.77, 0.13), materials.dark)
	for i in range(6):
		var plank := _box(Vector3((i - 2.5) * 0.41, 1.01, 1.07), Vector3(0.39, 1.65, 0.13), materials.pale if i in [1, 2, 3] else materials.wood)
		_pieces.insert(i, plank)
	for side: float in [-1.0, 1.0]:
		var pitch := _box(Vector3(side * 0.72, 2.05, 0), Vector3(1.70, 0.16, 2.62), materials.slate)
		pitch.rotation.z = -side * 0.29
		_roof.append(pitch)
		var snow := _box(Vector3(side * 0.70, 2.16, -0.08), Vector3(1.52, 0.10, 2.35), materials.snow)
		snow.rotation.z = pitch.rotation.z
		_roof.append(snow)
	for x: float in [-0.72, 0.54]:
		for level: float in [0.0, 0.39]:
			_box(Vector3(x, 0.39 + level, 0.10 + level), Vector3(0.55, 0.37, 0.54), materials.cut)
	_sign = _box(Vector3(0, 1.91, 1.13), Vector3(2.63, 0.24, 0.17), materials.dark)
	_tag = Label3D.new()
	_tag.text = "STOREHOUSE"
	_tag.position = Vector3(0, 0.01, 0.10)
	_tag.font_size = 44
	_tag.pixel_size = 0.004
	_tag.outline_size = 6
	_tag.modulate = Color("#ffe2a5")
	_sign.add_child(_tag)
	if materials.has("scenery"):
		shelf = Dressings.mount(self,materials)
		var ledge := CollisionShape3D.new()
		ledge.shape = BoxShape3D.new()
		ledge.shape.size = Vector3(.336,.364,1.065)
		ledge.position = shelf.position + Vector3(0,-.182,.146)
		_walls.add_child(ledge)
	if materials.has("facade"):
		_whole = preload("res://outpost/mobile_scenery.gd").fittings(self,materials,"fixed/storehouse")

func damage_to(health: int) -> void:
	if _whole and _whole.visible and health <= BOARD_HP[0]:
		_whole.hide()
		for board: Node in get_children():
			if board is MeshInstance3D and board.mesh is BoxMesh: board.show()
	var previous := integrity
	integrity = health
	for i in BOARD_HP.size():
		if health <= BOARD_HP[i] and previous > BOARD_HP[i]:
			var kick := Vector3((i % 3 - 1) * 0.86, 0.52 + (i % 2) * 0.37, -1.8 + (i % 4) * 0.85)
			_release(_pieces[i], kick, i)
	_tag.text = "STOREHOUSE   %d%%" % health if health > 0 else "STOREHOUSE LOST"
	if health == 0 and previous > 0:
		if shelf: shelf.hide()
		_walls.set_deferred("collision_layer", 0)
		_release(_sign, Vector3(0.3, 0.3, 0.9), 9)
		for i in _roof.size():
			_release(_roof[i], Vector3(-0.72 if i < 2 else 0.72, 0.0, 0.46), i + 6)
		for part: Node in get_children():
			if part is MeshInstance3D and part.mesh is BoxMesh and part.position.y > 0.80 and absf(part.position.x) > 1.0:
				part.hide()

func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at
	add_child(part)
	return part

func _release(part: MeshInstance3D, kick: Vector3, index: int) -> void:
	var piece := RigidBody3D.new()
	piece.collision_layer = 0
	piece.collision_mask = 1
	piece.linear_damp = 1.15
	piece.angular_damp = 1.8
	piece.continuous_cd = true
	var bounds := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = part.mesh.size
	bounds.shape = box
	piece.add_child(bounds)
	var wood := MeshInstance3D.new()
	wood.mesh = part.mesh
	piece.add_child(wood)
	add_child(piece)
	piece.global_transform = part.global_transform
	piece.linear_velocity = kick
	piece.angular_velocity = Vector3(1.9 + (index % 3) * 0.5, -0.88 + index * 0.21, 1.5)
	part.hide()
	debris_count += 1
