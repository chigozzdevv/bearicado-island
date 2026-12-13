extends Node3D
## A pair of embroidered pennants high above the entrances.
const SILK := preload("res://world/pennant.gdshader")

func _ready() -> void:
	name = "SeekerPennants"
	_raise(Vector3(-2.68,0,8.1),0.0)
	_raise(Vector3(9.3,0,4.72),PI*0.5)

func _raise(at: Vector3, angle: float) -> void:
	var pole := MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.034
	shaft.bottom_radius = 0.047
	shaft.height = 3.9
	shaft.radial_segments = 9
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#88674c")
	pole.mesh = shaft
	pole.material_override = wood
	pole.position = at + Vector3.UP*1.95
	pole.rotation.y = angle
	add_child(pole)
	var panel := MeshInstance3D.new()
	var silk := QuadMesh.new()
	silk.size = Vector2(1.04,0.69)
	silk.subdivide_width = 22
	silk.subdivide_depth = 5
	panel.mesh = silk
	var fabric := ShaderMaterial.new()
	fabric.shader = SILK
	fabric.set_shader_parameter("phase",angle)
	panel.material_override = fabric
	panel.position = Vector3(0.53,1.52,0)
	pole.add_child(panel)
