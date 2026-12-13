extends RefCounted
## Repeated ironwork, boards and stones share geometry inside small culling cells.
## The original leaf nodes stay available to scene scripts. Physics belongs to their parents.

const Architecture := preload("res://outpost/architecture.gd")
const Geometry := preload("res://world/geometry.gd")
const WATCH_SKY := "res://assets/textures/watch-sky.jpg"

var _forest: Array[Dictionary] = []
var _crown_meshes: Dictionary = {}
var _needles: Dictionary = {}
var _crown_material: StandardMaterial3D
var _night_sky: PanoramaSkyMaterial
var _night_sea: PlaneMesh
var _sea_surface: StandardMaterial3D
var _day_sea: Mesh
var _day_surface: Material


func spruce(variant: int, detailed := false) -> ArrayMesh:
	if detailed:
		if not _needles.has(variant):
			_needles[variant] = preload("res://outpost/landscape.gd").pine([39167,21740,68741][variant],2)
		return _needles[variant]
	if not _crown_meshes.has(variant):
		_crown_meshes[variant] = _spruce_crown(variant)
	return _crown_meshes[variant]


func register_spruce(instances: MultiMesh, variant: int) -> void:
	_forest.append({"instances":instances, "variant":variant})


func set_detail(compact: bool, night: bool, sea: MeshInstance3D, environment: Environment) -> void:
	for stand in _forest:
		stand.instances.mesh = spruce(stand.variant, not compact and not night)
	if not _day_sea:
		_day_sea = sea.mesh
		_day_surface = sea.material_override
	if not compact and not night:
		sea.mesh = _day_sea
		sea.material_override = _day_surface
		return
	if not _night_sky:
		_night_sky = PanoramaSkyMaterial.new()
		_night_sky.panorama = load(WATCH_SKY)
		_night_sea = PlaneMesh.new()
		_night_sea.size = _day_sea.size
		_night_sea.subdivide_depth = 5
		_night_sea.subdivide_width = 5
		_sea_surface = StandardMaterial3D.new()
		_sea_surface.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_sea_surface.albedo_color = Color("#516a78")
		_sea_surface.roughness = 1.0
		_sea_surface.metallic_specular = 0.0
	if night: environment.sky.sky_material = _night_sky
	sea.mesh = _night_sea
	sea.material_override = _sea_surface


func _spruce_crown(variant: int) -> ArrayMesh:
	if not _crown_material:
		_crown_material = StandardMaterial3D.new()
		_crown_material.albedo_texture = load("res://assets/textures/watch-spruce.png")
		_crown_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_crown_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_crown_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_crown_material.alpha_scissor_threshold = 0.26
		_crown_material.roughness = 1.0
		_crown_material.metallic_specular = 0.0
	# Orthogonal views baked from the same seed preserve the original needle outline.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_crown_material)
	for face in 2:
		var across := Vector3.RIGHT if face == 0 else Vector3.FORWARD
		var corners := [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]
		for corner: Vector2 in corners:
			surface.set_uv(Vector2((variant + corner.x) / 3.0,(face + corner.y) / 2.0))
			surface.set_normal((Vector3.UP + across * (corner.x - 0.5) * 1.28).normalized())
			surface.add_vertex(across * ((corner.x - 0.5) * 0.8) + Vector3.UP * (1.035-corner.y*1.08))
	return surface.commit()


# Keep the original colliders and moving parts. A breakable assembly can
# swap the single intact mesh for its separate boards on the first hit.
static func fittings(site: Node3D, palette: Dictionary, key: String, moving: Array = []) -> MeshInstance3D:
	var library := Geometry.library()
	var finish := {}
	for name: String in Architecture.PAINT:
		finish[palette[name]] = name
	var parts: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in site.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible or mesh.mesh is not PrimitiveMesh: continue
		if mesh.get_child_count() > 0 or mesh in moving: continue
		if finish.has(mesh.get_active_material(0)):
			parts.append(mesh)
	if parts.is_empty(): return null
	if not library.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var inverse := site.global_transform.affine_inverse()
		var base := 0
		for part in parts:
			var id: String = finish[part.get_active_material(0)]
			var pose := inverse*part.global_transform
			var normal_matrix := pose.basis.inverse().transposed()
			var arrays := part.mesh.surface_get_arrays(0)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var kind := Architecture.MeshBatch.finish(id)
			var scale_uv := Vector2(pose.basis.x.length(), pose.basis.y.length())
			var offset := Vector2(pose.origin.x,pose.origin.z)*0.41
			for i in positions.size():
				var n := (normal_matrix*normals[i]).normalized()
				surface.set_normal(n)
				surface.set_color(Architecture.PAINT[id])
				surface.set_uv(coords[i]*scale_uv+offset)
				surface.set_uv2(Vector2(kind,n.y))
				surface.add_vertex(pose*positions[i])
			if arrays[Mesh.ARRAY_INDEX] == null:
				for i in positions.size(): surface.add_index(base+i)
			else:
				for i: int in arrays[Mesh.ARRAY_INDEX]: surface.add_index(base+i)
			base += positions.size()
		library[key] = surface.commit()
	var combined := MeshInstance3D.new()
	combined.name = "Fittings"
	combined.mesh = library[key]
	combined.material_override = palette.facade
	site.add_child(combined)
	for part in parts: part.hide()
	return combined


static func batch(winter: Node3D, moving: Array[Node3D], palette: Dictionary) -> void:
	var parts: Array[Node] = []
	for branch in ["Lodge","Palisade","FrozenRiver","Bearicado","WorkingYard"]:
		var group := winter.get_node(branch) as Node3D
		fittings(group,palette,"fixed/"+branch,moving)
		parts.append_array(group.find_children("*","MeshInstance3D",true,false))
	_batch_parts(winter,parts,moving)


# Keep moving assemblies separate so the batch inherits its pivot. Direct
# children exclude the handles and ropes that animate under their own nodes.
static func rigid(parent: Node3D, recursive := false) -> void:
	var parts: Array[Node] = parent.find_children("*","MeshInstance3D",true,false) if recursive else parent.get_children()
	_batch_parts(parent,parts,[])


static func _batch_parts(winter: Node3D, parts: Array[Node], moving: Array[Node3D]) -> void:
	var geometry := {}
	var buckets := {}
	var inverse := winter.global_transform.affine_inverse()
	for node in parts:
		var part := node as MeshInstance3D
		if not part: continue
		if not part.visible or part in moving or part.get_child_count() > 0 or part.material_override == null:
			continue
		var source := part.mesh
		var kind: String
		var scale: Vector3
		if source is BoxMesh:
			kind = "board"
			scale = source.size
			if not geometry.has(kind): geometry[kind] = BoxMesh.new()
		elif source is SphereMesh:
			kind = "round/%d/%d" % [source.radial_segments, source.rings]
			scale = Vector3(source.radius * 2.0, source.height, source.radius * 2.0)
			if not geometry.has(kind):
				var oval := SphereMesh.new()
				oval.radial_segments = source.radial_segments
				oval.rings = source.rings
				geometry[kind] = oval
		elif source is CylinderMesh:
			var r: float = maxf(source.top_radius, source.bottom_radius)
			# The bark shader uses local dimensions to place end grain.
			if part.has_meta("bark"): r = 1.0
			if r < 0.0001: continue
			kind = "log/%d/%d/%.5f/%.5f" % [source.radial_segments,source.rings,source.top_radius / r,source.bottom_radius / r]
			scale = Vector3(r,source.height,r)
			if not geometry.has(kind):
				var log_mesh := CylinderMesh.new()
				log_mesh.top_radius = source.top_radius / r
				log_mesh.bottom_radius = source.bottom_radius / r
				log_mesh.height = 1.0
				log_mesh.radial_segments = source.radial_segments
				log_mesh.rings = source.rings
				geometry[kind] = log_mesh
		else:
			continue
		var pose := inverse * part.global_transform
		pose.basis = pose.basis.scaled_local(scale)
		var cell := Vector2i(floori((pose.origin.x+8.0) /16.0), floori((pose.origin.z+8.0)/16.0))
		var key := "%s/%s/%s/%s/%s" % [kind,part.material_override.get_instance_id(),part.cast_shadow,part.layers,cell]
		if not buckets.has(key):
			buckets[key] = {"mesh":geometry[kind],"leaves":[],"poses":[]}
		buckets[key].leaves.append(part)
		buckets[key].poses.append(pose)
	var batches := Node3D.new()
	batches.name = "SceneryInstances"
	winter.add_child(batches)
	for group: Dictionary in buckets.values():
		var leaves: Array = group.leaves
		if leaves.size() < 2: continue
		var origin: MeshInstance3D = leaves[0]
		var batch_mesh := MultiMesh.new()
		batch_mesh.transform_format = MultiMesh.TRANSFORM_3D
		batch_mesh.mesh = group.mesh
		batch_mesh.instance_count = leaves.size()
		for index in leaves.size():
			batch_mesh.set_instance_transform(index,group.poses[index])
			leaves[index].hide()
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = batch_mesh
		inst.material_override = origin.material_override
		inst.cast_shadow = origin.cast_shadow
		inst.layers = origin.layers
		batches.add_child(inst)
