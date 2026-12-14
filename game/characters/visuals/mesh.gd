extends RefCounted
## Bake small costume details into one mesh per animated joint. Each joint can
## move independently without a separate draw call for every stitch and buckle.

const GARMENT = preload("res://characters/visuals/cloth.gdshader")
const WEAVE = preload("res://assets/textures/garments/weave.png")
enum Surface { PLAIN, WOOL, LEATHER, KNIT, METAL }
const FINISH: Array[Vector4] = [
	Vector4(0, 0, 0, 0.1), Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0.17),
	Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1),
]

class Batch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()

	func record(point: Vector3, normal: Vector3, tint: Color, finish: Vector4) -> void:
		vertices.append(point)
		normals.append(normal)
		colors.append(tint.srgb_to_linear())
		uv.append(Vector2(finish.x, finish.y))
		uv2.append(Vector2(finish.z, finish.w))

const Geometry := preload("res://world/geometry.gd")

var _pattern: Dictionary
var _dyed := false
var prepared: bool:
	get: return not _pattern.is_empty()
var _parts: Dictionary = {}
var _ball := SphereMesh.new()
var _cask := BoxMesh.new()
var _cloth: Material
var _textured := false

func _init(textured: bool = false, pattern := "") -> void:
	_pattern = Geometry.library().get(pattern, {}) if not pattern.is_empty() else {}
	_ball.radial_segments = 10 if textured else 12
	_ball.rings = 4 if textured else 6
	_textured = textured
	if textured:
		var clothing := ShaderMaterial.new()
		clothing.shader = preload("res://characters/visuals/mobile_cloth.gdshader") if OS.has_feature("mobile") else GARMENT
		clothing.set_shader_parameter("fiber_map", WEAVE)
		if prepared and OS.has_feature("mobile"):
			var library := Geometry.library()
			if library.has("dyes") and library.dyes.has(pattern):
				if not library.has("swatches"):
					library.swatches = ImageTexture.create_from_image(library.fabric)
				clothing.set_shader_parameter("swatches",library.swatches)
				clothing.set_shader_parameter("fabric_row",library.dyes[pattern])
				_dyed = true
		_cloth = clothing
	else:
		var matte := StandardMaterial3D.new()
		matte.vertex_color_use_as_albedo = true
		matte.roughness = 0.91
		_cloth = matte

static func joint(parent: Node3D, offset: Vector3, label: String) -> Node3D:
	var part := Node3D.new()
	part.name = label
	part.position = offset
	parent.add_child(part)
	return part

func oval(parent: Node3D, at: Vector3, size: Vector3, color: Color, tilt: Vector3 = Vector3.ZERO, surface := Surface.PLAIN) -> void:
	if prepared: return
	_emit(parent, _ball, Transform3D(Basis.from_euler(tilt).scaled_local(size), at), color, surface)

func box(parent: Node3D, at: Vector3, size: Vector3, color: Color, tilt: Vector3 = Vector3.ZERO, surface := Surface.PLAIN) -> void:
	if prepared: return
	_emit(parent, _cask, Transform3D(Basis.from_euler(tilt).scaled_local(size), at), color, surface)

func taper(parent: Node3D, a: Vector3, b: Vector3, base: float, tip: float, color: Color, sides: int = 9) -> void:
	if prepared: return
	var delta := b - a
	if delta.length_squared() < 0.000001:
		return
	var y := delta.normalized()
	var reference := Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
	var x := y.cross(reference).normalized()
	var z := x.cross(y).normalized()
	var shape := CylinderMesh.new()
	shape.bottom_radius = maxf(0.001, base)
	shape.top_radius = maxf(0.001, tip)
	shape.height = delta.length()
	shape.radial_segments = sides
	shape.rings = 0 if _textured else 1
	_emit(parent, shape, Transform3D(Basis(x, y, z), (a + b) * 0.5), color)

func strand(parent: Node3D, points: Array[Vector3], radius: float, tint: Color) -> void:
	if prepared: return
	for i in range(points.size() - 1):
		taper(parent, points[i], points[i + 1], radius, radius, tint, 5)

## Profile entries are height, radius X, radius Z. Centered about +Y.
func garment(parent: Node3D, origin: Vector3, profile: Array[Vector3], tint: Color, sides: int = 14) -> void:
	if prepared: return
	var target := _batch(parent)
	var start := target.vertices.size()
	for row in range(profile.size()):
		var profile_point := profile[row]
		var below := profile[maxi(0, row - 1)]
		var above := profile[mini(profile.size() - 1, row + 1)]
		var slope_x := (above.y - below.y) / maxf(0.01, above.x - below.x)
		var slope_z := (above.z - below.z) / maxf(0.01, above.x - below.x)
		for side in range(sides):
			var angle := TAU * float(side) / float(sides)
			var x := cos(angle)
			var z := sin(angle)
			var point := origin + Vector3(x * profile_point.y, profile_point.x, z * profile_point.z)
			var normal := Vector3(x, -slope_x * x * x - slope_z * z * z, z).normalized()
			var shade := 0.024 * maxf(0.0, -z) + 0.03 * float(row) / float(profile.size())
			target.record(point, normal, tint.lightened(shade), FINISH[Surface.PLAIN])
	for row in range(profile.size() - 1):
		for side in range(sides):
			var a := start + row * sides + side
			var b := start + row * sides + (side + 1) % sides
			var c := a + sides
			var d := b + sides
			target.indices.append_array(PackedInt32Array([a, b, c, b, d, c]))

## A shaped, continuous shell. Each row is height, width radius, depth radius,
## and depth offset. Small asymmetrical folds are baked into the silhouette.
func tailored(parent: Node3D, at: Vector3, profile: Array[Vector4], tint: Color,
		surface := Surface.WOOL, folds := 0.06, corner := 1.0, sides := 18) -> void:
	if prepared: return
	var batch := _batch(parent)
	var start := batch.vertices.size()
	for row in range(profile.size()):
		var p := profile[row]
		var below := profile[maxi(0, row - 1)]
		var above := profile[mini(profile.size() - 1, row + 1)]
		var rise := maxf(0.004, above.x - below.x)
		for slot in sides:
			var angle := TAU * float(slot) / sides
			var x := cos(angle)
			var z := sin(angle)
			var crease := sin(angle * 5.0 + p.x * 18.0) * 0.48
			crease += sin(angle * 3.0 - p.x * 23.0 + 1.2) * 0.52
			var fullness := 1.0 + folds * crease
			var px := signf(x) * pow(absf(x), corner)
			var pz := signf(z) * pow(absf(z), corner)
			var point := at + Vector3(px * p.y * fullness, p.x, p.w + pz * p.z * fullness)
			var dy := (above.y - below.y) * x * x + (above.z - below.z) * z * z
			var normal := Vector3(x, -(dy + (above.w - below.w) * z) / rise, z).normalized()
			var edge := tint.lerp(tint.darkened(0.20), clampf(0.35 - crease * 0.25, 0.0, 0.7))
			batch.record(point, normal, edge, FINISH[surface])
	# Light follows the cut and puckers of the sewn shell. A radial normal
	# would shade a wrinkled jacket exactly like a smooth plastic cylinder.
	for row in profile.size():
		var lower := maxi(0, row - 1)
		var upper := mini(profile.size() - 1, row + 1)
		for slot in sides:
			var previous := (slot + sides - 1) % sides
			var following := (slot + 1) % sides
			var around := batch.vertices[start + row * sides + following] - batch.vertices[start + row * sides + previous]
			var along := batch.vertices[start + upper * sides + slot] - batch.vertices[start + lower * sides + slot]
			var normal := along.cross(around)
			if normal.length_squared() > 0.0000000001:
				batch.normals[start + row * sides + slot] = normal.normalized()
	_ring_faces(batch, start, profile.size(), sides)


static func _ring_faces(batch: Batch, start: int, rows: int, sides: int) -> void:
	for row in range(rows - 1):
		for side in sides:
			var a := start + row * sides + side
			var b := start + row * sides + (side + 1) % sides
			batch.indices.append_array(PackedInt32Array([a, b, a + sides, b, b + sides, a + sides]))


func glow(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> void:
	var glass := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 1.45
	glass.mesh = _cask
	glass.material_override = material
	glass.position = at
	glass.scale = size
	parent.add_child(glass)

# The sewn-on pieces share the chest or head transform. Pack them with the
# garment once, while keeping moving braids, packs and tools independent.
func _sew() -> void:
	for joint: Node3D in _parts.keys():
		if joint.name not in [&"Gaiter",&"ScarfRoll",&"StormHood",&"WatchCap",&"FieldPatch",
				&"Patrol",&"ChestPocketL",&"ChestPocketR"]: continue
		var cloth := _batch(joint.get_parent())
		var trim: Batch = _parts[joint]
		var offset := cloth.vertices.size()
		var basis := joint.transform.basis.inverse().transposed()
		cloth.vertices.append_array(joint.transform * trim.vertices)
		for normal in trim.normals: cloth.normals.append((basis*normal).normalized())
		for index in trim.indices: cloth.indices.append(offset+index)
		cloth.colors.append_array(trim.colors)
		cloth.uv.append_array(trim.uv)
		cloth.uv2.append_array(trim.uv2)
		_parts.erase(joint)

func bake(root: Node3D = null) -> void:
	if prepared:
		for path: NodePath in _pattern:
			_mount(root.get_node(path), _pattern[path])
		return
	if root and _textured: _sew()
	for parent: Node3D in _parts:
		var batch: Batch = _parts[parent]
		var fields: Array = []
		fields.resize(Mesh.ARRAY_MAX)
		fields[Mesh.ARRAY_VERTEX] = batch.vertices
		fields[Mesh.ARRAY_NORMAL] = batch.normals
		fields[Mesh.ARRAY_COLOR] = batch.colors
		fields[Mesh.ARRAY_INDEX] = batch.indices
		if _textured:
			fields[Mesh.ARRAY_TEX_UV] = batch.uv
			fields[Mesh.ARRAY_TEX_UV2] = batch.uv2
		var art := ArrayMesh.new()
		art.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fields)
		_mount(parent, art)
	_parts.clear()


func _mount(parent: Node3D, art: ArrayMesh) -> void:
	var display := MeshInstance3D.new()
	if _dyed:
		display.material_override = _cloth
	elif art.surface_get_material(0) == null:
		art.surface_set_material(0, _cloth)
	display.name = "Mesh"
	display.mesh = art
	parent.add_child(display)

func _batch(parent: Node3D) -> Batch:
	if not _parts.has(parent):
		_parts[parent] = Batch.new()
	return _parts[parent] as Batch

func _emit(parent: Node3D, mesh: Mesh, transform: Transform3D, tint: Color, surface := Surface.PLAIN) -> void:
	var batch := _batch(parent)
	var fields := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = fields[Mesh.ARRAY_VERTEX]
	var directions: PackedVector3Array = fields[Mesh.ARRAY_NORMAL]
	var triangles: PackedInt32Array = fields[Mesh.ARRAY_INDEX]
	var normal_matrix := transform.basis.inverse().transposed()
	var base := batch.vertices.size()
	for i in range(positions.size()):
		var point := transform * positions[i]
		var normal := (normal_matrix * directions[i]).normalized()
		var height := clampf(0.5 + directions[i].y * 0.5, 0.0, 1.0)
		batch.record(point, normal, tint.lightened(0.04 * height), FINISH[surface])
	for value: int in triangles:
		batch.indices.append(base + value)
