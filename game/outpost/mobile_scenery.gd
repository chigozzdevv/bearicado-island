extends RefCounted
## Repeated ironwork, boards and stones share geometry inside small culling cells.
## The original leaf nodes stay available to scene scripts. Physics belongs to their parents.

const Architecture := preload("res://outpost/architecture.gd")
const Geometry := preload("res://world/geometry.gd")
const WATCH_SKY := "res://assets/textures/watch-sky.jpg"

# Keep the original colliders and moving parts. A breakable assembly can
# swap the single intact mesh for its separate boards on the first hit.
static func fittings(site: Node3D, palette: Dictionary, key: String) -> MeshInstance3D:
	var library := Geometry.library()
	var finish := {}
	for name: String in Architecture.PAINT:
		finish[palette[name]] = name
	for name: String in ["ember","core"]:
		if palette.has(name): finish[palette[name]] = name
	var parts: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in site.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible or mesh.mesh is not PrimitiveMesh: continue
		if mesh.get_child_count() > 0: continue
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
			var glow := id in ["ember","core"]
			var kind := 6. if glow else Architecture.MeshBatch.finish(id)
			var color: Color = palette[id].albedo_color if glow else Architecture.PAINT[id]
			if glow: color.a = .5
			var scale_uv := Vector2(pose.basis.x.length(), pose.basis.y.length())
			var offset := Vector2(pose.origin.x,pose.origin.z)*0.41
			for i in positions.size():
				var n := (normal_matrix*normals[i]).normalized()
				surface.set_normal(n)
				surface.set_color(color)
				# Keep the flame's local height and a phase for each lantern.
				var tex := Vector2(positions[i].y*scale_uv.y,offset.x+offset.y) if glow else coords[i]*scale_uv+offset
				surface.set_uv(tex)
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


static func batch(winter: Node3D, palette: Dictionary) -> void:
	var parts: Array[Node] = []
	for branch in ["Lodge","Palisade","FrozenRiver","Bearicado","WorkingYard"]:
		var group := winter.get_node(branch) as Node3D
		fittings(group,palette,"fixed/"+branch)
		parts.append_array(group.find_children("*","MeshInstance3D",true,false))
	_batch_parts(winter,parts)


# Keep moving assemblies separate so the batch inherits its pivot. Direct
# children exclude the handles and ropes that animate under their own nodes.
static func rigid(parent: Node3D, recursive := false) -> void:
	var parts: Array[Node] = parent.find_children("*","MeshInstance3D",true,false) if recursive else parent.get_children()
	_batch_parts(parent,parts)


static func _batch_parts(winter: Node3D, parts: Array[Node]) -> void:
	var geometry := {}
	var buckets := {}
	var inverse := winter.global_transform.affine_inverse()
	for node in parts:
		var part := node as MeshInstance3D
		if not part: continue
		if not part.visible or part.get_child_count() > 0 or part.material_override == null:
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
