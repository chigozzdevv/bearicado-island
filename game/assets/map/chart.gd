extends Control
## Vector chart drawn from the playable coastline and river. Godot's -Z is chart north.

const Geography = preload("res://outpost/geography.gd")
const ART_SIZE := Vector2(840.0, 620.0)
const ORIGIN := Vector2(396.0, 295.0)
const METRE := 7.15
const STONE := Color("#798b8b")
const OCHRE := Color("#a77248")
const SURVEY := Color("#53757b")
const PAPER := Color("#d2d7ca")
const SEA := Color("#152d39")
const SHORE_CENTER := Vector2(3.2, 3.6)

var _random := RandomNumberGenerator.new()
var _shore := PackedVector2Array()
var _inner := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)
	_shore = _coast(0.0)
	_inner = _coast(-1.7)


func point(world: Vector2) -> Vector2:
	return _offset() + _project(world) * art_scale()


func art_scale() -> float:
	return minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)


func _offset() -> Vector2:
	return (size - ART_SIZE * art_scale()) * 0.5


func _project(world: Vector2) -> Vector2:
	return ORIGIN + world * METRE


func _draw() -> void:
	if art_scale() <= 0.0 or _shore.is_empty():
		return
	_random.seed = 990676
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var scale_value := art_scale()
	draw_set_transform(_offset(), 0.0, Vector2.ONE * scale_value)
	_soundings()
	_coastal_water()
	_island()
	_river()
	_groves()
	_settlement()
	_compass()
	_scale_bar()
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), Color("#34525b"), false, 1.0)


func _soundings() -> void:
	for index in 31:
		var color := Color("#2f5360") if index % 5 == 0 else Color("#21404c")
		var line := 14.0 + 27.0 * index
		draw_line(Vector2(line, 0.0), Vector2(line, ART_SIZE.y), color, 0.8, true)
		if line < ART_SIZE.y:
			draw_line(Vector2(0.0, line), Vector2(ART_SIZE.x, line), color, 0.8, true)
	for index in 122:
		var p := Vector2(_random.randf_range(10.0, 830.0), _random.randf_range(10.0, 609.0))
		var length := _random.randf_range(2.0, 21.0)
		draw_line(p, p + Vector2(length, -length * 0.28), Color(0.36, 0.53, 0.55, _random.randf_range(0.055, 0.21)),
			0.8, true)


func _coast(spread: float) -> PackedVector2Array:
	var vertices := PackedVector2Array()
	for index in 152:
		var position := Geography.shore_point(TAU * float(index) / 152.0, spread)
		vertices.append(_project(Vector2(position.x, position.z)))
	return vertices


func _trace(points: PackedVector2Array, color: Color, thickness: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, color, thickness, true)


func _coastal_water() -> void:
	for band in range(7, 0, -1):
		var outside := _coast(float(band) * 1.57)
		draw_colored_polygon(outside, SEA.lerp(Color("#43636b"), lerpf(0.66, 0.13, band / 7.0)))
		_trace(outside, Color(0.57, 0.69, 0.66, 0.115 - band * 0.008), 0.85)
	for index in 141:
		var angle := _random.randf_range(0.0, TAU)
		var at := Geography.shore_point(angle, _random.randf_range(0.45, 7.3))
		var center := _project(Vector2(at.x, at.z))
		var reach := _random.randf_range(2.6, 12.8)
		var tint := Color("#bdd1c8").lerp(SEA, _random.randf_range(0.48, 0.83))
		var edge := Vector2.from_angle(angle + PI * 0.44) * reach
		draw_colored_polygon(PackedVector2Array([center - edge, center - edge.orthogonal() * 0.37,
			center + edge * 0.84, center + edge.orthogonal() * 0.42]), tint)
		draw_line(center - edge, center + edge * 0.84, tint.lightened(0.17), 0.70, true)


func _island() -> void:
	draw_colored_polygon(_shore, STONE)
	draw_colored_polygon(_inner, PAPER)
	_trace(_shore, Color("#c7cdc0"), 1.35)
	_trace(_inner, Color("#a0ae9e"), 1.15)
	var center := _project(SHORE_CENTER)
	for index in 370:
		var angle := _random.randf_range(0.0, TAU)
		var edge := Geography.shore_point(angle, -1.93)
		var ratio := sqrt(_random.randf())
		var p := center.lerp(_project(Vector2(edge.x, edge.z)), ratio)
		var n := absf(sin(p.x * 0.009 + p.y * 0.012))
		if n > 0.43 or ratio > 0.67:
			var mark := _random.randf_range(1.2, 7.9)
			draw_line(p, p + Vector2(mark, -mark * 0.39), Color(0.29, 0.43, 0.43, 0.06 + n * 0.15), 0.62, true)
	for index in 152:
		var start := _shore[index]
		var finish := _inner[index]
		var normal := (finish - start).orthogonal().normalized()
		for hatch in 2:
			var p := start + normal * float(hatch) * 3.6
			var reach := p.lerp(finish, _random.randf_range(0.45, 1.24))
			draw_line(p, reach, Color(0.26, 0.39, 0.41, _random.randf_range(0.29, 0.50)), 0.78, true)
	for spread in [-3.0, -4.4, -6.3]:
		var line := _coast(spread)
		for index in line.size() - 1:
			if Vector2(342.0, 146.0).distance_to(line[index]) > 42.0 and index % 12 < 8:
				draw_line(line[index], line[index + 1], Color(0.48, 0.58, 0.53, 0.35), 0.72, true)


func _river() -> void:
	var banks: Array[PackedVector2Array] = [[], []]
	for row in 110:
		var z := lerpf(-27.1, 29.7, float(row) / 109.0)
		for side in 2:
			var p := Geography.river_point(z, -1.0 if side == 0 else 1.0)
			banks[side].append(_project(Vector2(p.x, p.z)))
	for row in 109:
		var t0 := minf(row, 109 - row) / 109.0
		var t1 := minf(row + 1, 108 - row) / 109.0
		var color0 := Color("#4e7077").lerp(Color("#8ba6a2"), smoothstep(0.0, 0.17, t0))
		var color1 := Color("#4e7077").lerp(Color("#8ba6a2"), smoothstep(0.0, 0.17, t1))
		draw_polygon(PackedVector2Array([banks[0][row], banks[1][row], banks[1][row + 1], banks[0][row + 1]]),
			PackedColorArray([color0, color0, color1, color1]))
		var ink := Color(0.24, 0.41, 0.45, smoothstep(0.0, 0.09, t0))
		for side in 2:
			draw_line(banks[side][row], banks[side][row + 1], ink, 1.25, true)
	for index in 150:
		var row := _random.randi_range(3, 107)
		var p := banks[0][row].lerp(banks[1][row], _random.randf_range(0.14, 0.80))
		var length := _random.randf_range(1.5, 11.0)
		draw_line(p, p + Vector2(length, length * 0.47), Color(0.83, 0.90, 0.86, 0.29), 0.65, true)
	# The planked bridge joins both ice banks at z=2.
	_structure(Vector2(17.50, 2.03), Vector2(9.10, 1.79), 0.0, OCHRE, false)
	for index in 18:
		var p := _project(Vector2(13.16 + index * 0.51, 1.15))
		draw_line(p, p + Vector2(0.0, 12.65), Color("#514d46"), 0.68, true)


func _groves() -> void:
	# Match the grove centres and extents in Winter._build_distance.
	var groves := [
		[Vector2(-18.5, 4.8), Vector2(3.0, 9.6), 26],
		[Vector2(-14.8, -13.0), Vector2(6.8, 3.2), 22],
		[Vector2(2.1, -15.5), Vector2(8.4, 4.0), 25],
		[Vector2(8.4, 22.0), Vector2(5.2, 3.4), 23],
		[Vector2(27.8, -7.0), Vector2(2.0, 6.5), 22],
		[Vector2(27.7, 11.2), Vector2(2.9, 5.2), 20],
	]
	for grove in groves:
		var trees: Array[Vector3] = []
		var radius: Vector2 = grove[1]
		var center: Vector2 = grove[0]
		for index: int in grove[2]:
			var position := center + Vector2(_random.randf_range(-radius.x, radius.x),
				_random.randf_range(-radius.y, radius.y))
			trees.append(Vector3(position.x, _random.randf_range(3.25, 6.4), position.y))
		trees.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
		for tree in trees:
			_tree(_project(Vector2(tree.x, tree.z)), tree.y)


func _tree(center: Vector2, height: float) -> void:
	var ink := Color("#56746e").lerp(Color("#385953"), _random.randf_range(0.20, 0.75))
	draw_line(center + Vector2(0.0, -height), center + Vector2(0.0, height * 0.42), ink, 1.1, true)
	for end in [0.35, 0.76, 1.13]:
		var peak := center + Vector2(0.0, height * (end - 1.1))
		var lower := peak + Vector2(0.0, height * 0.62)
		var grow: float = (end * 0.24 + 0.31) * height
		draw_colored_polygon(PackedVector2Array([peak, lower - Vector2(grow, 0.0), lower + Vector2(grow, 0.0)]), ink)
		draw_line(peak + Vector2(-0.24, 0.57), lower - Vector2(grow * 0.77, 0.43), Color("#afc2b0"), 0.75, true)


func _settlement() -> void:
	_track([Vector2(0.0, 25.5), Vector2(-0.42, 16.0), Vector2(0.0, 8.0),
		Vector2(0.2, 1.95), Vector2(-0.66, -2.02)], Color("#aa9777"), 4.0)
	_track([Vector2(-1.2, 3.1), Vector2(4.25, 2.4), Vector2(9.3, 2.0), Vector2(13.2, 2.0)], Color("#aa9777"), 3.2)
	_track([Vector2(-2.55, 3.65), Vector2(-4.7, -1.5), Vector2(-10.7, -3.8), Vector2(-13.3, -3.7),
		Vector2(-17.3, 8.5), Vector2(-22.65, 22.0)], Color("#9d9b83"), 2.2)
	var fence := Color("#626456")
	for line in [[Vector2(-2.22, 10.0), Vector2(-11.6, 10.0), Vector2(-11.6, -1.3)],
		[Vector2(-11.6, -6.4), Vector2(-11.6, -10.3), Vector2(-5.75, -10.3)],
		[Vector2(-2.85, -10.3), Vector2(11.6, -10.3), Vector2(11.6, 0.3)],
		[Vector2(11.6, 3.65), Vector2(11.6, 10.0), Vector2(2.22, 10.0)]]:
		_track(line, fence, 2.1)
		for p in line:
			draw_circle(_project(p), 2.4, fence, true, -1.0, true)
	_structure(Vector2(-0.8, -5.75), Vector2(9.85, 6.20), 0.0, Color("#927459"))
	_structure(Vector2(-9.1, -6.9), Vector2(4.8, 3.4) * 0.83, -0.15, Color("#637b74"))
	_structure(Vector2(7.25, -6.04), Vector2(5.0, 3.6) * 0.92, 0.24, Color("#966c60"))
	_structure(Vector2(-15.9, -6.5), Vector2(4.85, 3.4) * 0.89, -0.27, Color("#637b74"))
	_structure(Vector2(-5.85, 8.72), Vector2(2.7, 2.4), 0.0, Color("#917b63"))
	_structure(Vector2(-22.65, 22.0), Vector2(2.65, 4.6), 0.12, Color("#987b5f"), false)
	_structure(Vector2(0.0, 10.0), Vector2(4.1, 0.89), 0.0, OCHRE, false)


func _track(line: Array, color: Color, stroke: float) -> void:
	var path := PackedVector2Array()
	for world_point: Vector2 in line:
		path.append(_project(world_point))
	draw_polyline(path, color, stroke, true)


func _structure(center: Vector2, scale_m: Vector2, angle: float, color: Color, ridge := true) -> void:
	var extent := scale_m * METRE * 0.5
	var p := _project(center)
	var corners := PackedVector2Array()
	for c: Vector2 in [Vector2(-extent.x, -extent.y), Vector2(extent.x, -extent.y), extent, Vector2(-extent.x, extent.y)]:
		corners.append(p + c.rotated(angle))
	for index in corners.size():
		draw_line(corners[index] + Vector2(1.8, 2.5), corners[(index + 1) % 4] + Vector2(1.8, 2.5),
			Color(0.22, 0.29, 0.28, 0.46), 2.3, true)
	draw_colored_polygon(corners, color)
	if ridge:
		var a := p - Vector2(0.0, extent.y).rotated(angle)
		var b := p + Vector2(0.0, extent.y).rotated(angle)
		draw_colored_polygon(PackedVector2Array([corners[0], a, b, corners[3]]), color.lightened(0.23))
		draw_line(a, b, color.darkened(0.31), 0.92, true)
	_trace(corners, color.darkened(0.31), 1.0)


func _compass() -> void:
	var at := Vector2(756.0, 77.0)
	var lines := Color("#b7bbab")
	draw_arc(at, 27.5, 0.0, TAU, 48, Color("#6f8c8e"), 0.8, true)
	for index in 16:
		var arm := Vector2.from_angle(float(index) * TAU / 16.0)
		draw_line(at + arm * 24.0, at + arm * 28.0, lines, 0.9, true)
	for index in 4:
		var forward := Vector2.UP.rotated(PI * index * 0.5)
		var cross := forward.orthogonal() * 5.0
		var reach := 24.0 if index == 0 else 18.0
		draw_colored_polygon(PackedVector2Array([at + cross, at + forward * reach, at]), lines)
		draw_colored_polygon(PackedVector2Array([at - cross, at + forward * reach, at]), Color("#60878a"))
	draw_string(ThemeDB.fallback_font, at + Vector2(-5.0, -33.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, lines)


func _scale_bar() -> void:
	var at := Vector2(61.0, 564.0)
	var ink := Color("#adbbad")
	for mark in 3:
		var p := at + Vector2(METRE * 5.0 * mark, 0.0)
		draw_line(p, p + Vector2(0.0, -5.0), ink, 1.0, true)
	draw_line(at, at + Vector2(METRE * 10.0, 0.0), ink, 1.0, true)
	draw_string(ThemeDB.fallback_font, at + Vector2(-2.0, 18.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, ink)
	draw_string(ThemeDB.fallback_font, at + Vector2(57.0, 18.0), "10 m", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, ink)
