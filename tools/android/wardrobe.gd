extends RefCounted
## Give each joint one mesh per cut. Different dyes use rows in a single
## lookup texture, preserving the original per-vertex shading and seams.

const WIDTH := 256
var _swatches: Array[Dictionary] = []
var _rows := {}
var _cuts := {}


func pack(patterns: Dictionary) -> Dictionary:
	for key: String in patterns:
		if key == "sleeves":
			for path in patterns[key]:
				patterns[key][path] = _lods(patterns[key][path])
			continue
		_rows[key] = _rows.size()
		for path in patterns[key]:
			var arrays: Array = patterns[key][path].surface_get_arrays(0)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			arrays[Mesh.ARRAY_COLOR] = null
			var data := var_to_bytes(arrays)
			var id := hash([path,hash(data)])
			while _cuts.has(id) and (_cuts[id].path != path or _cuts[id].data != data):
				id += 1
			if not _cuts.has(id):
				_cuts[id] = {"path":path, "data":data, "arrays":arrays, "uses":[]}
			_cuts[id].uses.append({"key":key, "path":path, "colors":colors})
	for cut: Dictionary in _cuts.values():
		var mesh := _make_cut(cut)
		if not mesh: return {}
		for item in cut.uses:
			patterns[item.key][item.path] = mesh
	_cuts.clear()
	if _swatches.is_empty(): return {}
	var rows := ceili(float(_swatches.size()) / WIDTH)
	var image := Image.create_empty(WIDTH, rows * _rows.size(), false, Image.FORMAT_RGBA8)
	for key in _rows:
		_rows[key] *= rows
	for i in _swatches.size():
		for key in _swatches[i]:
			image.set_pixel(i % WIDTH, _rows[key] + i / WIDTH, _swatches[i][key])
	return {"fabric":image, "dyes":_rows}


func _make_cut(cut: Dictionary) -> ArrayMesh:
	var samples := {}
	var colors: PackedColorArray = cut.uses[0].colors.duplicate()
	for i in colors.size():
		var same := true
		var variation := PackedInt32Array()
		for item in cut.uses:
			var color: Color = item.colors[i]
			if color != colors[i]: same = false
			variation.append(color.to_rgba32())
		if colors[i].a < 0.5: return null
		if same: continue
		if not samples.has(variation):
			samples[variation] = _swatches.size()
			var swatch := {}
			for item in cut.uses:
				swatch[item.key] = item.colors[i]
			_swatches.append(swatch)
		if _swatches.size() > WIDTH * WIDTH: return null
		var slot: int = samples[variation]
		# Alpha zero is an address. Alpha one stays a literal linear color.
		colors[i] = Color8(slot % WIDTH, slot / WIDTH, 0, 0)
	cut.arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cut.arrays)
	return _lods(result)


func _lods(mesh: ArrayMesh) -> ArrayMesh:
	if mesh.surface_get_array_index_len(0) < 900: return mesh
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	importer.generate_lods(60.0, 25.0, [])
	return importer.get_mesh() if importer.get_surface_lod_count(0) else mesh


func matches(library: Dictionary) -> bool:
	var image: Image = library.fabric
	for i in _swatches.size():
		for key in _swatches[i]:
			var actual := image.get_pixel(i % WIDTH, library.dyes[key] + i / WIDTH)
			if not actual.is_equal_approx(_swatches[i][key]): return false
	return true
