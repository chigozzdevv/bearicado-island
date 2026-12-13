@tool
extends EditorScenePostImport

# Each bear receives its coat at spawn. Keeping the embedded material also
# loads the desktop surface maps on phones before the first bear appears.
func _post_import(scene: Node) -> Object:
	for body: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for index in body.mesh.get_surface_count():
			body.mesh.surface_set_material(index, null)
		if body.name == "Grizzly":
			body.set_meta("mobile_coat", _compact(body))
	return scene


# Skinning transforms every vertex, even when the renderer selects a cheaper
# index buffer. Rebuild the first distance mesh with only its referenced vertices.
func _compact(body: MeshInstance3D) -> ArrayMesh:
	var source := body.mesh.surface_get_arrays(0)
	var poses := []
	poses.resize(body.skin.get_bind_count())
	poses.fill(Transform3D.IDENTITY)
	# Simplify the open silhouette. Closed lips share positions but must
	# remain independently skinned throughout a snarl.
	for i in poses.size():
		if body.skin.get_bind_name(i) == &"Jaw":
			var bind := body.skin.get_bind_pose(i)
			poses[i] = bind.affine_inverse() * Transform3D(Basis(Vector3.RIGHT,-0.56), Vector3.ZERO) * bind
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, source)
	importer.generate_lods(60.0, 25.0, poses)
	if importer.get_surface_lod_count(0) == 0: return body.mesh
	source[Mesh.ARRAY_INDEX] = importer.get_surface_lod_indices(0, 0)
	var compact := SurfaceTool.new()
	compact.create_from_arrays(source)
	compact.deindex()
	compact.index()
	importer.clear()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, compact.commit_to_arrays())
	importer.generate_lods(60.0, 25.0, poses)
	return importer.get_mesh()
