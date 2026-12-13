extends RefCounted

# The imported faces have their own blink. Add a second expression without editing
# the shared resource or changing its original texture, eyelashes or normals.
static func speaking_mesh(face: MeshInstance3D) -> void:
	var original := face.mesh as ArrayMesh
	if original == null or original.get_blend_shape_count() != 1: return
	var arrays := original.surface_get_arrays(0)
	var shapes := original.surface_get_blend_shape_arrays(0)
	var speak: Array = shapes[0].duplicate(true)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var output := PackedVector3Array()
	output.resize(points.size())
	var relative := original.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	for i in points.size():
		var p := points[i]
		var bottom := (1.0 - smoothstep(0.015,0.052,p.y)) * smoothstep(0.015,0.09,-p.z)
		var lips := exp(-pow(p.x/0.031,2) - pow((p.y-0.044)/0.014,2)) * smoothstep(0.065,0.089,-p.z)
		var shift := Vector3(0,-0.0065*bottom+0.001*lips,0.0017*bottom-0.0025*lips)
		output[i] = shift if relative else p+shift
	speak[Mesh.ARRAY_VERTEX] = output
	for channel in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
		if speak[channel] != null:
			if relative: speak[channel] = shapes[0][channel].duplicate()
			else: speak[channel] = arrays[channel]
	shapes.append(speak)
	var animated := ArrayMesh.new()
	animated.blend_shape_mode = original.blend_shape_mode
	animated.add_blend_shape("Blink")
	animated.add_blend_shape("Speak")
	animated.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	animated.surface_set_material(0,original.surface_get_material(0))
	face.mesh = animated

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
	ice.shader = preload("res://characters/visuals/breath.gdshader")
	quad.material = ice
	mist.mesh = quad
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mist)
	return mist
