extends RefCounted

static func breath(parent: Node3D) -> CPUParticles3D:
	var mist := CPUParticles3D.new()
	mist.position = Vector3(0,0.038,-0.116)
	mist.emitting = false
	mist.one_shot = true
	mist.explosiveness = 0.72
	mist.amount = 9
	mist.local_coords = false
	mist.lifetime = 0.98
	mist.gravity = Vector3(0.09,0.27,0)
	mist.direction = Vector3(0,-0.1,-1)
	mist.spread = 19
	mist.initial_velocity_min = 0.21
	mist.initial_velocity_max = 0.45
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1,1,1,0.0), Color.WHITE, Color(1,1,1,0)])
	fade.offsets = PackedFloat32Array([0.0,0.21,1.0])
	mist.color_ramp = fade
	var swell := Curve.new()
	swell.add_point(Vector2(0,0.22))
	swell.add_point(Vector2(1,1))
	mist.scale_amount_curve = swell
	var quad := QuadMesh.new()
	quad.size = Vector2(0.37,0.25)
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://assets/materials/vapour.gdshader")
	quad.material = ice
	mist.mesh = quad
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mist)
	return mist
