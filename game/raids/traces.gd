extends Node3D
## Transient effects in world space. The raid owns their clock and clear/reset points.

const TRACKS := 80
const PRINT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
float pad(vec2 uv, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(0.72, 1.0, length((uv - center) / radius));
}
void fragment() {
	float impression = pad(UV, vec2(0.50, 0.60), vec2(0.38, 0.28));
	for (int i = 0; i < 5; i++) {
		float f = float(i) - 2.0;
		impression = max(impression, pad(UV, vec2(0.50 + f * 0.157, 0.25 + f*f*0.024), vec2(0.079, 0.116)));
	}
	ALBEDO = vec3(0.18,0.22,0.25);
	ALPHA = impression * 0.32;
}
"""

var _prints: MultiMesh
var _count := 0
var _last := Vector3.ZERO
var _has_origin := false
var _pulse := 0.0
var _light := SpotLight3D.new()
var _glow := OmniLight3D.new()

func _ready() -> void:
	var shader := Shader.new()
	shader.code = PRINT_SHADER
	var imprint := ShaderMaterial.new()
	imprint.shader = shader
	var sole := PlaneMesh.new()
	sole.size = Vector2(0.29, 0.36)
	sole.material = imprint
	_prints = MultiMesh.new()
	_prints.transform_format = MultiMesh.TRANSFORM_3D
	_prints.mesh = sole
	_prints.instance_count = TRACKS
	_prints.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = _prints
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	_light.light_color = Color("#6ae5e1")
	_light.spot_range = 20
	_light.spot_attenuation = 0.6
	_light.spot_angle = 28
	_light.spot_angle_attenuation = 1.25
	add_child(_light)
	_glow.light_color = Color("#83e9f1")
	_glow.omni_range = 4.2
	add_child(_glow)
	reset()


func reset() -> void:
	_count = 0
	_has_origin = false
	_prints.visible_instance_count = 0
	_pulse = 0
	_light.hide()
	_glow.hide()


func flash(origin: Vector3, target: Vector3) -> void:
	_light.global_position = origin
	_light.look_at(target)
	_glow.global_position = origin
	_pulse = 0.58
	_light.light_energy = 7.5
	_glow.light_energy = 2.6
	_light.show()
	_glow.show()


func advance(delta: float, bear: Node3D, phase: String, river: bool) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0, _pulse - delta)
		var intensity := smoothstep(0.0, 0.32, _pulse)
		_light.light_energy = intensity * 7.5
		_glow.light_energy = intensity * 2.6
		_light.visible = _pulse > 0
		_glow.visible = _pulse > 0
	if not bear.visible or phase not in ["approach", "duel", "charge", "retreat", "breakaway"]:
		_has_origin = false
		return
	var at := bear.global_position
	if not _has_origin:
		_has_origin = true
		_last = at
		return
	var movement := at - _last
	var stride := 0.89 if phase == "charge" else 0.62
	if movement.length_squared() < stride * stride:
		return
	var direction := movement.normalized()
	var side := -1.0 if _count % 2 == 0 else 1.0
	var width := 0.24 if _count % 4 < 2 else 0.31
	var print_at := at + Vector3(-direction.z, 0, direction.x) * width * side
	print_at.y = 0.052 if river and print_at.x > 13.15 and print_at.x < 22.1 else 0.019
	if river and print_at.x >= 13.13 and print_at.x <= 22.0 and absf(print_at.z - 2.03) < 1.10:
		print_at.y = 0.176
	var basis := Basis(Vector3.UP, atan2(-direction.x, -direction.z) + 0.10 * side)
	_prints.set_instance_transform(_count % TRACKS, Transform3D(basis, print_at))
	_count += 1
	_prints.visible_instance_count = mini(TRACKS, _count)
	_last = at
