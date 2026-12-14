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
	birch.albedo_texture = preload("res://assets/textures/birch.png")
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
	var bark := Color("#d0cfc6")
	for root in 5:
		var low := TAU*root*.2+.2*height
		var buttress := Vector3(cos(low),0,sin(low))*.33
		_limb(foot+buttress-Vector3.UP*.105,foot+Vector3.UP*.156,.036,.063,Color("#625b4d"))
	_drift(foot, Vector3(.431,.142,.625))
	_limb(foot, middle, height * 0.030, height * 0.019, bark)
	_limb(middle, crown, height * 0.019, 0.016, bark.lightened(0.13))
	for i in 12:
		var t := _rng.randf_range(0.36, 0.96)
		var base := foot.lerp(middle, t / 0.52) if t < 0.52 else middle.lerp(crown, (t - 0.52) / 0.48)
		var angle := float(i) * 2.40 + _rng.randf_range(-0.34, 0.34)
		var dir := Vector3(cos(angle), 0, sin(angle)) * height * (0.23 - t * 0.15)
		var fork := base + dir * _rng.randf_range(.43,.88) + Vector3.UP * height * _rng.randf_range(.036,.122)
		var tip := fork + dir * 0.46 + Vector3.UP * height * 0.13
		_limb(base, fork, lerpf(0.041, 0.017, t), 0.019, bark.darkened(0.18))
		_limb(fork, tip, 0.018, 0.005, Color("#796f61"))
		var fork2 := fork + dir.rotated(Vector3.UP, 0.68) * 0.6 + Vector3.UP * height * 0.07
		_limb(fork, fork2, 0.014, 0.004, Color("#716657"))
		if i%2==0:
			_limb(fork2, fork2+dir.rotated(Vector3.UP,.27)*.34+Vector3.UP*.12,.008,.002,Color("#524234"))
	for stub in 6:
		var bend_at := _rng.randf_range(.12,.77)
		var base := foot.lerp(middle,bend_at)
		var dir := Vector3.RIGHT.rotated(Vector3.UP,stub*2.39+height)
		var elbow := base+dir*_rng.randf_range(.14,.245)+Vector3.UP*_rng.randf_range(-.013,.09)
		_limb(base,elbow,.046,.013,Color("#766458"))
	var trunk := CylinderShape3D.new()
	trunk.height = height * 0.62
	trunk.radius = height * 0.029
	_shape(parent, trunk, foot + Vector3.UP * trunk.height * 0.5)


func _drift(at: Vector3, size: Vector3) -> void:
	var peak := at+Vector3(.09*size.x,size.y,-.2*size.z)
	var rim := PackedVector3Array()
	for i in 12:
		var theta := TAU*i/12.
		var dir := Vector3(cos(theta),0.,sin(theta))
		rim.append(at-Vector3.UP*.022+dir*size*(.92+.135*sin(4.79*i+at.z)))
	for i in 12:
		var a := rim[i]
		var b := rim[(i+1)%12]
		var c := peak.lerp(a,.493)+Vector3.UP*.20*size.y
		var d := peak.lerp(b,.493)+Vector3.UP*.20*size.y
		_tri(_snow,a,b,d)
		_tri(_snow,a,d,c)
		_tri(_snow,c,d,peak)


func _limb(a: Vector3, b: Vector3, wide: float, narrow: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var sides := 9 if wide>.055 else 4
	var coords := [Vector2(1,0),Vector2.ZERO,Vector2(0,1),Vector2(0,1),Vector2.ONE,Vector2(1,0)]
	var across := float(sides)
	for k in sides:
		for corner: Vector2 in coords:
			var s := (k+corner.x)/across
			var normal := u*cos(TAU*s)+v*sin(TAU*s)
			var centre := a if corner.y==0. else b
			var r := wide if corner.y==0. else narrow
			var y := centre.y*.61
			if sides==4: y+=a.x*.18
			_bark.set_uv(Vector2(s,y))
			_bark.set_normal(normal)
			_bark.set_color(tint.darkened(.44*(1.-smoothstep(-.05,.72,centre.y))))
			_bark.add_vertex(centre+normal*r)


func _tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint := Color.WHITE) -> void:
	for point in [a, b, c]:
		surface.set_color(tint)
		surface.add_vertex(point)


func _finish(parent: Node3D, surface: SurfaceTool, label: String, material: Material) -> void:
	if surface!=_bark: surface.generate_normals()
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
