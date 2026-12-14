extends RefCounted
## Terrain and tree meshes use vertex color to keep distant silhouettes inexpensive.

const Geography := preload("res://outpost/geography.gd")
const SPRUCE := [39167,21740,68741]
const SNOW := Color("#aab9ce")


static func pine(seed_value: int, detail: int = 5) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var compact := detail<=1
	var tier_count := 9 if compact else 17 if detail >= 4 else 13
	var angle := rng.randf_range(0.0, TAU)
	var growth := Vector3(rng.randf_range(-0.022, 0.021), 0.0, rng.randf_range(-0.024, 0.024))
	for layer in tier_count:
		var age := float(layer) / (tier_count - 1)
		var height := 0.10 + pow(age, 0.87) * 0.87 + rng.randf_range(-0.013, 0.016)
		var crown := smoothstep(0.0, 0.28, age)
		var reach := lerpf(0.32, 0.025, pow(age, 1.30)) * (0.86 + crown * 0.18)
		var branches := (6 if layer<5 else 4) if compact else 7 if layer < tier_count - 4 else 5
		angle += rng.randf_range(0.33, 1.31)
		for index in branches:
			var direction := angle + TAU * index / branches + rng.randf_range(-0.28, 0.28)
			var outward := Vector3(cos(direction), 0.0, sin(direction))
			var origin := growth * height + Vector3.UP * (height + rng.randf_range(-0.017, 0.017))
			var limb := reach * rng.randf_range(0.76, 1.25)
			var spread := limb * rng.randf_range(0.49, 0.63) * (1.04 if compact else 1.)
			var rise := lerpf(-0.35, 0.53, pow(age, 1.50)) * limb
			var droop := rng.randf_range(0.13, 0.24) * limb
			var tile := rng.randi_range(0, 3)
			var shade := rng.randf_range(0.74, 1.0)
			var roll := rng.randf_range(-0.31, 0.31)
			if compact:
				roll += rng.randf_range(.52,.92) if index % 2 == 0 else -rng.randf_range(.46,.79)
				rise += limb*rng.randf_range(-.21,.07)
				tile = [1,2,2,3,3,0][(layer+index)%6]
			_spruce_card(geometry, origin, outward, limb, spread, rise, droop, roll, tile, shade, 1 if compact else 3)
			# An oblique set of hanging needles gives the limb thickness when
			# seen from ground level instead of exposing the flat face of a card.
			if detail >= 3 or (not compact and index % 2 == 0) or (compact and index == 0):
				var fork := outward.rotated(Vector3.UP, rng.randf_range(-0.22, 0.28))
				var shoulder := origin + outward * limb * 0.16 + Vector3.DOWN * limb * 0.04
				var twist := 0.89 if (layer + index) % 2 == 0 else -0.87
				_spruce_card(geometry, shoulder, fork, limb * 0.77, spread * 0.78,
					rise * 0.55, droop * 1.2, twist + roll, (tile + 1) % 4, shade * 0.85, 1 if compact else 3)
	# Upturned leaders close the sparse outline at the tip of each young tree.
	for leader in range(4):
		var azimuth := angle + float(leader) * PI * 0.51
		var outward := Vector3(cos(azimuth), 0.0, sin(azimuth))
		_spruce_card(geometry, growth * 0.90 + Vector3.UP * (0.889 + 0.008 * leader), outward,
			0.068 - 0.008 * leader, 0.046 - 0.006 * leader, 0.103 + 0.007 * leader,
			0.0, -0.23 + 0.11 * leader, leader, 0.96, 1 if compact else 3)
	return geometry.commit()


static func _spruce_card(surface: SurfaceTool, root: Vector3, outward: Vector3,
		reach: float, spread: float, rise: float, droop: float, roll: float, tile: int, shade: float, steps := 3) -> void:
	var side := outward.cross(Vector3.UP).rotated(outward, roll)
	var normal := Vector3.UP.rotated(outward, roll * 0.71).lerp(outward, 0.29).normalized()
	var tile_origin := Vector2(tile % 2, floori(tile / 2.0)) * 0.5
	for segment in range(steps):
		var a := float(segment) / steps
		var b := float(segment + 1) / steps
		var base := root + outward * (reach * a) + Vector3.UP * (rise * a - droop * sin(PI * a))
		var tip := root + outward * (reach * b) + Vector3.UP * (rise * b - droop * sin(PI * b))
		var center_a := base + side * (0.04 * reach * sin(PI * a))
		var center_b := tip + side * (0.04 * reach * sin(PI * b))
		var left_a := center_a - side * spread
		var right_a := center_a + side * spread
		var left_b := center_b - side * spread
		var right_b := center_b + side * spread
		var vertices := [left_a, left_b, right_a, right_a, left_b, right_b]
		var coords := [Vector2(a, 0.0), Vector2(b, 0.0), Vector2(a, 1.0),
			Vector2(a, 1.0), Vector2(b, 0.0), Vector2(b, 1.0)]
		for vertex in range(vertices.size()):
			var uv: Vector2 = coords[vertex]
			var tinted := lerpf(shade * 0.89, shade, uv.x)
			surface.set_color(Color(tinted, tinted * 1.03, tinted * 0.96, 1.0))
			surface.set_normal(normal)
			surface.set_uv2(Vector2(uv.x*reach*2.,0))
			surface.set_uv(tile_origin + Vector2(0.004, 0.004) + uv * 0.492)
			surface.add_vertex(vertices[vertex])


static func spruce_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/materials/branches.gdshader")
	material.set_shader_parameter("needles",preload("res://assets/textures/spruce.png"))
	return material


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


static func _triangle_up(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	if (b - a).cross(c - a).y > 0.0:
		_triangle(surface, a, c, b, color)
	else:
		_triangle(surface, a, b, c, color)


static func _vertex_surface() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.96
	return material


## One flat playing shelf with an irregular basalt rim. The same surface supplies
## movement collision, allowing the shoreline to follow the visible coast.
static func island() -> ArrayMesh:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 112
	var scales := [0.28, 0.55, 0.78, 0.86, 0.95, 1.0]
	var heights := [0.0, 0.0, 0.0, -0.035, -0.14, -0.37]
	for sector in SEGMENTS:
		var angle := TAU * float(sector) / SEGMENTS
		var next_angle := TAU * float(sector + 1) / SEGMENTS
		var center := Vector3(3.2, 0.0, 3.6)
		var edge := Geography.shore_point(angle)
		var next_edge := Geography.shore_point(next_angle)
		var inner := _shelf(center, edge, scales[0], heights[0])
		var next_inner := _shelf(center, next_edge, scales[0], heights[0])
		_triangle(geometry, center, inner, next_inner, SNOW)
		for level in range(1, scales.size()):
			var outer := _shelf(center, edge, scales[level], heights[level])
			var next_outer := _shelf(center, next_edge, scales[level], heights[level])
			_ring(geometry, inner, outer, next_outer, next_inner, SNOW)
			inner = outer
			next_inner = next_outer
	geometry.generate_normals()
	return geometry.commit()


static func bluffs() -> ArrayMesh:
	const SEGMENTS := 112
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var depths := [-0.37, -0.62, -1.01, -1.49, -2.03, -2.55, -3.4]
	var spreads := [0.0, 0.12, -0.21, 0.35, 0.81, 1.19, 1.8]
	var shades := [Color("#76858a"), Color("#5a666d"), Color("#626d70"), Color("#364852"),
		Color("#486068"), Color("#364e57"), Color("#2d424c")]
	for sector in SEGMENTS:
		var angle := TAU * float(sector) / SEGMENTS
		for level in depths.size():
			var a := _cliff_point(angle, spreads[level], depths[level], level)
			var seam := sin(angle * 19.0 + level * 0.22) * 0.15 + sin(angle * 27.0 + 1.2) * 0.13
			var shoreward := _cliff_point(angle + 0.006, spreads[level], depths[level], level)
			var seaward := _cliff_point(angle - 0.006, spreads[level], depths[level], level)
			var upper := maxi(0, level - 1)
			var lower := mini(level + 1, depths.size() - 1)
			var down := _cliff_point(angle, spreads[lower], depths[lower], lower)
			down -= _cliff_point(angle, spreads[upper], depths[upper], upper)
			var base: Color = shades[level]
			var shade := base.lightened(seam * 0.26) if seam > 0.0 else base.darkened(-seam * 0.26)
			geometry.set_normal((shoreward - seaward).cross(down).normalized())
			geometry.set_color(shade)
			geometry.add_vertex(a)
	for sector in SEGMENTS:
		var next_sector := (sector + 1) % SEGMENTS
		for level in range(depths.size() - 1):
			var a := sector * depths.size() + level
			var b := next_sector * depths.size() + level
			for index in [a, a + 1, b + 1, a, b + 1, b]:
				geometry.add_index(index)
	geometry.set_material(_cliff_material())
	return geometry.commit()


static func _cliff_material() -> StandardMaterial3D:
	var material := _vertex_surface()
	var grain := FastNoiseLite.new()
	grain.seed = 67181
	grain.frequency = 0.04
	grain.fractal_octaves = 4
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.38, 0.54, 1.0])
	colors.colors = PackedColorArray([Color("#5c6771"), Color("#9aabae"), Color("#c1c1bc"), Color("#e4e7e5")])
	var erosion := NoiseTexture2D.new()
	erosion.width = 256
	erosion.height = 256
	erosion.seamless = true
	erosion.noise = grain
	erosion.color_ramp = colors
	material.albedo_texture = erosion
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(0.73, 1.46, 0.73)
	return material


static func _cliff_point(angle: float, spread: float, depth: float, level: int) -> Vector3:
	if level == 0:
		return Geography.shore_point(angle, spread, depth)
	var plate := sin(angle * 13.0 + level * 0.53) * 0.23
	plate += cos(angle * 31.0 + level * 0.92) * 0.21
	var sag := sin(angle * 7.0 + 0.8) * 0.11 + cos(angle * 16.0 - level * 0.63) * 0.13
	var point := Geography.shore_point(angle, spread + plate, depth + sag)
	return point


static func shore_stones(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for location in range(93):
		var angle := TAU * float(location) / 93.0 + rng.randf_range(-0.024, 0.028)
		var spread := rng.randf_range(-3.3, -0.28)
		var top := rng.randf_range(0.14, 0.50)
		var base := Geography.shore_point(angle, spread, -0.25)
		var color := Color("#3d4b54").lerp(Color("#71838c"), rng.randf())
		var size := Vector2(rng.randf_range(0.18, 0.76), rng.randf_range(0.29, 0.84))
		# Keep both the scenery and its solid mesh out of the sled unloading lane.
		if Vector2(base.x,base.z).distance_to(Vector2(-20.4,24.65)) < 2.15:
			base = Geography.shore_point(angle,1.8,-1.57)
		_rock(geometry, rng, base, size, top, color)
		if location % 2 == 0:
			var reef := Geography.shore_point(angle + 0.03, rng.randf_range(0.3, 2.5), -2.34)
			_rock(geometry, rng, reef, size * 1.8, rng.randf_range(0.35, 0.87), color.darkened(0.14))
	geometry.generate_normals()
	geometry.set_material(_vertex_surface())
	return geometry.commit()


static func _rock(surface: SurfaceTool, rng: RandomNumberGenerator, base: Vector3,
		size: Vector2, height: float, shade: Color) -> void:
	var angle := rng.randf_range(0.0, TAU)
	var offset := Vector3(rng.randf_range(-0.21, 0.21) * size.x, 0, rng.randf_range(-0.24, 0.24) * size.y)
	var ridge := base + offset + Vector3.UP * height
	var feet: Array[Vector3] = []
	var shoulder: Array[Vector3] = []
	const SIDES := 6
	for index in SIDES:
		var heading := angle + TAU * float(index) / SIDES
		var side := Vector3(cos(heading) * size.x, 0.0, sin(heading) * size.y)
		feet.append(base + side * rng.randf_range(0.7, 0.98))
		shoulder.append(base + offset + side * rng.randf_range(0.60, 1.02)
			+ Vector3.UP * height * rng.randf_range(0.43, 0.77))
	for index in SIDES:
		var next_index := (index + 1) % SIDES
		var color := shade.lightened(rng.randf_range(0.0, 0.13))
		_ring(surface, feet[index], feet[next_index], shoulder[next_index], shoulder[index], color)
		var top := color.lerp(SNOW, rng.randf_range(0.03, 0.61))
		_triangle_up(surface, shoulder[index], shoulder[next_index], ridge, top)


static func shoreline_ice() -> ArrayMesh:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 112
	var rng := RandomNumberGenerator.new()
	rng.seed = 92855
	for sector in SEGMENTS:
		var angle := TAU * float(sector) / SEGMENTS
		var next_angle := TAU * float(sector + 1) / SEGMENTS
		var breakup := sin(angle * 7.0 + 0.43) + cos(angle * 17.0 + 0.31) * 0.64
		if breakup < -0.28:
			if sector % 3 == 0:
				_floe(geometry, rng, Geography.shore_point(angle, rng.randf_range(2.0, 4.8), -2.045))
			continue
		var reach := _ice_reach(angle)
		var next_reach := _ice_reach(next_angle)
		var a := Geography.shore_point(angle, 0.75, -2.024)
		var b := Geography.shore_point(angle, reach, -2.028)
		var c := Geography.shore_point(next_angle, next_reach, -2.028)
		var d := Geography.shore_point(next_angle, 0.75, -2.024)
		var tone := Color("#596f75").lerp(Color("#829da2"), absf(sin(angle * 19.0)) * 0.58)
		_ring(geometry, a, b, c, d, tone)
	geometry.generate_normals()
	geometry.set_material(_vertex_surface())
	return geometry.commit()


static func _ice_reach(angle: float) -> float:
	return 1.12 + absf(sin(angle * 4.5 - 0.7)) * 0.84 + absf(cos(angle * 31.2)) * 0.82


static func _floe(surface: SurfaceTool, rng: RandomNumberGenerator, center: Vector3) -> void:
	var radius := rng.randf_range(0.28, 0.78)
	var points: Array[Vector3] = []
	const SIDES := 6
	for index in SIDES:
		var angle := TAU * float(index) / SIDES
		var width := radius * rng.randf_range(0.48, 1.26)
		points.append(center + Vector3(cos(angle), 0.0, sin(angle) * 0.77) * width)
	for index in SIDES:
		var tint := Color("#90a6a9").lerp(Color("#4e686d"), rng.randf_range(0.12, 0.69))
		_triangle_up(surface, center + Vector3.UP * 0.014, points[index], points[(index + 1) % SIDES], tint)


static func river() -> ArrayMesh:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SECTIONS := 42
	for section in SECTIONS:
		var start := lerpf(-31.0, 34.0, float(section) / SECTIONS)
		var end := lerpf(-31.0, 34.0, float(section + 1) / SECTIONS)
		_ring(geometry, Geography.river_point(start, -1.0), Geography.river_point(start, 1.0),
			Geography.river_point(end, 1.0), Geography.river_point(end, -1.0), Color.WHITE)
	geometry.generate_normals()
	return geometry.commit()


static func _shelf(center: Vector3, edge: Vector3, ratio: float, height: float) -> Vector3:
	var position := center.lerp(edge, ratio)
	position.y = height
	return position


static func _ring(geometry: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(geometry, a, b, c, tint)
	_triangle(geometry, a, c, d, tint)
