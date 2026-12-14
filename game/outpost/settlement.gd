extends RefCounted
## Authored walking routes and the remains of ordinary work in the village yard.

const SNOW_SCAN := preload("res://assets/textures/snow.jpg")
const TRACK_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 yard;

void vertex() {
	yard = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float rough_snow = texture(snow_scan, yard * 0.74).r;
	float crust = texture(snow_scan, yard * 1.68 + vec2(0.35, 0.18)).r;
	float grit = smoothstep(0.20, 0.65, rough_snow * 0.62 + crust * 0.38);
	ALBEDO = mix(vec3(0.25, 0.23, 0.2), vec3(0.53, 0.51, 0.47), grit);
	ALPHA = clamp(COLOR.a * mix(0.34, 1.20, grit), 0.0, 0.81);
	ROUGHNESS = mix(0.82, 0.96, grit);
	SPECULAR = 0.24;
}
"""
const BARK := Color("#514135")
const HEARTWOOD := Color("#967757")
const IRON := Color("#4c4d48")
const WOOD := Color("#6d5842")

var _rng := RandomNumberGenerator.new()
var _detail := SurfaceTool.new()
var _paths := SurfaceTool.new()
var _snow := SurfaceTool.new()
var _parent: Node3D


static func dress(parent: Node3D, snow_material: Material) -> void:
	var dressing := new()
	dressing._build(parent, snow_material)


func _build(parent: Node3D, snow_material: Material) -> void:
	_parent = parent
	_rng.seed = 138909
	_detail.begin(Mesh.PRIMITIVE_TRIANGLES)
	_paths.begin(Mesh.PRIMITIVE_TRIANGLES)
	_snow.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Families share one wheelbarrow lane through the gate. The narrower cuts run
	# from that lane to each threshold and the work stations.
	_path([Vector2(-1.5, 17), Vector2(-0.6, 13), Vector2(0.0, 9.8),
		Vector2(0.2, 6.4), Vector2(-0.35, 3.35), Vector2(-0.85, 0.4),
		Vector2(-1.10, -2.07)], 0.92)
	_path([Vector2(-0.22, 4.25), Vector2(1.5, 3.55), Vector2(4.5, 2.65),
		Vector2(7.1, 2.22), Vector2(10.3, 2.05), Vector2(12.7, 2.01)], 0.75)
	_path([Vector2(-0.57, 2.7), Vector2(-3, 1.3), Vector2(-5.8, 0.0),
		Vector2(-7.53, -2.27), Vector2(-8.85, -5.42)], 0.57)
	_path([Vector2(4.1, 2.77), Vector2(5.9, 0.15), Vector2(7.34, -2.1),
		Vector2(8.12, -4.32)], 0.6)
	_path([Vector2(-2.95, 1.39), Vector2(-4.6, 2.18), Vector2(-5.16, 3.2)], 0.48, false)
	_path([Vector2(-0.9, 13), Vector2(-5.7, 13.5), Vector2(-11.5, 13.3),
		Vector2(-14.75, 9.9), Vector2(-17.21, 4.4), Vector2(-16.37, -4.83)], 0.69, false)

	_path([Vector2(-4.7, -1.5), Vector2(-9.3, -3.6), Vector2(-13.3, -3.7),
		Vector2(-17.3, 8.5), Vector2(-22.65, 22.0)], 0.51, false)

	_drift(Vector2(2.66, -2.45), Vector2(1.49, 0.52), 0.22)
	_drift(Vector2(-3.61, -2.57), Vector2(1.14, 0.47), 0.19)
	_drift(Vector2(9.37, -4.24), Vector2(1.21, 0.53), 0.24)
	_drift(Vector2(-9.91, -4.58), Vector2(1.22, 0.55), 0.30)
	_drift(Vector2(1.73, 7.02), Vector2(0.65, 0.31), 0.12)
	_drift(Vector2(-10.24, 0.87), Vector2(0.68, 1.03), 0.22)
	_drift(Vector2(8.04, 6.25), Vector2(1.25, 0.59), 0.17)
	_drift(Vector2(12.78, 4.85), Vector2(0.7, 1.29), 0.29)

	_wood_store(Vector3(-8.57, 0.0, -1.84), -0.21)
	_chopping_block(Vector3(-7.50, 0.0, 1.52))
	_sled(Vector3(5.1, 0.0, -2.74), -0.69)

	var detail_material := StandardMaterial3D.new()
	detail_material.vertex_color_use_as_albedo = true
	detail_material.vertex_color_is_srgb = true
	detail_material.roughness = 0.95
	var track_shader := Shader.new()
	track_shader.code = TRACK_SHADER
	var track_material := ShaderMaterial.new()
	track_material.shader = track_shader
	track_material.set_shader_parameter("snow_scan", SNOW_SCAN)
	# Batch props, drifts and worn tracks by material.
	_finish(_detail, "YardDetails", detail_material)
	_finish(_snow, "YardDrifts", snow_material)
	_finish(_paths, "Footpaths", track_material, false)


func _path(knots: Array[Vector2], half_width: float, banks: bool = true) -> void:
	var last := PackedVector3Array()
	var last_colors := PackedColorArray()
	var along := 0.0
	for leg in range(knots.size() - 1):
		var a := knots[maxi(0, leg - 1)]
		var b := knots[leg]
		var c := knots[leg + 1]
		var d := knots[mini(knots.size() - 1, leg + 2)]
		var length := b.distance_to(c)
		var steps := maxi(2, ceili(length / 0.25))
		for step in range(steps + 1):
			if step == 0 and leg > 0:
				continue
			var t := float(step) / float(steps)
			var point := b.cubic_interpolate(c, a, d, t)
			var tangent := b.cubic_interpolate(c, a, d, minf(1.01, t + 0.01)) - point
			var shoulder := Vector2(-tangent.y, tangent.x).normalized()
			var width := half_width * (0.91 + 0.11 * sin(along * 1.48) + 0.08 * sin(along * 3.30))
			var head := smoothstep(0.0, 1.35, along)
			var tail := smoothstep(0.0, 0.85, length * (1.0 - t)) if leg == knots.size() - 2 else 1.0
			var mask := head * tail
			var positions := PackedVector3Array()
			var colors := PackedColorArray()
			for lane_index in range(9):
				var lane := (float(lane_index) - 4.0) / 4.0
				var edge := pow(absf(lane), 1.4)
				var shift := shoulder * (lane * width + sin(along * 3.41 + lane * 6.8) * 0.09)
				var xy := point + shift
				positions.append(Vector3(xy.x, 0.010 + half_width * 0.004, xy.y))
				var color := Color.WHITE
				color.a = (1.0 - edge) * mask * (0.70 + sin(along * 1.13) * 0.06)
				colors.append(color)
			if not last.is_empty():
				for i in range(8):
					_triangle(_paths, last[i], positions[i], positions[i + 1], last_colors[i], colors[i], colors[i + 1])
					_triangle(_paths, last[i], positions[i + 1], last[i + 1], last_colors[i], colors[i + 1], last_colors[i + 1])
			if banks and step % 8 == 4 and mask > 0.82:
				var side := -1.0 if (step + leg) % 3 == 0 else 1.0
				var edge_at := point + shoulder * (width + 0.12) * side
				_drift(edge_at, Vector2(_rng.randf_range(0.52, 0.87), 0.27),
					_rng.randf_range(0.035, 0.075), atan2(tangent.y, tangent.x))
			last = positions
			last_colors = colors
			along += length / float(steps)


func _drift(center: Vector2, spread: Vector2, height: float, yaw: float = 0.0) -> void:
	const SIDES := 14
	var peak := Vector3(center.x, height, center.y + 0.045)
	var outer: Array[Vector3] = []
	var shoulder: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for i in range(SIDES):
		var angle := TAU * float(i) / SIDES
		var offset := (Vector2(cos(angle), sin(angle)) * spread * _rng.randf_range(0.87, 1.12)).rotated(yaw)
		outer.append(Vector3(center.x + offset.x, -0.015, center.y + offset.y))
		shoulder.append(Vector3(center.x + offset.x * 0.76, height * 0.25, center.y + offset.y * 0.76))
		inner.append(Vector3(center.x + offset.x * 0.42, height * _rng.randf_range(0.74, 0.88), center.y + offset.y * 0.42))
	for i in range(SIDES):
		var next := (i + 1) % SIDES
		_quad(_snow, outer[i], outer[next], shoulder[next], shoulder[i], Color.WHITE)
		_quad(_snow, shoulder[i], shoulder[next], inner[next], inner[i], Color.WHITE)
		_triangle(_snow, inner[i], inner[next], peak, Color.WHITE, Color.WHITE, Color.WHITE)


func _wood_store(at: Vector3, yaw: float) -> void:
	var rotation := Basis(Vector3.UP, yaw)
	for row in range(3):
		for column in range(6 - row):
			var offset := Vector3(-0.81 + column * 0.27 + row * 0.14, 0.114 + row * 0.18,
				_rng.randf_range(-0.12, 0.12))
			_split_log(at + rotation * offset, yaw + _rng.randf_range(-0.11, 0.11),
				_rng.randf_range(0.080, 0.136), _rng.randf_range(0.58, 0.87))
	for i in range(3):
		var offset := Vector3(-0.97 + i * 0.24, 0.083, 0.53 + _rng.randf_range(0.0, 0.23))
		_split_log(at + rotation * offset, yaw + _rng.randf_range(-1.16, 1.16), 0.102, 0.51)
	_solid(at + Vector3.UP * 0.28, Vector3(1.84, 0.56, 0.92), yaw)


func _split_log(at: Vector3, yaw: float, radius: float, length: float) -> void:
	var cross_section := [
		Vector2(-radius * 0.94, radius * 0.13), Vector2(-radius * 0.52, -radius * 0.58),
		Vector2(radius * 0.44, -radius * 0.67), Vector2(radius * 0.94, -radius * 0.12),
		Vector2(radius * 0.79, radius * 0.48), Vector2(-radius * 0.14, radius * 0.81),
	]
	var basis := Basis(Vector3.UP, yaw)
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	var cut_tint := HEARTWOOD.lerp(Color("#b69a76"), _rng.randf_range(0.1, 0.42))
	var bark_tint := BARK.lerp(Color("#705742"), _rng.randf_range(0.06, 0.7))
	for point: Vector2 in cross_section:
		var twist := _rng.randf_range(-0.04, 0.04)
		front.append(at + basis * Vector3(point.x, point.y, length * 0.5 + twist))
		back.append(at + basis * Vector3(point.x * 0.89, point.y * 0.93, -length * 0.5))
	for i in range(cross_section.size()):
		var next := (i + 1) % cross_section.size()
		var grain := bark_tint.lightened(_rng.randf_range(-0.09, 0.13)) if i <= 2 else cut_tint.darkened(0.13)
		_quad(_detail, front[i], front[next], back[next], back[i], grain)
		if i >= 1 and i + 1 < cross_section.size():
			_triangle(_detail, front[0], front[i + 1], front[i], cut_tint, cut_tint, cut_tint.darkened(0.08))
			_triangle(_detail, back[0], back[i], back[i + 1], cut_tint.darkened(0.1), cut_tint, cut_tint)


func _chopping_block(at: Vector3) -> void:
	_solid(at + Vector3.UP * 0.19, Vector3(0.50, 0.38, 0.50), 0.0)
	var bark := PackedColorArray([BARK, BARK.lightened(0.16), BARK.darkened(0.12)])
	var rings: Array[Vector3] = []
	const SIDES := 11
	for i in range(SIDES):
		var angle := TAU * float(i) / SIDES
		var radius := _rng.randf_range(0.22, 0.31)
		rings.append(Vector3(cos(angle) * radius, 0.39 + _rng.randf_range(-0.02, 0.014), sin(angle) * radius))
	for i in range(SIDES):
		var j := (i + 1) % SIDES
		var a := rings[i]
		var b := rings[j]
		_quad(_detail, at + b, at + a, at + Vector3(a.x * 1.06, -0.03, a.z * 1.08),
			at + Vector3(b.x * 1.06, -0.02, b.z * 1.08), bark[i % bark.size()])
		var center := at + Vector3(0.02, 0.39, 0.01)
		for k in range(3):
			var s := float(k) / 3.0
			var e := float(k + 1) / 3.0
			var grain := HEARTWOOD.darkened(0.06) if k == 1 else HEARTWOOD.lightened(0.08)
			_quad(_detail, center.lerp(at + a, s), center.lerp(at + a, e),
				center.lerp(at + b, e), center.lerp(at + b, s), grain)
	_beam(at + Vector3(-0.12, 0.42, 0.04), at + Vector3(0.13, 0.89, 0.03), 0.022, WOOD)
	_box(at + Vector3(-0.16, 0.47, 0.04), Vector3(0.15, 0.104, 0.043), IRON, Basis(Vector3.BACK, -0.23))
	for i in range(6):
		var offset := Vector3(_rng.randf_range(-0.66, 0.57), 0.014, _rng.randf_range(-0.46, 0.53))
		_box(at + offset, Vector3(0.11, 0.025, 0.043), HEARTWOOD.darkened(_rng.randf_range(0.0, 0.34)), Basis(Vector3.UP, _rng.randf_range(-PI, PI)))


func _sled(origin: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var slats := [Color("#7d6249"), Color("#735b44"), Color("#94745a"), Color("#8a6b51")]
	for side in [-1.0, 1.0]:
		var x: float = side * 0.29
		var ends := [Vector3(x, 0.052, 0.82), Vector3(x, 0.052, -0.77),
			Vector3(x, 0.073, -0.95), Vector3(x, 0.189, -1.12), Vector3(x, 0.29, -1.15)]
		for i in range(ends.size() - 1):
			_beam(origin + basis * ends[i], origin + basis * ends[i + 1], 0.034, WOOD)
		for z in [-0.63, 0.61]:
			_beam(origin + basis * Vector3(x, 0.067, z), origin + basis * Vector3(x, 0.25, z), 0.039, BARK)
	for i in range(4):
		_box(origin + basis * Vector3(-0.26 + i * 0.171, 0.244, 0.0),
			Vector3(0.152, 0.052, 1.51), slats[i], basis)
	for z in [-0.6, 0.57]:
		_box(origin + basis * Vector3(0.0, 0.21, z), Vector3(0.73, 0.064, 0.12), BARK, basis)
	# Uneven line left by the tow rope and two short runners pressed into snow.
	_beam(origin + basis * Vector3(0.0, 0.272, -1.12), origin + basis * Vector3(-0.23, 0.049, -1.4), 0.011, HEARTWOOD)
	_beam(origin + basis * Vector3(-0.23, 0.049, -1.4), origin + basis * Vector3(-0.15, 0.031, -1.59), 0.011, HEARTWOOD)
	_solid(origin + Vector3.UP * 0.14, Vector3(0.72, 0.28, 1.4), yaw)


func _beam(a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var slope := b - a
	var orientation := Basis(Quaternion(Vector3.UP, slope.normalized()))
	_box((a + b) * 0.5, Vector3(radius * 2.0, slope.length(), radius * 2.0), tint, orientation)


func _box(centre: Vector3, size: Vector3, tint: Color, axes: Basis) -> void:
	var h := size * 0.5
	var corners := PackedVector3Array()
	for y in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				corners.append(centre + axes * (h * Vector3(x, y, z)))
	for face in [Vector4i(0, 2, 3, 1), Vector4i(4, 5, 7, 6), Vector4i(0, 1, 5, 4),
			Vector4i(2, 6, 7, 3), Vector4i(0, 4, 6, 2), Vector4i(1, 3, 7, 5)]:
		_quad(_detail, corners[face.x], corners[face.y], corners[face.z], corners[face.w], tint)


func _solid(at: Vector3, size: Vector3, yaw: float) -> void:
	var prop := StaticBody3D.new()
	prop.collision_layer = 4
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	prop.add_child(collision)
	prop.position = at
	prop.rotation.y = yaw
	_parent.add_child(prop)


func _finish(surface: SurfaceTool, label: String, material: Material, shadows: bool = true) -> void:
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface.commit()
	instance.material_override = material
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(instance)


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(surface, a, b, c, tint, tint, tint)
	_triangle(surface, a, c, d, tint, tint, tint)


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		first: Color, second: Color, third: Color) -> void:
	surface.set_color(first)
	surface.add_vertex(a)
	surface.set_color(second)
	surface.add_vertex(b)
	surface.set_color(third)
	surface.add_vertex(c)
