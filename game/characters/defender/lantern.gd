extends Node3D
## Both character views use the same hand-sized storm lantern. The root is the grip.

const FINISH := preload("res://characters/defender/lantern.gdshader")
const AXIS := Vector3(0.0, 0.0, -0.139)
const PAINT := Color("#354f48")
const IRON := Color("#3b4549")
const BRASS := Color("#a58558")
const RIM := Color("#d6b17c")
const HIDE := Color("#514037")
const LENS := Color("#e48a2e")
enum Surface { ENAMEL, METAL, LEATHER, GLASS }

var view_model := false
var alert := false
var _readiness := 0.0
var _pulse := 0.0
var _clock := 0.0
var _shutters: Array[Node3D] = []
var _finish := ShaderMaterial.new()
var _mesh := SurfaceTool.new()


func _ready() -> void:
	_finish.shader = FINISH
	_finish.set_shader_parameter("view_model", view_model)
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rolled steel base, protective lip, brass retaining ring and lamp chimney.
	_profile(AXIS, [Vector2(0.074,-0.111), Vector2(0.088,-0.109), Vector2(0.092,-0.103),
		Vector2(0.092,-0.094), Vector2(0.085,-0.089), Vector2(0.077,-0.056)], PAINT)
	_profile(AXIS, [Vector2(0.077,-0.059), Vector2(0.085,-0.056), Vector2(0.085,-0.050),
		Vector2(0.077,-0.046)], BRASS, Surface.METAL)
	_profile(AXIS, [Vector2(0.078,0.059), Vector2(0.085,0.064), Vector2(0.085,0.069),
		Vector2(0.077,0.071)], RIM, Surface.METAL)
	_profile(AXIS, [Vector2(0.079,0.069), Vector2(0.090,0.071), Vector2(0.092,0.077),
		Vector2(0.085,0.080), Vector2(0.067,0.086), Vector2(0.046,0.106),
		Vector2(0.042,0.122), Vector2(0.031,0.125)], PAINT)
	_profile(AXIS, [Vector2(0.033,0.123), Vector2(0.036,0.127), Vector2(0.034,0.131),
		Vector2(0.001,0.133)], BRASS, Surface.METAL)
	_profile(AXIS, [Vector2(0.001,-0.113), Vector2(0.074,-0.113), Vector2(0.080,-0.109)], IRON)
	var ridges: Array[Vector2] = [Vector2(0.065,-0.051)]
	for index in 9:
		var level := -0.049 + index * 0.012
		var width := 0.068 + sin((index + 0.5) * PI / 9.0) * 0.008
		ridges.append(Vector2(width, level))
		ridges.append(Vector2(width + 0.0034, level + 0.0028))
		ridges.append(Vector2(width - 0.0007, level + 0.010))
	ridges.append(Vector2(0.065, 0.063))
	_profile(AXIS, ridges, LENS, Surface.GLASS)
	for index in 8:
		var angle := TAU * (index + 0.5) / 8.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		var tangent := Vector3(radial.z, 0, -radial.x)
		var vent := AXIS + radial * 0.0415 + Vector3.UP * 0.115
		_rod(vent - tangent * 0.0055, vent + tangent * 0.0055, 0.0026, IRON, Surface.ENAMEL, 5)
		if index % 2 == 0:
			_rod(AXIS + radial * 0.079 + Vector3.DOWN * 0.053,
				AXIS + radial * 0.082 + Vector3.UP * 0.071, 0.0035, BRASS, Surface.METAL, 9)
			var bolt := AXIS + radial * 0.084 + Vector3.DOWN * 0.082
			_rod(bolt, bolt + radial * 0.004, 0.0046, RIM, Surface.METAL, 6)
	var grip_top := Vector3(0.0, 0.071, 0.012)
	var grip_foot := Vector3(0.0, -0.092, 0.020)
	_rod(AXIS + Vector3(0, 0.084, 0.054), grip_top, 0.0093, BRASS, Surface.METAL)
	_rod(AXIS + Vector3(0, -0.091, 0.069), grip_foot, 0.0093, BRASS, Surface.METAL)
	_rod(grip_foot, grip_top, 0.012, RIM, Surface.METAL)
	_rod(grip_foot.lerp(grip_top, 0.08), grip_foot.lerp(grip_top, 0.92), 0.016, HIDE, Surface.LEATHER)
	for index in 8:
		var p := grip_foot.lerp(grip_top, 0.15 + index * 0.10)
		_rod(p - Vector3.UP * 0.0015, p + Vector3.UP * 0.0015, 0.0164, HIDE.lightened(0.10), Surface.LEATHER)
	_bake(self, "Housing")
	for side: float in [-1.0, 1.0]:
		_make_shutter(side)
	_pose(0.0)


func flash() -> void:
	_pulse = 1.0
	_pose(0.0)


func _process(delta: float) -> void:
	_pose(delta)


func _pose(delta: float) -> void:
	_clock += delta
	_pulse = maxf(0.0, _pulse - delta / 0.69)
	_readiness = lerpf(_readiness, 1.0 if alert else 0.0, 1.0 - exp(-delta * 8.0))
	var lift := smoothstep(0.0, 0.48, _pulse)
	for index in _shutters.size():
		var side := -1.0 if index == 0 else 1.0
		_shutters[index].rotation.y = side * (0.06 + 0.28 * _readiness + 0.94 * lift)
	_finish.set_shader_parameter("ready_glow", _readiness * (0.88 + 0.12 * sin(_clock * 4.2)))
	_finish.set_shader_parameter("flare", smoothstep(0.05, 0.65, _pulse))


func _make_shutter(side: float) -> void:
	var shutter := Node3D.new()
	shutter.name = "PortShutter" if side < 0.0 else "StarboardShutter"
	add_child(shutter)
	shutter.position = AXIS + Vector3(side * 0.083, 0, -0.008)
	_shutters.append(shutter)
	_mesh = SurfaceTool.new()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pivot := shutter.position - AXIS
	for i in 12:
		var a := side * lerpf(1.66, 0.46, i / 12.0)
		var b := side * lerpf(1.66, 0.46, (i + 1) / 12.0)
		var n1 := Vector3(sin(a), 0, cos(a))
		var n2 := Vector3(sin(b), 0, cos(b))
		var edge_a := n1 * 0.084 - pivot
		var edge_b := n2 * 0.084 - pivot
		for band in 5:
			var levels := [-0.049, -0.045, -0.039, 0.045, 0.051, 0.056]
			var lo := Vector3.UP * float(levels[band])
			var hi := Vector3.UP * float(levels[band + 1])
			var color := BRASS if band in [0, 4] else PAINT.darkened(0.13 if band == 2 else 0.02)
			_quad(edge_a + lo, edge_a + hi, edge_b + hi, edge_b + lo, n1, n2, color,
				Surface.METAL if band in [0, 4] else Surface.ENAMEL)
		var edge_color := PAINT.lightened(0.1)
		if i == 11:
			_rod(edge_b + Vector3.DOWN * 0.049, edge_b + Vector3.UP * 0.056,
				0.0028, RIM, Surface.METAL, 7)
		if i % 4 == 2:
			_rod(edge_b + Vector3.DOWN * 0.034, edge_b + Vector3.UP * 0.040,
				0.0018, edge_color, Surface.ENAMEL, 6)
	for y in [-0.039, 0.034]:
		_rod(Vector3.UP * (y - 0.010), Vector3.UP * (y + 0.010), 0.0065, RIM, Surface.METAL)
	_bake(shutter, "Door")


func _profile(origin: Vector3, outline: Array, color: Color, surface := Surface.ENAMEL) -> void:
	const SIDES := 42
	for row in range(outline.size() - 1):
		var low: Vector2 = outline[row]
		var high: Vector2 = outline[row + 1]
		var edge := high - low
		for i in SIDES:
			var a := TAU * i / SIDES
			var b := TAU * (i + 1) / SIDES
			var n1 := Vector3(sin(a), 0, cos(a))
			var n2 := Vector3(sin(b), 0, cos(b))
			var p := origin + Vector3.UP * low.y
			var q := origin + Vector3.UP * high.y
			var normal_a := (n1 * edge.y - Vector3.UP * edge.x).normalized()
			var normal_b := (n2 * edge.y - Vector3.UP * edge.x).normalized()
			_quad(p + n1 * low.x, q + n1 * high.x, q + n2 * high.x, p + n2 * low.x, normal_a, normal_b, color, surface)


func _rod(a: Vector3, b: Vector3, radius: float, color: Color, surface: int, sides := 12) -> void:
	var axis := (b - a).normalized()
	var tangent := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var across := axis.cross(tangent)
	for i in sides:
		var u := TAU * i / sides
		var v := TAU * (i + 1) / sides
		var n1 := tangent * cos(u) + across * sin(u)
		var n2 := tangent * cos(v) + across * sin(v)
		_quad(a + n1 * radius, b + n1 * radius, b + n2 * radius, a + n2 * radius, n1, n2, color, surface)
		_triangle(b, b + n1 * radius, b + n2 * radius, axis, axis, axis, color, surface)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n1: Vector3, n2: Vector3, color: Color, surface: int) -> void:
	_triangle(a, b, c, n1, n1, n2, color, surface)
	_triangle(a, c, d, n1, n2, n2, color, surface)


func _triangle(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: Color, surface: int) -> void:
	var inward := (b - a).cross(c - a).dot(na + nb + nc) > 0.0
	var order := [0, 2, 1] if inward else [0, 1, 2]
	var vertices := [a, b, c]
	var normals := [na, nb, nc]
	var tint := color.srgb_to_linear()
	for i in order:
		_mesh.set_color(tint)
		_mesh.set_uv2(Vector2(surface, 0))
		_mesh.set_normal(normals[i])
		_mesh.add_vertex(vertices[i])


func _bake(parent: Node3D, label: String) -> void:
	_mesh.index()
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = _mesh.commit()
	item.material_override = _finish
	if view_model:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
