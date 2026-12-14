extends SceneTree
## Prepare fixed surfaces and joint meshes for the Android package.
const Geometry := preload("res://world/geometry.gd")
const Winter := preload("res://outpost/winter.gd")
const Architecture := preload("res://outpost/architecture.gd")
const Landscape := preload("res://outpost/landscape.gd")
const Coast := preload("res://outpost/skerries.gd")
const Sculpture := preload("res://characters/visuals/mesh.gd")
const Crew := preload("res://characters/visuals/crew.gd")
const Hands := preload("res://characters/defender/hands.gd")
const Cast := preload("res://characters/visuals/cast.gd")

const Wardrobe := preload("wardrobe.gd")

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	build.call_deferred()


func build() -> void:
	var outfits := ["traps/Liv", "traps/Tova", "wall/", "sleeves"]
	# Any resident can be reassigned to the barricade or a supply run.
	for resident: String in Cast.PEOPLE:
		outfits.append("wall/" + resident)
		outfits.append("runner/" + resident)
	var patterns := {}
	var wardrobe := Wardrobe.new()
	for key: String in outfits:
		patterns[key] = geometry(outfit(key), true)
		if patterns[key].is_empty():
			push_error("Missing clothing for " + key)
			quit(1)
			return
	var fabric := wardrobe.pack(patterns)
	if fabric.is_empty():
		push_error("Could not encode the cast's clothing")
		quit(1)
		return
	var coast := Coast.new()
	var meshes := patterns.duplicate()
	meshes.merge(fabric)
	var buildings := Architecture.mobile_buildings()
	meshes.merge(buildings)
	meshes.merge({
		"shelf": Landscape.island(), "rim": Landscape.bluffs(),
		"ice": Landscape.shoreline_ice(), "channel": Landscape.river(),
		"stones": Landscape.shore_stones(64491), "coast": coast.build(true)
	})
	for seed_value: int in Landscape.SPRUCE:
		meshes["spruce/"+str(seed_value)] = Landscape.pine(seed_value,1)
	coast.free()
	root.set_meta(Geometry.CACHE,meshes)
	var island := Winter.new()
	island._mobile = true
	root.add_child(island)
	meshes.shade = island.shade_map()
	var parcels: Array[String] = []
	parcels.assign(preload("res://world/territories.gd").catalog().keys())
	preload("res://world/settlements.gd").show_sites(island,parcels,"")
	for site: Node3D in island.get_node("Settlements").get_children():
		island.snow_shade.patch(site)
	island.set_landing(true,false)
	island.set_ridge(true,false)
	var store := preload("res://raids/night/storehouse.gd").new()
	island.add_child(store)
	store.build(island._materials)
	preload("res://raids/sites/davit.gd").prepare(island,island._materials)
	preload("res://raids/night/bundles.gd").prepare(island,island._materials)
	preload("res://world/scenery/postern.gd").prepare(island,island._materials)
	preload("res://world/scenery/catch.gd").prepare(island,island._materials)
	preload("res://world/scenery/smoker.gd").prepare(island,island._materials)
	preload("res://world/scenery/watchfire.gd").prepare(island,island._materials)
	preload("res://world/scenery/mill.gd").prepare(island,island._materials)
	preload("res://world/scenery/sawmill.gd").prepare(island,island._materials)
	preload("res://world/scenery/spillway.gd").prepare(island,island._materials)
	preload("res://world/scenery/foundry.gd").prepare(island,island._materials)
	preload("res://world/scenery/gangway.gd").prepare(island,island._materials)
	var litter := preload("res://world/scenery/litter.gd")
	preload("res://world/scenery/batch.gd").mount(island,island._materials,"Stretcher",litter.frame)
	var boards := preload("res://raids/night/posts.gd").new()
	island.add_child(boards)
	boards.configure(island)
	if not boards._intact or not store._whole or not island._gate_whole:
		push_error("Missing intact village buildings")
		quit(1)
		return
	island.free()
	for id in parcels:
		if id != "river" and not meshes.has("fittings/"+id):
			push_error("Missing settlement fittings for " + id)
			quit(1)
			return
	var bundle := Resource.new()
	bundle.set_meta("meshes", meshes)
	var file := OS.get_cmdline_user_args()[0]
	var error := ResourceSaver.save(bundle, file, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		quit(1)
		return
	var library: Dictionary = load(file).get_meta("meshes")
	root.set_meta(Geometry.CACHE, library)
	if not wardrobe.matches(library):
		push_error("Changed clothing colors")
		quit(1)
		return
	for key in meshes:
		if meshes[key] is ArrayMesh and not meshes[key].get_aabb().is_equal_approx(library[key].get_aabb()):
			push_error("Changed surface at " + str(key))
			quit(1)
			return
	for key in buildings:
		if not same_envelope(buildings[key], library[key]):
			push_error("Changed building surfaces for " + key)
			quit(1)
			return
	for key: String in outfits:
		var loaded := geometry(outfit(key))
		var original: Dictionary = patterns[key]
		if loaded.size() != original.size():
			push_error("Changed joint count for " + key)
			quit(1)
			return
		for path in original:
			if not loaded.has(path) or loaded[path] != library[key][path] or not loaded[path].get_aabb().is_equal_approx(original[path].get_aabb()):
				push_error("Changed clothing mesh at %s %s" % [key, path])
				quit(1)
				return
	quit()


func same_envelope(source: ArrayMesh, baked: ArrayMesh) -> bool:
	if source.get_surface_count() != baked.get_surface_count(): return false
	for i in source.get_surface_count():
		var slot := baked.surface_get_name(i)
		if slot.is_empty() or slot != source.surface_get_name(i) or baked.surface_get_material(i): return false
		if baked.surface_get_array_index_len(i) != source.surface_get_array_index_len(i): return false
	return true


func outfit(key: String) -> Node3D:
	if key == "sleeves": return Hands.new()
	var person := Crew.new()
	person.role = key.get_slice("/", 0)
	person.identity = key.get_slice("/", 1)
	return person


func geometry(actor: Node3D, strip_materials := false) -> Dictionary:
	root.add_child(actor)
	var meshes := {}
	for part: MeshInstance3D in actor.find_children("Mesh", "MeshInstance3D", true, false):
		var mesh := part.mesh as ArrayMesh
		if not mesh: continue
		var material := mesh.surface_get_material(0) as ShaderMaterial
		if not material or material.shader != Sculpture.GARMENT: continue
		var path := actor.get_path_to(part.get_parent())
		if "@" in str(path):
			push_error("Unstable joint path " + str(path))
			actor.free()
			return {}
		if strip_materials: mesh.surface_set_material(0, null)
		meshes[path] = mesh
	actor.free()
	return meshes
