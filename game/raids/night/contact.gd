extends Node3D
## Short surface reactions, positioned by the same cover mask as the pack.
const POOL := 3
var _bursts: Array[CPUParticles3D] = []
var _cursor := 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	for i in POOL:
		var burst := CPUParticles3D.new()
		burst.emitting = false
		burst.one_shot = true
		burst.explosiveness = 0.93
		burst.amount = 15
		burst.lifetime = 0.36
		burst.gravity = Vector3.DOWN * 12.5
		burst.spread = 52.0
		burst.initial_velocity_min = 0.9
		burst.initial_velocity_max = 3.3
		burst.angular_velocity_min = -600
		burst.angular_velocity_max = 600
		burst.scale_amount_min = 0.55
		burst.scale_amount_max = 1.4
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var chip := BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 1.0
		chip.material = mat
		burst.mesh = chip
		add_child(burst)
		_bursts.append(burst)

func scatter(origin: Vector3, forward: Vector3, cue: Callable) -> void:
	if _bursts.is_empty(): return
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + forward * 45.0, 1 | 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider is not StaticBody3D: return
	var at: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var boards: bool = hit.collider.has_meta("night_post") or hit.collider.get_meta("footing","") == "boards"
	var burst := _bursts[_cursor]
	_cursor = (_cursor + 1) % POOL
	burst.global_position = at + normal * 0.035
	burst.direction = (normal + Vector3.UP * 0.5).normalized()
	var chip := burst.mesh as BoxMesh
	if boards:
		chip.size = Vector3(0.019,0.017,0.079)
		burst.color = Color("#cd995f")
		cue.call("gate", at, -16, 1.29)
	else:
		chip.size = Vector3(0.032,0.026,0.035)
		burst.color = Color("#dceaf2") if normal.y > 0.7 else Color("#958b80")
		cue.call("snow", at, -12, 1.14)
	burst.restart()
	burst.emitting = true
