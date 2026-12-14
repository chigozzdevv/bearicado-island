extends MultiMeshInstance3D
## A fixed-size batch for the whole crew. Sample where a sole actually plants
## instead of leaving a chain of evenly spaced dots behind the actor's centre.
const LIMIT := 128
const TRACKS := preload("res://raids/night/pack/frost.gdshader")
var steps := 0

func _ready() -> void:
	var shape := PlaneMesh.new()
	shape.size = Vector2(0.207, 0.367)
	var mark := ShaderMaterial.new()
	mark.shader = TRACKS
	mark.set_shader_parameter("boots",true)
	shape.material = mark
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = shape
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0

func plant(actor: Node3D, foot: int) -> void:
	var boot: Node3D = actor._boots[foot]
	var at := to_local(actor.footfall(foot))
	var forward := global_basis.inverse() * boot.global_basis.z
	at.y += 0.010
	stamp(at, atan2(forward.x, forward.z))

func stamp(at: Vector3, yaw: float) -> void:
	multimesh.set_instance_transform(steps%LIMIT, Transform3D(Basis(Vector3.UP,yaw),at))
	steps += 1
	multimesh.visible_instance_count = mini(steps,LIMIT)
