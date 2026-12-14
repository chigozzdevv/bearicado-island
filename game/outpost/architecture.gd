extends RefCounted
## Builds the village envelopes from batched stone, timber and layered slate.
## Construction coordinates are in metres. Window and door apertures are cut into the siding.

const Geometry := preload("res://world/geometry.gd")
const WINTER_PANORAMA := "res://assets/textures/winter-sky.hdr"
# The phone mesh stores the finish in its vertices, leaving only the lit
# windows separate from the rest of each building.
const PAINT := {
	"wood": Color("#75513a"), "red_boards": Color("#923c2e"), "blue_boards": Color("#24545c"),
	"log": Color("#775d48"), "dark": Color("#402a22"), "pale": Color("#ad8e6c"),
	"stone": Color("#b6b2ab"), "blue_stone": Color("#8e9a9e"), "rock": Color("#7f898c"),
	"slate": Color("#9b9190"), "iron": Color("#363837"), "cut": Color("#aa8060"),
	"rime": Color("#bce0ec"), "mortar": Color("#55514b"), "cloth": Color("#bd7540"),
	"river_cloth": Color("#568695"), "track": Color("#8b9db1"), "snow": Color("#dceaf1"),
}
const WOOD := ["wood","red_boards","blue_boards","log","dark","pale"]
const STONE := ["stone","blue_stone","rock"]
const LODGE_WIDTH := 8.90
const LODGE_DEPTH := 5.34
const LODGE_DOOR := Rect2(-1.02, 0.35, 1.42, 2.12)
const CABIN_WIDTH := [4.56, 4.50, 4.81]
const CABIN_DEPTH := [2.99, 3.18, 3.31]
const CABIN_EAVE := [2.52, 2.71, 2.62]
const CABIN_DOOR := [Rect2(-1.36, 0.22, 1.08, 1.93), Rect2(0.02, 0.24, 1.02, 1.96),
	Rect2(-1.18, 0.20, 2.02, 2.10)]

const GLAZING := """
shader_type spatial;
render_mode unshaded;

uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform float sky_yaw;
uniform float room_light;
uniform float drapes;

void fragment() {
	vec3 view_dir = normalize(VIEW);
	vec2 falloff = min(UV, vec2(1.0) - UV);
	float frame = smoothstep(0.001, 0.075, min(falloff.x, falloff.y));
	float warp = sin(UV.y * 13.0 + UV.x * 3.0) * 0.016 + sin(UV.x * 22.0) * 0.008;
	vec3 old_glass = normalize(NORMAL + TANGENT * warp + BINORMAL * warp * 0.70);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-view_dir, old_glass);
	float azimuth = (atan(ray.x, ray.z) - sky_yaw) / TAU + 0.5;
	float elevation = ray.y;
	vec2 panorama = vec2(azimuth, acos(clamp(max(0.045, ray.y), -1.0, 1.0)) / PI);
	vec3 environment = textureLod(sky_panorama, panorama, 1.3).rgb;
	float clouds = dot(environment, vec3(0.2126, 0.7152, 0.0722));
	clouds = clouds / (0.55 + clouds);
	float ridge = -0.095 + sin(azimuth * TAU * 4.0) * 0.044 + sin(azimuth * TAU * 7.0) * 0.018;
	float sky = smoothstep(ridge - 0.032, ridge + 0.052, elevation);
	vec3 sky_color = vec3(0.13, 0.23, 0.34) + vec3(0.34, 0.39, 0.43) * clouds;
	vec3 reflection = mix(vec3(0.031, 0.055, 0.082), sky_color, sky);
	float fresnel = 0.20 + 0.57 * pow(1.0 - clamp(dot(old_glass, view_dir), 0.0, 1.0), 2.2);

	// The fabric and room sit behind the glass, so their apparent position shifts with the view.
	vec2 room_uv = UV - vec2(dot(view_dir, TANGENT), dot(view_dir, BINORMAL)) * 0.20;
	float side = min(room_uv.x + 0.026, 0.96 - room_uv.x);
	float drape_fold = (room_uv.y - 0.40) * 4.8;
	float curtain_edge = 0.207 - 0.091 * exp(-drape_fold * drape_fold);
	float fabric = (1.0 - smoothstep(curtain_edge - 0.011, curtain_edge + 0.015, side)) * drapes;
	float crease = sin(room_uv.x * 122.0 + room_uv.y * 7.0);
	float fold = 0.45 + 0.55 * crease * crease;
	vec2 lamp_offset = (room_uv - vec2(0.67, 0.35)) * vec2(3.4, 4.3);
	float lamp = exp(-dot(lamp_offset, lamp_offset));
	float shelf_shadow = 0.47 + 0.53 * smoothstep(0.075, 0.22, room_uv.y);
	vec3 interior = vec3(0.020, 0.026, 0.032) + vec3(0.32, 0.15, 0.055) * lamp * room_light * shelf_shadow;
	vec3 linen = vec3(0.15, 0.130, 0.113) * (fold + 0.37 * lamp * room_light);
	interior = mix(interior, linen, fabric * 0.69);

	float cold_edge = min(falloff.x * 1.5, falloff.y);
	float fern = sin(UV.y*89.0 + sin(UV.x*47.0))*sin(UV.x*69.0 - UV.y*13.0);
	vec3 ice = vec3(0.16, 0.222, 0.28) * (1.0 - smoothstep(0.0,0.09+0.052*fern,cold_edge));
	interior += vec3(1.91,0.74,0.16) * room_light * (0.48 + lamp) * (1.0 - 0.70 * fabric) * shelf_shadow;
	ALBEDO = (mix(interior, reflection, fresnel) + ice) * mix(0.54, 1.0, frame);
}
"""

class MeshBatch:
	var surfaces: Dictionary = {}
	var materials: Dictionary
	var mobile: bool
	var _relief := PackedByteArray()

	func _init(palette: Dictionary, compact := false) -> void:
		materials = palette
		mobile = compact

	static func finish(key: String) -> float:
		if key in WOOD: return 1.0
		if key in STONE: return 2.0
		if key == "slate": return 3.0
		if key == "snow": return 4.0
		return 0.0

	func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3,
			uv_scale := Vector2.ONE, uv_offset := Vector2.ZERO, close_only := false) -> void:
		var joined := mobile and PAINT.has(key)
		var slot := "facade" if joined else key
		var surface: SurfaceTool = surfaces.get(slot)
		if surface == null:
			surface = SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[slot] = surface
		if joined:
			_relief.append(int(close_only))
			surface.set_color(PAINT[key])
			surface.set_uv2(Vector2(finish(key),clampf(outward.normalized().y,-1.0,1.0)))
		var vertices := [a, b, c, d]
		var uv := [uv_offset, uv_offset + Vector2(0.0, uv_scale.y), uv_offset + uv_scale,
			uv_offset + Vector2(uv_scale.x, 0.0)]
		var order: Array[int] = [0, 1, 2, 0, 2, 3]
		if (b - a).cross(c - a).dot(outward) > 0.0:
			order = [0, 2, 1, 0, 3, 2]
		for point in order:
			surface.set_smooth_group(-1)
			surface.set_uv(uv[point])
			surface.add_vertex(vertices[point])

	func box(frame: Transform3D, center: Vector3, size: Vector3, key: String, uv_offset := Vector2.ZERO, shallow := false) -> void:
		var r := size * 0.5
		var ll := frame * (center + Vector3(-r.x, -r.y, r.z))
		var ul := frame * (center + Vector3(-r.x, r.y, r.z))
		var ur := frame * (center + Vector3(r.x, r.y, r.z))
		var lr := frame * (center + Vector3(r.x, -r.y, r.z))
		var offset := frame.basis * Vector3(0.0, 0.0, -size.z)
		quad(key, ll, ul, ur, lr, frame.basis.z, Vector2(size.x, size.y), uv_offset)
		quad(key, lr + offset, ur + offset, ul + offset, ll + offset, -frame.basis.z, Vector2(size.x, size.y), uv_offset, shallow)
		quad(key, lr + offset, ur + offset, ur, lr, frame.basis.x, Vector2(size.z, size.y), uv_offset, shallow)
		quad(key, ll, ul, ul + offset, ll + offset, -frame.basis.x, Vector2(size.z, size.y), uv_offset, shallow)
		quad(key, ul, ul + offset, ur + offset, ur, frame.basis.y, Vector2(size.x, size.z), uv_offset, shallow)
		quad(key, ll + offset, ll, lr, lr + offset, -frame.basis.y, Vector2(size.x, size.z), uv_offset, shallow)

	func beam(a: Vector3, b: Vector3, width: Vector2, key: String) -> void:
		var course := b - a
		var axes := Basis(Quaternion(Vector3.UP, course.normalized()))
		box(Transform3D(axes, (a + b) * 0.5), Vector3.ZERO, Vector3(width.x, course.length(), width.y), key)

	func mesh() -> ArrayMesh:
		var shape := ArrayMesh.new()
		for key in surfaces:
			var surface: SurfaceTool = surfaces[key]
			surface.generate_normals()
			if key != "facade": surface.generate_tangents()
			if mobile: surface.index()
			if key == "facade" and _relief.has(1):
				# At range the plank edges and bevels are subpixel. Share the
				# original vertices so the roof, apertures and grain stay aligned.
				var arrays := surface.commit_to_arrays()
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var distant := PackedInt32Array()
				for i in _relief.size():
					if _relief[i] == 0:
						distant.append_array(indices.slice(i*6, i*6+6))
				shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.065: distant})
			else:
				surface.commit(shape)
			var slot := shape.get_surface_count() - 1
			if not materials.is_empty(): shape.surface_set_material(slot, materials.get(key, materials["wood"]))
			shape.surface_set_name(slot, key)
		return shape

	func bake(parent: Node3D) -> void:
		var model := MeshInstance3D.new()
		model.name = "Envelope"
		model.mesh = mesh()
		parent.add_child(model)


static func mobile_buildings() -> Dictionary:
	var meshes := {"lodge": _lodge_mesh(true)}
	for variant in CABIN_WIDTH.size():
		var siding := "red_boards" if variant == 1 else "blue_boards"
		meshes[_cabin_key(variant, siding)] = _cabin_mesh(variant, siding, true)
	return meshes


static func _cabin_key(variant: int, siding: String) -> String:
	return "cabin/%d/%s" % [variant, siding]


static func lodge(parent: Node3D, palette: Dictionary, mobile := OS.has_feature("mobile")) -> Node3D:
	var house := _node(parent, "Lodge", Vector3(-0.8, 0.0, -5.75))
	_envelope(house, Geometry.shape("lodge", _lodge_mesh.bind(mobile)), palette)
	_collider(house, Vector3(0.0, 1.57, 0.0), Vector3(LODGE_WIDTH, 3.14, LODGE_DEPTH))
	var porch_front := LODGE_DEPTH * 0.5 + 1.38
	_collider(house, Vector3(0, 0.188, porch_front - 0.68), Vector3(4.91, 0.412, 1.36))
	for side in [-1.0, 1.0]:
		_collider(house, Vector3(side * 2.22, 1.25, porch_front - 0.13), Vector3(0.165, 2.50, 0.165))
		_collider(house, Vector3(side * 2.22, 0.66, porch_front - 0.69), Vector3(0.105, 0.58, 1.28))
	_stoop_collision(house, LODGE_DOOR.get_center().x, porch_front + 0.255, 2.02, 0.61, 0.392)
	return house


static func _lodge_mesh(mobile: bool) -> ArrayMesh:
	var batch := MeshBatch.new({}, mobile)
	var width := LODGE_WIDTH
	var depth := LODGE_DEPTH
	var eave := 3.17
	var peak := 5.02
	var front := _facade(0.0, Vector3(0.0, 0.0, depth * 0.5))
	var doorway := LODGE_DOOR
	var left := Rect2(-3.80, 1.10, 1.31, 1.22)
	var right := Rect2(1.54, 1.18, 1.53, 1.13)
	_foundation(batch, width, depth, 0.36)
	_wall(batch, front, width, 0.34, eave, "log", [doorway, left, right], false)
	_window(batch, front, left, false)
	_window(batch, front, right, true)
	_door(batch, front, doorway, "blue_boards", false)
	var back := _facade(PI, Vector3(0.0, 0.0, -depth * 0.5))
	var rear_window := Rect2(-0.74, 1.45, 1.39, 0.88)
	_wall(batch, back, width, 0.34, eave, "log", [rear_window], false)
	_window(batch, back, rear_window, false)
	for side in [-1.0, 1.0]:
		var flank := _facade(side * PI * 0.5, Vector3(side * width * 0.5, 0.0, 0.0))
		var opening := Rect2(-0.63, 1.33, 1.17, 1.01)
		_wall(batch, flank, depth, 0.34, eave - 0.04, "log", [opening], false)
		_window(batch, flank, opening, side > 0.0)
		for z in [-1.0, 1.0]:
			batch.box(Transform3D.IDENTITY, Vector3(side * (width * 0.5 - 0.025), 1.74, z * depth * 0.5),
				Vector3(0.26, 2.81, 0.25), "pale")
	_gable(batch, front, width, eave, peak, "wood")
	_gable(batch, back, width, eave, peak, "wood")
	_roof(batch, width * 0.5, depth * 0.5 + 0.47, eave, peak, 0.47, 0.16)
	_chimney(batch, Vector3(2.14, 4.87, -0.90), 0.76, 1.52)
	_lodge_porch(batch, depth * 0.5, doorway.get_center().x)
	return batch.mesh()


static func cabin(parent: Node3D, label: String, at: Vector3, yaw: float, siding: String,
		size: float, palette: Dictionary, mobile := OS.has_feature("mobile")) -> Node3D:
	var house := _node(parent, label, at)
	house.rotation.y = yaw
	house.scale = Vector3.ONE * size
	var variant := 0 if label == "NetMenders" else (1 if label == "Watchkeepers" else 2)
	_envelope(house, Geometry.shape(_cabin_key(variant, siding), _cabin_mesh.bind(variant, siding, mobile)), palette)
	var depth: float = CABIN_DEPTH[variant]
	var eave: float = CABIN_EAVE[variant]
	var doorway: Rect2 = CABIN_DOOR[variant]
	_collider(house, Vector3(0.0, eave * 0.49, 0.0), Vector3(CABIN_WIDTH[variant], eave, depth))
	_stoop_collision(house, doorway.get_center().x, depth * 0.5 + 0.25, doorway.size.x, 0.56, doorway.position.y)
	return house


static func _cabin_mesh(variant: int, siding: String, mobile: bool) -> ArrayMesh:
	var batch := MeshBatch.new({}, mobile)
	var width: float = CABIN_WIDTH[variant]
	var depth: float = CABIN_DEPTH[variant]
	var eave: float = CABIN_EAVE[variant]
	var peak: float = [3.62, 4.17, 3.63][variant]
	var front := _facade(0.0, Vector3(0.0, 0.0, depth * 0.5))
	var doorway: Rect2 = CABIN_DOOR[variant]
	var opening: Rect2 = [Rect2(0.43, 0.95, 1.21, 1.05), Rect2(-1.61, 1.09, 1.14, 1.11),
		Rect2(1.10, 1.12, 0.58, 0.81)][variant]
	var board_batten := variant != 0
	_foundation(batch, width, depth, 0.24)
	_wall(batch, front, width, 0.24, eave, siding, [doorway, opening], board_batten)
	_door(batch, front, doorway, "log", variant == 2)
	_window(batch, front, opening, variant != 2)
	var back := _facade(PI, Vector3(0.0, 0.0, -depth * 0.5))
	_wall(batch, back, width, 0.24, eave, siding, [], board_batten)
	for side in [-1.0, 1.0]:
		var flank := _facade(side * PI * 0.5, Vector3(side * width * 0.5, 0.0, 0.0))
		var flank_window := Rect2(-0.48, 1.13, 0.88, 0.91)
		_wall(batch, flank, depth, 0.24, eave - 0.03, siding, [flank_window], board_batten)
		_window(batch, flank, flank_window, false)
		for z in [-1.0, 1.0]:
			batch.box(Transform3D.IDENTITY, Vector3(side * width * 0.5, eave * 0.55, z * depth * 0.5),
				Vector3(0.17, eave * 0.9, 0.16), "pale")
	_gable(batch, front, width, eave, peak, siding)
	_gable(batch, back, width, eave, peak, siding)
	_roof(batch, width * 0.5, depth * 0.5 + 0.28, eave, peak, 0.35, 0.30 + variant * 0.19)
	if variant != 2:
		_chimney(batch, Vector3(0.90 if variant == 1 else -1.05, peak - 0.18, -0.66), 0.52, 0.93)
	_stoop(batch, doorway.get_center().x, depth * 0.5, doorway.size.x + 0.22, doorway.position.y)
	return batch.mesh()


static func _envelope(house: Node3D, mesh: ArrayMesh, palette: Dictionary) -> void:
	if not palette.has("pane"):
		_add_glazing(palette, house.get_world_3d().environment)
	var model := MeshInstance3D.new()
	model.name = "Envelope"
	model.mesh = mesh
	for index in mesh.get_surface_count():
		model.set_surface_override_material(index, palette[mesh.surface_get_name(index)])
	house.add_child(model)


static func _add_glazing(palette: Dictionary, environment: Environment) -> void:
	var shader := Shader.new()
	shader.code = GLAZING
	var reflection: Texture2D
	var yaw := 0.0
	if environment and environment.sky and environment.sky.sky_material is PanoramaSkyMaterial:
		reflection = environment.sky.sky_material.panorama
		yaw = environment.sky_rotation.y
	else:
		reflection = load("res://assets/textures/watch-sky.jpg" if OS.has_feature("mobile") else WINTER_PANORAMA) as Texture2D
	palette["pane"] = _pane(shader, reflection, yaw, 0.86, 1.0)
	palette["pane_dim"] = _pane(shader, reflection, yaw, 0.24, 0.0)


static func _pane(shader: Shader, reflection: Texture2D, yaw: float, glow: float, drapes: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("sky_panorama", reflection)
	material.set_shader_parameter("sky_yaw", yaw)
	material.set_shader_parameter("room_light", glow)
	material.set_shader_parameter("drapes", drapes)
	return material


static func _foundation(b: MeshBatch, width: float, depth: float, height: float) -> void:
	b.box(Transform3D.IDENTITY, Vector3(0.0, height * 0.5, 0.0), Vector3(width + 0.11, height, depth + 0.09), "mortar")
	for side in [-1.0, 1.0]:
		var face := _facade(0.0 if side > 0 else PI, Vector3(0.0, 0.0, side * (depth * 0.5 + 0.06)))
		_masonry(b, face, width + 0.26, height, 0.5)
		var flank := _facade(side * PI * 0.5, Vector3(side * (width * 0.5 + 0.06), 0.0, 0.0))
		_masonry(b, flank, depth + 0.12, height, 1.4)


static func _masonry(b: MeshBatch, frame: Transform3D, width: float, height: float, seed_value: float,
		bottom: float = 0.0, row_count: int = 2) -> void:
	var course := height / float(row_count)
	for row in row_count:
		var cursor := -width * 0.5
		while cursor < width * 0.5 - 0.068:
			var length := clampf(0.50 + sin(cursor * 2.81 + row * 1.17 + seed_value) * 0.19, 0.23, width)
			var end := minf(width * 0.5, cursor + length)
			var stone_center := Vector3((end + cursor) * 0.5, bottom + (float(row) + 0.5) * course,
				cos(cursor * 2.14 + row) * 0.011)
			var size := Vector3(end - cursor - 0.018, course - 0.019, 0.10 + sin(cursor * 2.71 + row) * 0.028)
			_stone(b, frame, stone_center, size, "stone" if row % 2 == 0 or cursor > 0.35 else "blue_stone")
			cursor = end


static func _stone(b: MeshBatch, frame: Transform3D, center: Vector3, size: Vector3, key: String) -> void:
	var r := size * 0.5
	var corner := minf(0.039, minf(r.x, r.y) * 0.42)
	var shell: Array[Vector2] = [Vector2(-r.x, -r.y), Vector2(-r.x, r.y), Vector2(r.x, r.y), Vector2(r.x, -r.y)]
	var face: Array[Vector2] = [Vector2(-r.x + corner, -r.y + corner), Vector2(-r.x + corner, r.y - corner),
		Vector2(r.x - corner, r.y - corner), Vector2(r.x - corner, -r.y + corner)]
	var ramp: Array[Vector3] = []
	var lip: Array[Vector3] = []
	var uvs := Vector2(size.x, size.y)
	for index in 4:
		ramp.append(frame * (center + Vector3(shell[index].x, shell[index].y, -r.z * 0.22)))
		lip.append(frame * (center + Vector3(face[index].x, face[index].y, r.z)))
	b.quad(key, lip[0], lip[1], lip[2], lip[3], frame.basis.z, uvs, Vector2(center.x * 0.89, center.y))
	var facing := [-frame.basis.x, frame.basis.y, frame.basis.x, -frame.basis.y]
	for index in 4:
		var next := (index + 1) % 4
		b.quad(key, ramp[index], ramp[next], lip[next], lip[index], facing[index] + frame.basis.z, uvs,
			Vector2(center.x, center.y), true)


static func _wall(b: MeshBatch, frame: Transform3D, width: float, floor: float, top: float,
		siding: String, openings: Array, vertical: bool) -> void:
	# Keep sky and bright snow from showing through seams between raised boards.
	var cuts: Array[float] = [floor, top]
	for opening: Rect2 in openings:
		for y in [opening.position.y, opening.end.y]:
			if y > floor and y < top and not cuts.has(y): cuts.append(y)
	cuts.sort()
	for i in range(1, cuts.size()):
		var low := cuts[i-1]
		var high := cuts[i]
		for span in _subtract_openings(Vector2(-width*.5,width*.5), openings, (low+high)*.5):
			b.quad("dark", frame*Vector3(span.x,low,0), frame*Vector3(span.x,high,0),
				frame*Vector3(span.y,high,0), frame*Vector3(span.y,low,0), frame.basis.z,
				Vector2(span.y-span.x, high-low))
	if vertical:
		var mapped: Array = []
		for hole: Rect2 in openings:
			mapped.append(Rect2(hole.position.y, hole.position.x, hole.size.y, hole.size.x))
		var turned := Transform3D(Basis(frame.basis.y, frame.basis.x, frame.basis.z), frame.origin)
		_courses(b, turned, Vector2(floor, top), Vector2(-width * 0.5, width * 0.5), mapped, siding, true)
	else:
		_courses(b, frame, Vector2(-width * 0.5, width * 0.5), Vector2(floor, top), openings, siding, false)
	b.box(frame, Vector3(0.0, floor + 0.038, 0.028), Vector3(width, 0.10, 0.16), "dark")
	b.box(frame, Vector3(0.0, top - 0.062, 0.049), Vector3(width, 0.155, 0.17), "wood")


static func _courses(b: MeshBatch, frame: Transform3D, across: Vector2, height: Vector2, openings: Array,
		siding: String, vertical: bool) -> void:
	var spacing := 0.185 if vertical else (0.267 if siding == "log" else 0.202)
	var lower := height.x
	var course := 0
	while lower < height.y - 0.015:
		var upper := minf(lower + spacing, height.y)
		var cuts: Array[float] = [lower, upper]
		for hole: Rect2 in openings:
			for level in [hole.position.y, hole.end.y]:
				if level > lower and level < upper:
					cuts.append(level)
		cuts.sort()
		for index in range(1, cuts.size()):
			var a := cuts[index - 1]
			var z := cuts[index]
			if z - a < 0.004:
				continue
			var clear := _subtract_openings(across, openings, (a + z) * 0.5)
			for span: Vector2 in clear:
				var board_frame := frame * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3((span.x + span.y) * 0.5, (a + z) * 0.5, 0.015))
				var extent := 0.13 if siding == "log" else 0.060
				var relief := 0.009 * sin(2.44 * course + span.x)
				b.box(board_frame, Vector3(0,0,relief), Vector3(z - a - 0.002, span.y - span.x, extent),
					siding, Vector2(cos(course * 1.41) * 0.43, span.x * 0.67 + course * 0.19), true)
				if vertical and index == 1:
					b.box(board_frame, Vector3(-(z - a) * 0.44, 0.0, 0.045),
						Vector3(0.030, span.y - span.x, 0.043), siding, Vector2.ZERO, true)
				elif not vertical and index == 1:
					b.box(board_frame, Vector3(-(z - a) * 0.44, 0.0, 0.057 if siding == "log" else 0.027),
						Vector3(0.035, span.y - span.x, 0.042 if siding == "log" else 0.038), siding, Vector2.ZERO, true)
		lower = upper
		course += 1


static func _subtract_openings(horizontal: Vector2, holes: Array, height: float) -> Array[Vector2]:
	var spans: Array[Vector2] = [horizontal]
	for hole: Rect2 in holes:
		if height <= hole.position.y or height >= hole.end.y:
			continue
		var next: Array[Vector2] = []
		for span in spans:
			if span.y <= hole.position.x or span.x >= hole.end.x:
				next.append(span)
			else:
				if hole.position.x - span.x > 0.012:
					next.append(Vector2(span.x, hole.position.x))
				if span.y - hole.end.x > 0.012:
					next.append(Vector2(hole.end.x, span.y))
		spans = next
	return spans


static func _gable(b: MeshBatch, frame: Transform3D, width: float, eave: float, peak: float, siding: String) -> void:
	var vent := Rect2(-0.37, eave + (peak - eave) * 0.45 - 0.19, 0.74, 0.37)
	var holes := [vent] if peak - eave > 1.36 else []
	b.quad("dark", frame * Vector3(-width * 0.5, eave - 0.032, -0.098),
		frame * Vector3(-0.035, peak - 0.013, -0.098),
		frame * Vector3(0.035, peak - 0.013, -0.098),
		frame * Vector3(width * 0.5, eave - 0.032, -0.098), frame.basis.z, Vector2(width, peak - eave))
	var bottom := eave - 0.03
	while bottom < peak - 0.02:
		var top := minf(bottom + 0.17, peak - 0.016)
		for hole: Rect2 in holes:
			for border in [hole.position.y, hole.end.y]:
				if border > bottom + 0.003 and border < top:
					top = border
		var lower_width := width * 0.5 * (peak - bottom) / (peak - eave)
		var upper_width := width * 0.5 * (peak - top) / (peak - eave)
		var spans := _subtract_openings(Vector2(-lower_width, lower_width), holes, (bottom + top) * 0.5)
		for span in spans:
			var upper_left := maxf(span.x, -upper_width)
			var upper_right := minf(span.y, upper_width)
			var a := frame * Vector3(span.x, bottom, 0.060)
			var c := frame * Vector3(upper_right, top - 0.002, 0.050)
			var d := frame * Vector3(span.y, bottom, 0.060)
			var e := frame * Vector3(upper_left, top - 0.002, 0.050)
			b.quad(siding, d, a, e, c, frame.basis.z, Vector2(top - bottom, span.y - span.x),
				Vector2(bottom, sin(bottom * 18.3) * 0.33))
		bottom = top
	if not holes.is_empty():
		var center := vent.get_center()
		b.box(frame, Vector3(0.0, center.y, -0.030), Vector3(vent.size.x + 0.12, vent.size.y + 0.12, 0.086), "dark")
		for side in [-1.0, 1.0]:
			b.box(frame, Vector3(side * 0.382, center.y, 0.050), Vector3(0.092, 0.48, 0.103), "pale")
			b.box(frame, Vector3(0.0, center.y + side * 0.196, 0.055), Vector3(0.81, 0.080, 0.104), "pale")
		var louvers := frame * Transform3D(Basis(Vector3.RIGHT, -0.30), Vector3(0.0, center.y, 0.021))
		for slat in 4:
			b.box(louvers, Vector3(0.0, (slat - 1.5) * 0.082, 0.0), Vector3(0.70, 0.046, 0.059), "wood")


static func _window(b: MeshBatch, frame: Transform3D, hole: Rect2, shutters: bool) -> void:
	var center := hole.get_center()
	var w := hole.size.x
	var h := hole.size.y
	var trim := 0.103 if h > 0.68 else 0.059
	b.box(frame, Vector3(center.x, center.y, -0.175), Vector3(w + 0.03, h + 0.03, 0.058), "dark")
	var lower := hole.position + Vector2(0.015, 0.018)
	var upper := hole.end - Vector2(0.015, 0.018)
	var glass_depth := -0.105
	b.quad("pane" if shutters else "pane_dim",
		frame * Vector3(lower.x, lower.y, glass_depth),
		frame * Vector3(lower.x, upper.y, glass_depth),
		frame * Vector3(upper.x, upper.y, glass_depth),
		frame * Vector3(upper.x, lower.y, glass_depth), frame.basis.z)
	for side in [-1.0, 1.0]:
		var x: float = center.x + side * (w * 0.5 + 0.002)
		var y: float = center.y + side * (h * 0.5 - 0.004)
		b.box(frame, Vector3(x, center.y, -0.013), Vector3(trim, h + trim, 0.222), "wood")
		b.box(frame, Vector3(center.x, y, -0.014), Vector3(w + trim * 1.85, trim, 0.222), "dark")
		var stop_x: float = x - side * trim * 0.45
		var stop_y: float = y - side * trim * 0.45
		b.box(frame, Vector3(stop_x, center.y, -0.067), Vector3(0.037, h - trim, 0.063), "dark")
		b.box(frame, Vector3(center.x, stop_y, -0.067), Vector3(w - trim, 0.037, 0.063), "dark")
		for end in [-1.0, 1.0]:
			b.box(frame, Vector3(x, center.y + end * (h * 0.5 - trim), 0.102), Vector3(0.014, 0.014, 0.013), "iron")
	var nx := 3 if w > 1.38 else 2
	for column in range(1, nx):
		var x := hole.position.x + float(column) * w / nx
		b.box(frame, Vector3(x, center.y, -0.045), Vector3(0.055, h, 0.098), "dark")
		b.box(frame, Vector3(x - 0.012, center.y, 0.006), Vector3(0.016, h - trim, 0.018), "wood")
	if h > 0.69:
		b.box(frame, Vector3(center.x, center.y - 0.018, -0.041), Vector3(w, 0.053, 0.103), "dark")
		b.box(frame, Vector3(center.x, center.y - 0.004, 0.011), Vector3(w - trim, 0.016, 0.017), "wood")
	b.beam(frame * Vector3(center.x - w * 0.5 - 0.1, hole.position.y - 0.049, 0.105),
		frame * Vector3(center.x + w * 0.5 + 0.1, hole.position.y - 0.049, 0.105),
		Vector2(0.075, 0.30), "pale")
	_sill_snow(b, frame, hole)
	if shutters:
		for side in [-1.0, 1.0]:
			var x: float = center.x + side * (w * 0.5 + 0.22)
			var swung := frame * Transform3D(Basis(Vector3.UP, -side * 0.23), Vector3(x, center.y, 0.143))
			for plank in 3:
				b.box(swung, Vector3(-0.108 + plank * 0.105, 0.0, 0.0),
					Vector3(0.100, h * 1.03, 0.051), "blue_boards")
			for latch in [-0.32, 0.32]:
				b.box(swung, Vector3(0.0, h * latch, 0.031), Vector3(0.315, 0.067, 0.050), "wood")
				b.box(swung, Vector3(-side * 0.113, h * latch, 0.064), Vector3(0.016, 0.016, 0.022), "iron")


static func _sill_snow(b: MeshBatch, frame: Transform3D, hole: Rect2) -> void:
	var start := hole.position.x - 0.056
	var y := hole.position.y
	var inner_z := 0.074
	for index in 10:
		var a := float(index) / 10.0
		var end := float(index + 1) / 10.0
		var x0 := start + a * (hole.size.x * 0.79)
		var x1 := start + end * (hole.size.x * 0.79)
		var z0 := inner_z + sin(a * PI) * (0.11 + 0.041 * sin(a * 16.0))
		var z1 := inner_z + sin(end * PI) * (0.11 + 0.041 * sin(end * 16.0))
		var height := y + 0.004 + sin(a * 7.2) * 0.005
		b.quad("snow", frame * Vector3(x0, height, inner_z), frame * Vector3(x0, y - 0.009, z0 + 0.006),
			frame * Vector3(x1, y - 0.009, z1 + 0.006), frame * Vector3(x1, height, inner_z),
			Vector3.UP, Vector2(x1 - x0, 0.15), Vector2(x0, inner_z))


static func _door(b: MeshBatch, frame: Transform3D, hole: Rect2, key: String, double: bool) -> void:
	var center := hole.get_center()
	var w := hole.size.x
	var h := hole.size.y
	# Keep the backer behind the boards so only the narrow joints show through.
	b.box(frame, Vector3(center.x, center.y, -0.108), Vector3(w, h, 0.14), "dark")
	var number := 12 if double else 7
	for plank in number:
		var x := hole.position.x + (float(plank) + 0.5) * w / number
		b.box(frame, Vector3(x, center.y, -0.031), Vector3(w / number - 0.011, h - 0.047, 0.067), key,
			Vector2(plank * 0.17, 0.12))
	for side in [-1.0, 1.0]:
		b.box(frame, Vector3(center.x + side * (w * 0.5 + 0.024), center.y, 0.070),
			Vector3(0.139, h + 0.10, 0.17), "dark")
		var hinge_x: float = center.x + side * (w * 0.5 - 0.147)
		for ly in [0.26, 0.77]:
			var hinge := Vector3(hinge_x-side*0.045, hole.position.y+h*ly, 0.036)
			b.box(frame, hinge, Vector3(0.36,0.072,0.045), "iron")
			for dx in [-0.13,0.13]:
				b.box(frame, hinge+Vector3(dx,0,0.029), Vector3(0.026,0.026,0.018), "cut")
	b.box(frame, Vector3(center.x, hole.end.y + 0.029, 0.052), Vector3(w + 0.28, 0.139, 0.169), "pale")
	var latch := Vector3(center.x + (0.17 if double else w * 0.33), center.y - 0.05, 0.033)
	b.box(frame, latch,Vector3(0.089,0.23,0.051),"iron")
	b.box(frame, latch + Vector3(0,0.041,0.044),Vector3(0.043,0.043,0.092),"cut")
	for i in 10:
		var a := TAU*i/10.0
		var c := TAU*(i+1)/10.0
		var hub := latch + Vector3(0,-0.024,0.079)
		b.beam(frame*(hub+Vector3(sin(a),cos(a),0)*0.069),
			frame*(hub+Vector3(sin(c),cos(c),0)*0.069),Vector2(0.018,0.017),"iron")
	b.box(frame, Vector3(center.x, hole.position.y + 0.014, 0.109), Vector3(w + 0.15, 0.069, 0.29), "stone")


static func _roof(b: MeshBatch, half_span: float, depth: float, wall_top: float, peak: float,
		overhang: float, variation: float) -> void:
	var width := half_span + overhang
	var eave := wall_top - overhang * (peak - wall_top) / half_span
	var slope := Vector2(width, peak - eave).length()
	for side in [-1.0, 1.0]:
		var normal := Vector3(side * (peak - eave), width, 0.0).normalized()
		_roof_face(b, "dark", side, width, eave, peak, 0.0, 1.0, -depth, depth, -0.065, -0.065, normal)
		_roof_face(b, "dark", side, width, eave, peak, 0.0, 1.0, -depth, depth, -0.101, -0.101, -normal)
		var courses := ceili(slope / 0.36)
		for course in courses:
			var from := float(course) / courses
			var end := minf(1.0, from + 1.17 / courses)
			var cursor := -depth - (0.23 if course % 2 else 0.0)
			while cursor < depth - 0.05:
				var advance := 0.46 + sin(cursor * 4.64 + course * 1.35) * 0.047
				var left := maxf(-depth, cursor + 0.008)
				var right := minf(depth, cursor + advance - 0.008)
				if right - left > 0.025:
					var lift := 0.031 + cos(cursor * 7.4 + course) * 0.009
					_roof_face(b, "slate", side, width, eave, peak, from, end, left, right, lift, lift - 0.02, normal)
					var drip_left := _roof_point(side, width, eave, peak, from, left, lift)
					var drip_right := _roof_point(side, width, eave, peak, from, right, lift)
					b.quad("slate", drip_left - Vector3.UP * 0.028, drip_left, drip_right,
						drip_right - Vector3.UP * 0.028, Vector3(side, -0.1, 0.0), Vector2(right - left, 0.028), Vector2.ZERO, true)
				cursor += advance
		for end in [-depth, depth]:
			var bottom := Vector3(side * width, eave - 0.045, end)
			var crest := Vector3(0.0, peak - 0.012, end)
			b.beam(bottom, crest, Vector2(0.185, 0.18), "dark")
			b.beam(bottom + Vector3(0.0, 0.045, signf(end) * 0.085),
				crest + Vector3(0.0, 0.045, signf(end) * 0.085), Vector2(0.077, 0.074), "pale")
			var ledge := Vector3(0,0.126,signf(end)*0.072)
			_cornice(b,bottom+ledge,crest+ledge,Vector3.BACK*signf(end),variation+side,0.16)
		b.beam(Vector3(side * (width + 0.026), eave - 0.087, -depth),
			Vector3(side * (width + 0.026), eave - 0.055, depth), Vector2(0.112, 0.09), "iron")
		_roof_snow(b, side, width, depth, eave, peak, variation, normal)
		var lip := Vector3(side*(width+0.02),eave+0.01,0)
		_cornice(b,lip+Vector3.FORWARD*depth,lip+Vector3.BACK*depth,Vector3.RIGHT*side,variation,0.105)
	for index in range(ceili(depth * 2.0 / 0.39)):
		var z := -depth + index * 0.39 + 0.19
		b.box(Transform3D.IDENTITY, Vector3(0.0, peak + 0.041, z), Vector3(0.20, 0.09, 0.41), "slate")
	var pipe_x := width - 0.34
	b.beam(Vector3(width + 0.028, eave - 0.09, depth - 0.36),
		Vector3(pipe_x, eave - 0.34, depth - 0.36), Vector2(0.062, 0.057), "iron")
	b.beam(Vector3(pipe_x, eave - 0.34, depth - 0.36), Vector3(pipe_x, 0.42, depth - 0.36),
		Vector2(0.061, 0.061), "iron")


## Wind scours the exposed fascia but builds a rounded lip above it. Drips
## collect at the low points. All facets go into the existing envelope batch.
static func _cornice(b: MeshBatch, a: Vector3, end: Vector3, out: Vector3, phase: float, height: float) -> void:
	var steps := ceili(a.distance_to(end)/(0.31 if b.mobile else 0.19))
	var previous: Array[Vector3] = []
	for i in steps+1:
		var u := float(i)/steps
		var pos := a.lerp(end,u)
		var s := i*0.64 + phase*23.3
		var roll := 0.81 + 0.21*sin(s) + 0.14*sin(1.98*s)
		var h := height*roll
		var lip := pos+out*(0.06+roll*0.054)
		var profile: Array[Vector3] = [pos-out*0.26, pos-out*0.14+Vector3.UP*h,
			pos+out*0.043+Vector3.UP*h,lip+Vector3.UP*h*0.48,
			lip-Vector3.UP*0.026, pos-Vector3.UP*0.04]
		if i>0:
			for k in 5:
				var face := Vector3.UP if k<2 else (Vector3.DOWN if k==4 else out)
				b.quad("snow", previous[k],previous[k+1],profile[k+1],profile[k],face)
			if sin(0.78*s+phase)>0.67 and roll>0.70:
				_icicle(b,lip-out*0.021,0.12+0.24*absf(sin(s*4.1)))
				_icicle(b,lip-out*0.021+(a-end).normalized()*0.064,0.082+0.076*absf(cos(s*2.9)))
		previous = profile


static func _icicle(b: MeshBatch, lip: Vector3, length: float) -> void:
	var tip := lip + Vector3(0.009,-length,-0.012)
	for edge in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*edge/5.0)
		var c := Vector3.RIGHT.rotated(Vector3.UP,TAU*(edge+1)/5.0)
		var root := length*0.066+0.009
		b.quad("rime",lip+a*root,lip+c*root,tip+c*0.003,tip+a*0.003,a+c)


static func _roof_point(side: float, width: float, eave: float, peak: float, run: float, z: float,
		lift: float) -> Vector3:
	return Vector3(side * width * (1.0 - run), lerpf(eave, peak, run) + lift, z)


static func _roof_face(b: MeshBatch, key: String, side: float, width: float, eave: float,
		peak: float, from: float, end: float, left: float, right: float, lip: float, crest: float, normal: Vector3) -> void:
	b.quad(key, _roof_point(side, width, eave, peak, from, left, lip),
		_roof_point(side, width, eave, peak, end, left, crest),
		_roof_point(side, width, eave, peak, end, right, crest),
		_roof_point(side, width, eave, peak, from, right, lip), normal,
		Vector2(right - left, (end - from) * Vector2(width, peak - eave).length()),
		Vector2(left, from * width))


static func _roof_snow(b: MeshBatch, side: float, width: float, depth: float, eave: float,
		peak: float, variation: float, normal: Vector3) -> void:
	var count := ceili(depth * 2.0 / 0.31)
	var previous: Array[Vector3] = []
	for index in count + 1:
		var z := lerpf(-depth + 0.045, depth - 0.073, float(index) / count)
		var roll := sin(z * 1.48 + variation * 8.1) * 0.14 + sin(z * 3.61 - side) * 0.055
		var tuck := 0.085 if index == 0 or index == count else 0.0
		var lip := clampf(0.27 + side * 0.096 + tuck + roll, 0.11, 0.63)
		var drift := 0.099 + sin(z * 1.7 + variation * 12.0) * 0.026
		var points: Array[Vector3] = [
			_roof_point(side, width, eave, peak, lip, z, 0.026),
			_roof_point(side, width, eave, peak, lip + 0.02, z, drift * 0.71),
			_roof_point(side, width, eave, peak, lip + 0.073, z, drift),
			_roof_point(side, width, eave, peak, 0.78, z, drift + 0.019),
			_roof_point(side, width, eave, peak, 1.0, z, 0.135),
		]
		if index > 0:
			for band in 4:
				var run_length := (points[band] - points[band + 1]).length()
				b.quad("snow", previous[band], previous[band + 1], points[band + 1], points[band], normal,
					Vector2(z - previous[band].z, run_length), Vector2(previous[band].z, points[band].x))
		previous = points


static func _chimney(b: MeshBatch, center: Vector3, width: float, height: float) -> void:
	b.box(Transform3D.IDENTITY, center, Vector3(width, height, width), "mortar")
	for index in 4:
		var angle := index * PI * 0.5
		var face_origin := center + Vector3(sin(angle), 0.0, cos(angle)) * width * 0.5
		_masonry(b, _facade(angle, face_origin), width + 0.07, height, index + 0.5,
			-height * 0.5, ceili(height / 0.205))
	var top := center + Vector3.UP * (height * 0.5)
	b.box(Transform3D.IDENTITY, top, Vector3(width + 0.172, 0.136, width + 0.172), "blue_stone")
	b.box(Transform3D.IDENTITY, top + Vector3.UP * 0.069, Vector3(width * 0.53, 0.024, width * 0.51), "iron")
	for side in [-1.0, 1.0]:
		b.box(Transform3D.IDENTITY, top + Vector3(side * width * 0.39, 0.078, 0.021),
			Vector3(width * 0.21, 0.06, width * 0.90), "snow")


static func _lodge_porch(b: MeshBatch, wall_z: float, door_x: float) -> void:
	var back := wall_z + 0.015
	var outer := wall_z + 1.38
	var top := 0.35
	b.box(Transform3D.IDENTITY, Vector3(0.0, 0.18, (back + outer) * 0.5), Vector3(4.82, 0.28, 1.28), "dark")
	for plank in 22:
		b.box(Transform3D.IDENTITY, Vector3(-2.36 + plank * 0.224, top, (back + outer) * 0.5),
			Vector3(0.213, 0.088, 1.34), "wood", Vector2(plank * 0.10, 0.0))
	for side in [-1.0, 1.0]:
		var x: float = side * 2.22
		b.box(Transform3D.IDENTITY, Vector3(x, 0.22, outer - 0.10), Vector3(0.39, 0.44, 0.37), "stone")
		b.beam(Vector3(x, 0.35, outer - 0.13), Vector3(x, 2.47, outer - 0.13), Vector2(0.154, 0.163), "pale")
		b.beam(Vector3(x, 1.91, outer - 0.13), Vector3(x - side * 0.47, 2.42, outer - 0.13),
			Vector2(0.123, 0.106), "wood")
		b.beam(Vector3(x, 0.91, back + 0.18), Vector3(x, 0.91, outer - 0.13), Vector2(0.102, 0.105), "wood")
		for z in [back + 0.44, back + 0.73]:
			b.beam(Vector3(x, 0.40, z), Vector3(x, 0.90, z), Vector2(0.061, 0.062), "pale")
	b.beam(Vector3(-2.53, 2.44, outer - 0.13), Vector3(2.53, 2.44, outer - 0.13), Vector2(0.173, 0.155), "dark")
	var porch_normal := Vector3(0.0, outer - back, 0.46).normalized()
	for index in 15:
		var x0 := -2.57 + float(index) * 0.344
		var x1 := x0 + 0.333
		b.beam(Vector3(x0 + 0.13, 2.92, back), Vector3(x0 + 0.13, 2.49, outer + 0.11),
			Vector2(0.094, 0.12), "wood")
		b.quad("slate", Vector3(x0, 2.56, outer + 0.12), Vector3(x0, 3.015, back),
			Vector3(x1, 3.015, back), Vector3(x1, 2.56, outer + 0.12), porch_normal,
			Vector2(x1 - x0, outer - back), Vector2(x0, 0.0))
	_porch_drift(b, back, outer + 0.12, porch_normal)
	_cornice(b,Vector3(-2.57,2.574,outer+0.11),Vector3(2.57,2.574,outer+0.11),Vector3.BACK,0.44,0.134)
	b.beam(Vector3(-2.59, 2.52, outer + 0.10), Vector3(2.59, 2.52, outer + 0.10), Vector2(0.11, 0.09), "dark")
	_stoop(b, door_x, outer, 1.93, top + 0.042)


static func _porch_drift(b: MeshBatch, wall: float, eave: float, normal: Vector3) -> void:
	var previous: Array[Vector3] = []
	for index in 26:
		var x := lerpf(-2.48, 2.48, float(index) / 25.0)
		var run := 0.51 + sin(x * 2.62) * 0.12 + sin(x * 4.05 + 0.8) * 0.07
		var edge := Vector3(x, lerpf(3.015, 2.56, run), lerpf(wall, eave, run))
		var crest := Vector3(x, 3.13, wall + 0.011)
		var bank := edge.lerp(crest, 0.13)
		bank.y += 0.027
		var vertices := [edge + Vector3.UP * 0.009, bank, crest]
		if index > 0:
			for band in 2:
				b.quad("snow", previous[band], previous[band + 1], vertices[band + 1], vertices[band], normal,
					Vector2(x - previous[band].x, (vertices[band] - vertices[band + 1]).length()),
					Vector2(x, vertices[band].z))
		previous.assign(vertices)


static func _stoop(b: MeshBatch, x: float, z: float, width: float, rise: float) -> void:
	b.box(Transform3D.IDENTITY, Vector3(x, rise * 0.18, z + 0.28), Vector3(width + 0.09, rise * 0.36, 0.58), "blue_stone")
	b.box(Transform3D.IDENTITY, Vector3(x, rise * 0.55, z + 0.18), Vector3(width, rise * 0.39, 0.38), "stone")
	b.box(Transform3D.IDENTITY, Vector3(x, rise * 0.88, z + 0.085), Vector3(width, rise * 0.24, 0.23), "stone")
	b.box(Transform3D.IDENTITY, Vector3(x - width * 0.38, rise * 0.765, z + 0.265),
		Vector3(width * 0.20, 0.030, 0.147), "snow")


static func _stoop_collision(house: Node3D, x: float, z: float, width: float, run: float, rise: float) -> void:
	var step := _collider(house, Vector3(x, rise * 0.5 - 0.04, z), Vector3(width, 0.074, Vector2(run, rise).length()))
	step.rotation.x = atan2(rise, run)


static func _collider(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	var collision := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	collision.shape = cube
	body.add_child(collision)
	parent.add_child(body)
	return body


static func _node(parent: Node3D, label: String, position: Vector3) -> Node3D:
	var house := Node3D.new()
	house.name = label
	house.position = position
	parent.add_child(house)
	return house


static func _facade(yaw: float, origin: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), origin)
