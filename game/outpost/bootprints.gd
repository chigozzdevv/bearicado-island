extends MultiMeshInstance3D
## A fixed-size batch for the whole crew. Sample where a sole actually plants
## instead of leaving a chain of evenly spaced dots behind the actor's centre.
const LIMIT := 128
const TREAD := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float toe = length((p - vec2(0.0,-0.32)) / vec2(0.76, 0.58));
	float heel = length((p - vec2(0.0,0.54)) / vec2(0.64,0.33));
	float d = min(toe, heel);
	float ridge = smoothstep(0.55,0.95,d);
	float tread = smoothstep(0.4,0.85,sin((p.y + 0.16*abs(p.x))*33.0));
	ALBEDO = mix(vec3(0.066,0.096,0.134), vec3(0.48,0.57,0.67), ridge*0.68);
	ALPHA = (0.26 - 0.08*tread) * (1.0-smoothstep(0.78,1.0,d));
}
"""
var steps := 0

func _ready() -> void:
	var shape := PlaneMesh.new()
	shape.size = Vector2(0.207, 0.367)
	var mark := ShaderMaterial.new()
	mark.shader = Shader.new()
	mark.shader.code = TREAD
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
