extends MultiMeshInstance3D
## Low powder skims over the snow upwind of the camera. The flakes high in
## the air use the same wind direction as these thin, ground-hugging gusts.

func _ready() -> void:
	name = "DriftingSnow"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var patch := QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://outpost/spindrift.gdshader")
	material.set_shader_parameter("powder",preload("res://assets/textures/snow.jpg"))
	patch.material = material
	material_override = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = 14 if OS.has_feature("mobile") else 36
	batch.mesh = patch
	var rng := RandomNumberGenerator.new()
	rng.seed = 203
	for i in batch.instance_count:
		var at := Vector3(rng.randf_range(-17,17),.17,rng.randf_range(-17,17))
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	batch.custom_aabb = AABB(Vector3(-26,-2,-26),Vector3(52,6,52))
	multimesh = batch
	hide()

func set_wind(weight:float) -> void:
	visible = weight>.19
	if visible: material_override.set_shader_parameter("density",weight)

func follow(eye:Vector3) -> void:
	# Recenter only on whole field widths in the shader. Turning the
	# camera must never tow the drifts over the ground.
	position = Vector3(eye.x,0,eye.z)
