extends Node3D
## Draw real mobile surfaces under the loading art. The first sight of a bear
## or a change of kit should never be the first time its shader runs.

const Pelt := preload("res://raids/night/pack/pelt.gd")
const RIVER := preload("res://assets/materials/mobile_river.gdshader")
const TIMBER := preload("res://assets/materials/mobile_log.gdshader")
var _samples: Dictionary = {}


# Give the renderer a few related programs at a time. On a cold cache the
# driver can block an entire frame while linking every material in a view.
const PREVIEW_LAYER := 20


func present(village: Node3D, camera: Camera3D, progress: Callable) -> void:
	var winter := village.get_node("Winter")
	var mask := camera.cull_mask
	camera.cull_mask = 1 << (PREVIEW_LAYER - 1)
	progress.call(.43)
	await RenderingServer.frame_post_draw

	var coast := winter.get_node("Terrain")
	var houses := winter.get_node("Lodge")
	var yard := winter.get_node("WorkingYard")
	var groups := [[],[],[],[],[]]
	for part: GeometryInstance3D in village.find_children("*","GeometryInstance3D",true,false):
		if not part.is_visible_in_tree() or not (part.layers & mask) or part.get_layer_mask_value(PREVIEW_LAYER): continue
		var group := 0 if coast.is_ancestor_of(part) else (1 if houses.is_ancestor_of(part) else 2)
		if yard.is_ancestor_of(part): group = 3
		elif not winter.is_ancestor_of(part): group = 4
		groups[group].append(part)
	draw_kit(village._player._hands)
	groups.append(find_children("*","GeometryInstance3D",true,false))
	var first := get_child_count()
	draw_route(winter._materials)
	var water := []
	var animals := []
	for i in range(first,get_child_count()):
		var part := get_child(i)
		if part is Pelt: animals.append_array(part.find_children("*","GeometryInstance3D",true,false))
		elif part is GeometryInstance3D: water.append(part)
	groups.append(water.slice(0,5))
	groups.append(water.slice(5))
	groups.append(animals)
	for i in groups.size():
		var batch: Array = groups[i]
		for part: GeometryInstance3D in batch: part.set_layer_mask_value(PREVIEW_LAYER,true)
		progress.call(lerpf(.46,.93,float(i)/float(groups.size()-1)))
		await RenderingServer.frame_post_draw
		for part: GeometryInstance3D in batch:
			if is_instance_valid(part): part.set_layer_mask_value(PREVIEW_LAYER,false)
	camera.cull_mask = mask
	hide()
	progress.call(.97)
	await RenderingServer.frame_post_draw


func draw_kit(hands: Node3D) -> void:
	# Several routes first face the lettering on a distant sign during combat.
	var lettering := Label3D.new()
	lettering.text = "BEARICADO"
	lettering.font_size = 30
	lettering.outline_size = 2
	lettering.position = Vector3(0,.35,-1.5)
	add_child(lettering)
	for surface: MeshInstance3D in hands.find_children("*","MeshInstance3D",true,false):
		if not surface.mesh: continue
		for i in surface.mesh.get_surface_count():
			var material := surface.get_active_material(i)
			if material is ShaderMaterial and material.shader and not _samples.has(material.shader):
				_sample(material)
			elif material is BaseMaterial3D and material.emission_enabled and not _samples.has(material):
				_sample(material)


func draw_route(palette: Dictionary) -> void:
	_sample(palette.rock)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://assets/materials/vapour.gdshader")
	_sample(mist,true)
	_sample(mist)
	var river := ShaderMaterial.new()
	river.shader = RIVER
	_sample(river)
	var log_end := ShaderMaterial.new()
	log_end.shader = TIMBER
	log_end.set_shader_parameter("radius", 0.1)
	_sample(log_end, true)
	_sample(palette.ice, true)
	var tracks := ShaderMaterial.new()
	tracks.shader = preload("res://raids/night/pack/frost.gdshader")
	tracks.set_shader_parameter("boots",true)
	_sample(tracks,true)
	var signal_light := ShaderMaterial.new()
	signal_light.shader = preload("res://assets/materials/glow.gdshader")
	_sample(signal_light)
	var stain := ShaderMaterial.new()
	stain.shader = preload("res://raids/night/pack/stain.gdshader")
	_sample(stain)
	var animal := Pelt.new()
	animal.position = Vector3(0,-1.05,-3.6)
	animal.rotation.y = PI
	add_child(animal)


func _sample(material: Material, instanced := false) -> void:
	var plane := QuadMesh.new()
	plane.size = Vector2(0.06,0.06)
	plane.material = material
	var surface: GeometryInstance3D
	if instanced:
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.mesh = plane
		copies.instance_count = 1
		copies.set_instance_transform(0, Transform3D.IDENTITY)
		surface = MultiMeshInstance3D.new()
		surface.multimesh = copies
	else:
		surface = MeshInstance3D.new()
		surface.mesh = plane
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.position = Vector3((_samples.size() % 6 - 3) * 0.09, floorf(_samples.size() / 6.0) * 0.09, -1.5)
	add_child(surface)
	_samples[material.shader if material is ShaderMaterial else material] = true
