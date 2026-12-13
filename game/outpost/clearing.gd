extends RefCounted
## Wind-scoured boulders and snow-loaded birches frame the two sides of the south watch.
## Snow caps follow the same ridge points as the granite they rest on.
var _rock := SurfaceTool.new()
var _snow := SurfaceTool.new()
var _bark := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()


func build(parent: Node3D, stone: Material, snow: Material) -> void:
	_rng.seed = 270381
	for surface in [_rock, _snow, _bark]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for site in [Vector4(-5.9, 18.8, 1.32, 1.02), Vector4(-6.66, 18.27, 0.78, 0.53),
		Vector4(-5.34, 19.63, 0.60, 0.41), Vector4(-7.15, 21.2, 0.83, 0.55),
		Vector4(10.81, 22.61, 1.11, 0.83), Vector4(11.44, 23.08, 0.62, 0.48),
		Vector4(10.17, 22.19, 0.45, 0.29), Vector4(6.41, 15.55, 0.48, 0.35)]:
		_boulder(parent, Vector3(site.x, 0.0, site.y), site.z, site.w)
	for site in [Vector3(-8.50, 4.50, 23.02), Vector3(-8.93, 3.40, 22.68),
		Vector3(-8.23, 2.75, 23.63), Vector3(10.41, 3.78, 24.78)]:
		_birch(parent, Vector3(site.x, 0, site.z), site.y)
	_finish(parent, _rock,"Granite", stone)
	_finish(parent, _snow,"WindSlabs", snow)
	var birch := StandardMaterial3D.new()
	birch.vertex_color_use_as_albedo = true
	birch.vertex_color_is_srgb = true
	birch.roughness = 0.91
	_finish(parent, _bark,"SilverBirch", birch)


func _boulder(parent: Node3D, at: Vector3, width: float, height: float) -> void:
	const SIDES := 10
	var ring: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var cap := PackedVector3Array()
	var yaw := _rng.randf_range(0.0, TAU)
	var top := at + Vector3(0.14 * width, height, -0.10 * width)
	for i in SIDES:
		var angle := TAU * i / SIDES + yaw + _rng.randf_range(-0.095, 0.095)
		var dir := Vector3(cos(angle), 0, sin(angle) * 0.78) * width * _rng.randf_range(0.85, 1.03)
		ring[0].append(at + dir * 0.85 + Vector3.DOWN * 0.06)
		ring[1].append(at + dir + Vector3.UP * height * _rng.randf_range(0.24, 0.49))
		ring[2].append(top + dir * _rng.randf_range(0.44, 0.68) - Vector3.UP * height * _rng.randf_range(0.14, 0.30))
		cap.append(ring[2][i].lerp(ring[1][i], _rng.randf_range(0.13, 0.36)) + Vector3.UP * 0.018)
	for i in SIDES:
		var n := (i + 1) % SIDES
		for k in 2:
			_tri(_rock, ring[k][i], ring[k][n], ring[k + 1][i])
			_tri(_rock, ring[k][n], ring[k + 1][n], ring[k + 1][i])
		_tri(_rock, ring[2][i], ring[2][n], top)
		var lip := Vector3.UP * 0.058
		_tri(_snow, cap[i], cap[n], cap[i] + lip)
		_tri(_snow, cap[n], cap[n] + lip, cap[i] + lip)
		var inner := ring[2][i] + Vector3.UP * 0.085
		var next_inner := ring[2][n] + Vector3.UP * 0.085
		_tri(_snow, cap[i] + lip, cap[n] + lip, inner)
		_tri(_snow, cap[n] + lip, next_inner, inner)
		_tri(_snow, inner, next_inner, top + Vector3.UP * 0.12)
	var outline := PackedVector3Array()
	for level in ring:
		outline.append_array(level)
	outline.append(top + Vector3.UP * 0.09)
	var hull := ConvexPolygonShape3D.new()
	hull.points = outline
	_shape(parent, hull)


func _birch(parent: Node3D, foot: Vector3, height: float) -> void:
	var bend := Vector3(_rng.randf_range(-0.15, 0.28), 0, _rng.randf_range(-0.20, 0.18))
	var middle := foot + Vector3.UP * height * 0.52 + bend * 0.32
	var crown := foot + Vector3.UP * height + bend
	var bark := Color("#a9aaa0")
	_limb(foot, middle, height * 0.030, height * 0.019, bark)
	_limb(middle, crown, height * 0.019, 0.016, bark.lightened(0.13))
	for i in 12:
		var t := _rng.randf_range(0.29, 0.92)
		var base := foot.lerp(middle, t / 0.52) if t < 0.52 else middle.lerp(crown, (t - 0.52) / 0.48)
		var angle := float(i) * 2.40 + _rng.randf_range(-0.34, 0.34)
		var dir := Vector3(cos(angle), 0, sin(angle)) * height * (0.23 - t * 0.15)
		var fork := base + dir * 0.69 + Vector3.UP * height * 0.11
		var tip := fork + dir * 0.46 + Vector3.UP * height * 0.13
		_limb(base, fork, lerpf(0.041, 0.017, t), 0.019, bark.darkened(0.18))
		_limb(fork, tip, 0.018, 0.005, Color("#796f61"))
		var fork2 := fork + dir.rotated(Vector3.UP, 0.68) * 0.6 + Vector3.UP * height * 0.07
		_limb(fork, fork2, 0.014, 0.004, Color("#716657"))
	for j in 14:
		var t := _rng.randf_range(0.04, 0.82)
		var bark_at := foot.lerp(middle, t / 0.52) if t < 0.52 else middle.lerp(crown, (t - 0.52) / 0.48)
		var a := _rng.randf_range(0, TAU)
		var span := _rng.randf_range(0.53, 1.73)
		var radius := height * lerpf(0.031, 0.005, t)
		var mark := Color("#524f48")
		for k in 3:
			var dir1 := Vector3(cos(a + span * k / 3.0), 0, sin(a + span * k / 3.0))
			var dir2 := Vector3(cos(a + span * (k + 1) / 3.0), 0, sin(a + span * (k + 1) / 3.0))
			var p := bark_at + dir1 * radius
			var q := bark_at + dir2 * radius
			_tri(_bark, p, q, p + Vector3.UP * 0.022, mark)
			_tri(_bark, q, q + Vector3.UP * 0.018, p + Vector3.UP * 0.022, mark)
	var trunk := CylinderShape3D.new()
	trunk.height = height * 0.62
	trunk.radius = height * 0.029
	_shape(parent, trunk, foot + Vector3.UP * trunk.height * 0.5)


func _limb(a: Vector3, b: Vector3, wide: float, narrow: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for k in 7:
		var d := u * cos(TAU * k / 7.0) + v * sin(TAU * k / 7.0)
		var e := u * cos(TAU * (k + 1) / 7.0) + v * sin(TAU * (k + 1) / 7.0)
		_tri(_bark, a + e * wide, a + d * wide, b + d * narrow, tint)
		_tri(_bark, b + d * narrow, b + e * narrow, a + e * wide, tint)


func _tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint := Color.WHITE) -> void:
	for point in [a, b, c]:
		surface.set_color(tint)
		surface.add_vertex(point)


func _finish(parent: Node3D, surface: SurfaceTool, label: String, material: Material) -> void:
	surface.generate_normals()
	surface.index()
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = surface.commit()
	model.material_override = material
	parent.add_child(model)


func _shape(parent: Node3D, resource: Shape3D, at := Vector3.ZERO) -> void:
	var collision := CollisionShape3D.new()
	collision.position = at
	collision.shape = resource
	parent.add_child(collision)
