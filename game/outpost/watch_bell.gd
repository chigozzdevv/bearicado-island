extends Node3D
## Cast bronze bell and its weathered timber stand. The lip and hollow mouth share a lathed mesh.

const Sculpt := preload("res://characters/visuals/mesh.gd")
var bell: Node3D
var cord := Node3D.new()
const KNOT := Vector3(-0.04,-0.325,0.03)

func _ready() -> void:
	var metal := Color("#97754c")
	var support := Sculpt.new()
	var frame := StaticBody3D.new()
	frame.name = "BellStand"
	add_child(frame)
	for side in [-1.0, 1.0]:
		var shaft := BoxShape3D.new()
		shaft.size = Vector3(0.15, 2.32, 0.17)
		var upright := CollisionShape3D.new()
		upright.position = Vector3(side * 0.43, 1.16, 0)
		upright.shape = shaft
		frame.add_child(upright)
		support.box(self, Vector3(side * 0.43, 1.16, 0), Vector3(0.13, 2.32, 0.15), Color("#6c5141"))
		support.box(self, Vector3(side * 0.43, 0.18, 0), Vector3(0.24, 0.36, 0.26), Color("#78776f"))
		support.taper(self, Vector3(side * 0.43, 1.85, 0), Vector3(side * 0.12, 2.27, 0), 0.042, 0.048, Color("#735a46"), 6)
	support.box(self, Vector3(0, 2.26, 0), Vector3(1.10, 0.17, 0.22), Color("#624b3d"))
	support.box(self, Vector3(0, 2.355, 0), Vector3(1.12, 0.045, 0.24), Color("#e3e7e3"))
	bell = Sculpt.joint(self, Vector3(0, 2.17, 0), "Yoke")
	support.taper(bell, Vector3(0, 0.0, 0), Vector3(0, -0.13, 0), 0.032, 0.044, metal)
	_cast_bronze()
	support.taper(bell, Vector3(0,-0.17,0), Vector3(0,-0.49,0), 0.012, 0.014, Color("#50483e"))
	support.oval(bell, Vector3(0,-0.49,0), Vector3(0.062,0.059,0.062), metal)
	bell.add_child(cord)
	cord.position = Vector3(0,-0.51,0)
	support.strand(cord, [Vector3.ZERO,Vector3(-0.046,-0.17,0.02),Vector3(-0.04,-0.42,0.03)],0.014,Color("#ab926e"))
	support.oval(cord,KNOT+Vector3.DOWN*0.066,Vector3(0.056,0.055,0.056),Color("#c7904b"))
	support.bake()


func _cast_bronze() -> void:
	var profile := PackedVector2Array([Vector2(0.058, -0.107), Vector2(0.107, -0.143),
		Vector2(0.127, -0.176), Vector2(0.130, -0.189), Vector2(0.143, -0.265),
		Vector2(0.151, -0.324), Vector2(0.176, -0.386), Vector2(0.220, -0.434),
		Vector2(0.237, -0.450), Vector2(0.238, -0.464), Vector2(0.221, -0.475),
		Vector2(0.196, -0.450), Vector2(0.152, -0.380), Vector2(0.124, -0.301),
		Vector2(0.106, -0.208), Vector2(0.071, -0.167)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 40
	for row in profile.size():
		var section := profile[row]
		var slope := profile[mini(row + 1, profile.size() - 1)] - profile[maxi(row - 1, 0)]
		for side in SIDES:
			var angle := TAU * side / SIDES
			var radial := Vector3(cos(angle), 0, sin(angle))
			surface.set_normal((radial * -slope.y + Vector3.UP * slope.x).normalized())
			surface.add_vertex(radial * section.x + Vector3.UP * section.y)
	for row in profile.size() - 1:
		for side in SIDES:
			var a := row * SIDES + side
			var b := row * SIDES + (side + 1) % SIDES
			for i in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				surface.add_index(i)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("#aa8249")
	bronze.metallic = 0.70
	bronze.roughness = 0.45
	bronze.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(bronze)
	var shell := MeshInstance3D.new()
	shell.mesh = surface.commit()
	bell.add_child(shell)


func tug(amount: float) -> Vector3:
	cord.scale.y = 1.0+amount*0.16
	cord.rotation.x = -0.31*amount
	bell.rotation.z += 0.18*amount
	return cord.to_global(KNOT)

func set_swing(angle: float) -> void:
	bell.rotation.z = angle


static func supply_tin() -> Node3D:
	var tin := Node3D.new()
	tin.name = "DressingTin"
	var sculpt := Sculpt.new()
	var enamel := Color("#566a55")
	sculpt.box(tin, Vector3.ZERO, Vector3(0.225, 0.127, 0.100), enamel)
	sculpt.box(tin, Vector3(0, 0.067, 0), Vector3(0.232, 0.019, 0.107), Color("#858e76"))
	for side in [-1.0, 1.0]:
		for x: float in [-0.083,0.083]:
			sculpt.box(tin, Vector3(x, 0.027, side * 0.055), Vector3(0.018, 0.050, 0.010), Color("#b59b72"))
		sculpt.box(tin, Vector3(0, 0.002, side * 0.052), Vector3(0.079, 0.019, 0.005), Color("#e4dbba"), Vector3(0, 0, 0.43))
		sculpt.box(tin, Vector3(0, 0.002, side * 0.053), Vector3(0.077, 0.019, 0.005), Color("#e4dbba"), Vector3(0, 0, -0.43))
	sculpt.strand(tin, [Vector3(-0.046, 0.076, 0), Vector3(-0.040, 0.117, 0), Vector3(0.040, 0.117, 0), Vector3(0.046, 0.076, 0)], 0.006, Color("#534b40"))
	sculpt.bake()
	return tin
