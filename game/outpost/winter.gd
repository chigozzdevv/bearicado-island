extends Node3D
## Builds the original winter arena from reusable timber, stone and foliage meshes.

const SNOW = preload("res://assets/materials/snow.gdshader")
const ICE = preload("res://assets/materials/ice.gdshader")
const TIMBER = preload("res://assets/materials/timber.gdshader")
const OCEAN = preload("res://assets/materials/ocean.gdshader")
const Geometry := preload("res://world/geometry.gd")
const Landscape = preload("res://outpost/landscape.gd")
const Architecture = preload("res://outpost/architecture.gd")
const MASONRY = preload("res://assets/textures/masonry.jpg")
const MASONRY_NORMAL = preload("res://assets/textures/masonry-normal.jpg")
const SLATE = preload("res://assets/textures/slate.jpg")
const SLATE_NORMAL = preload("res://assets/textures/slate-normal.jpg")
const SNOW_SCAN = preload("res://assets/textures/snow.jpg")
const TIMBER_SCAN = preload("res://assets/textures/timber.jpg")
const TIMBER_NORMAL = preload("res://assets/textures/timber-normal.jpg")
const WINTER_SKY := "res://assets/textures/winter-sky.hdr"
const BLUE_HOUR = preload("res://assets/materials/blue_hour.gdshader")
const MobileScenery = preload("res://outpost/mobile_scenery.gd")
const Graphics := preload("res://outpost/graphics.gd")
var _graphics := Graphics.new()
var _mode := -1
var _wood: Array[ShaderMaterial] = []
var _chimneys: Array[CPUParticles3D] = []
var _mobile := OS.has_feature("mobile")
var _phone_scenery := MobileScenery.new()
const Daylight := preload("res://outpost/daylight.gd")
var _route := ""
var _night_watch := false
var _lamp_tick := 0.0
var _nearest_tick := 0.0
var _daylight := PanoramaSkyMaterial.new()
var _twilight := ShaderMaterial.new()
var _channel: ShaderMaterial
var _powder: ArrayMesh

var _materials: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _gate: Node3D
var _gate_whole: MeshInstance3D
var _gate_dust: CPUParticles3D
var _gate_pieces: Array[Node3D] = []
var _gate_rest: Array[Transform3D] = []
var _lamps: Array[OmniLight3D] = []
var _flames: Array[Node3D] = []
var _wind: AudioStreamPlayer
var _embers_time := 0.0
var _tracks := preload("res://outpost/bootprints.gd").new()
var _last_gate_damage := 0.0


var _coast := preload("res://outpost/skerries.gd").new()
var _drift := preload("res://outpost/spindrift.gd").new()

func _ready() -> void:
	_rng.seed = 490675
	_palette()
	_light_world()
	_build_ground()
	_build_lodge()
	_build_palisade()
	_build_river()
	_build_village()
	_build_yard()
	_build_distance()
	_ground_shade()
	_make_tracks()
	_make_snowfall()
	add_child(_drift)
	_play_wind()
	if _mobile:
		MobileScenery.batch(self,_flames,_materials)
		_gate_whole = MobileScenery.fittings(_gate,_materials,"fixed/gate")
	apply_graphics()
	get_viewport().size_changed.connect(_graphics.resize)


func apply_graphics() -> void:
	var mode := Graphics.selected(_mobile)
	if _mode == mode: return
	_mode = mode
	_graphics.apply(get_viewport(),_mobile,mode)
	if _mobile:
		for surface in _wood:
			_finish_board(surface,mode==0)
		for finish in ["stone","blue_stone","rock","slate"]:
			var material: StandardMaterial3D = _materials[finish]
			material.normal_enabled = mode!=0
			material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if mode==0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var snow := get_node("Snowfall") as CPUParticles3D
	snow.amount = [36,104,160][mode] if _mobile else [96,242,510][mode]
	snow.fixed_fps = [16,30,0][mode]
	for smoke in _chimneys:
		smoke.amount = [6,12,16][mode] if _mobile else [10,20,34][mode]
		smoke.fixed_fps = [12,20,0][mode]
	_drift.multimesh.visible_instance_count = 5 if mode==0 else -1
	_nearest_tick = 0.0
	_apply_detail()


func _apply_detail() -> void:
	var sun := get_node("LowWinterSun") as DirectionalLight3D
	sun.shadow_enabled = _mode > 0 and not (_mobile and _night_watch)
	sun.directional_shadow_max_distance = (18.0 if _mode==1 else 27.0) if _mobile else (36.0 if _mode==1 else 70.0)
	if _mobile:
		_phone_scenery.set_detail(_mode==0,_night_watch)
	elif _mode==2:
		for lamp in _lamps: lamp.visible = true


func _process(delta: float) -> void:
	_graphics.sample(delta)
	_embers_time += delta
	if _drift.visible:
		var camera := get_viewport().get_camera_3d()
		if camera: _drift.follow(camera.global_position)
	if _mobile or _mode != 2:
		_nearest_tick -= delta
		if _nearest_tick <= 0.0:
			_nearest_tick = 0.35
			_update_nearest_lights()
		_lamp_tick -= delta
		if _lamp_tick > 0.0: return
		_lamp_tick = 0.10
	for index in _lamps.size():
		if not _lamps[index].visible: continue
		var phase := _embers_time * 2.4 + index * 2.1
		_lamps[index].light_energy = (1.82 if _night_watch else 0.96) + sin(phase) * 0.07 + sin(phase * 5.2) * 0.03
		_flames[index].scale = Vector3(0.124, 0.197 + sin(phase * 3.5) * 0.017, 0.119)


func _update_nearest_lights() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var eye := camera.global_position
	var nearby := _lamps.duplicate()
	nearby.sort_custom(func(a: OmniLight3D, b: OmniLight3D):
		return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for index in nearby.size():
		var lamp: OmniLight3D = nearby[index]
		lamp.visible = index < _mode + 1 and lamp.global_position.distance_squared_to(eye) < (196.0 if _mode==0 else 625.0)


func _palette() -> void:
	var snow := _shader(preload("res://assets/materials/mobile_snow.gdshader") if _mobile else SNOW)
	snow.set_shader_parameter("snow_scan", SNOW_SCAN)
	if not _mobile:
		snow.set_shader_parameter("snow_normal", load("res://assets/textures/snow-normal.jpg"))
	var ice := _shader(preload("res://assets/materials/mobile_ice.gdshader") if _mobile else ICE)
	ice.set_shader_parameter("snow_scan", SNOW_SCAN)
	_materials = {
		"wood": _timber(Architecture.PAINT.wood),
		"red_boards": _timber(Architecture.PAINT.red_boards),
		"blue_boards": _timber(Architecture.PAINT.blue_boards),
		"ocean": _shader(preload("res://assets/materials/mobile_sea.gdshader") if _mobile else OCEAN),
		"gold": _material(Color("#f8b871"), 0.5, 1.1),
		"log": _timber(Architecture.PAINT.log),
		"dark": _timber(Architecture.PAINT.dark),
		"cut": _material(Architecture.PAINT.cut),
		"pale": _timber(Architecture.PAINT.pale),
		"iron": _material(Architecture.PAINT.iron, 0.58),
		"stone": _scanned_surface(MASONRY, MASONRY_NORMAL, Architecture.PAINT.stone, 0.62, true),
		"blue_stone": _scanned_surface(MASONRY, MASONRY_NORMAL, Architecture.PAINT.blue_stone, 0.62, true),
		"rock": _scanned_surface(MASONRY, MASONRY_NORMAL, Architecture.PAINT.rock, 1.34, true),
		"slate": _scanned_surface(SLATE, SLATE_NORMAL, Architecture.PAINT.slate, 0.48),
		"mortar": _material(Architecture.PAINT.mortar),
		"snow": snow,
		"ice": ice,
		"rime": _material(Architecture.PAINT.rime, 0.21),
		"ground": snow,
		"track": _material(Architecture.PAINT.track),
		"cloth": _material(Architecture.PAINT.cloth),
		"river_cloth": _material(Architecture.PAINT.river_cloth),
		"glass": _material(Color("#edaa62"), 0.37, 0.5),
		"ember": _material(Color("#ff9a3d"), 0.45, 1.8),
		"core": _material(Color("#ffe0a4"), 0.36, 1.5),
		"flake": _material(Color("#becde5"), 0.9, 0.22),
	}
	var facade := _shader(preload("res://assets/materials/mobile_timber.gdshader"))
	facade.set_shader_parameter("assembled",true)
	facade.set_shader_parameter("grain",TIMBER_SCAN)
	facade.set_shader_parameter("masonry",MASONRY)
	facade.set_shader_parameter("slate",SLATE)
	facade.set_shader_parameter("snow_scan",SNOW_SCAN)
	_materials.scenery = facade.duplicate()
	_materials.scenery.set_shader_parameter("slate",preload("res://assets/textures/basalt.jpg"))
	if _mobile:
		_materials.facade = facade
		_materials.ocean.set_shader_parameter("ripples",SNOW_SCAN)


func _light_world() -> void:
	var world := WorldEnvironment.new()
	world.name = "WinterDusk"
	var atmosphere := Environment.new()
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#b5c0cd")
	atmosphere.ambient_light_energy = 0.43
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	atmosphere.fog_enabled = true
	atmosphere.fog_light_color = Color("#788591")
	atmosphere.fog_density = 0.0068
	atmosphere.fog_sky_affect = 0.06
	atmosphere.adjustment_enabled = not _mobile
	atmosphere.adjustment_contrast = 1.074
	atmosphere.adjustment_saturation = 1.09
	var sky := Sky.new()
	_daylight.panorama = load(MobileScenery.WATCH_SKY if _mobile else WINTER_SKY)
	_daylight.energy_multiplier = 0.69
	_twilight.shader = BLUE_HOUR
	_twilight.set_shader_parameter("landscape", _daylight.panorama)
	sky.sky_material = _daylight
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	if _mobile:
		# The full panorama stays visible. The small reflection map can finish
		# over several frames instead of holding up the first frame of the village.
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	atmosphere.sky = sky
	atmosphere.sky_rotation = Vector3(0.0, 5.4, 0.0)
	world.environment = atmosphere
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "LowWinterSun"
	sun.rotation_degrees = Vector3(-24.0, -41.0, 0.0)
	sun.light_color = Color("#ffe6d4")
	sun.light_energy = 0.44
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_blend_splits = not _mobile
	if _mobile:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 27.0
		sun.shadow_blur = 0.75
	add_child(sun)
	# Keep one light type over every phone view. A passing lantern then
	# reuses the same lighting program on both sides of the village.
	var fill: Light3D
	if _mobile:
		var bounce := OmniLight3D.new()
		bounce.omni_range = 142.0
		bounce.omni_attenuation = 0.015
		bounce.position = Vector3(18,37,-17)
		fill = bounce
	else:
		fill = DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-46.0, 150.0, 0.0)
	fill.name = "SnowBounce"
	fill.light_color = Color("#c5d1e3")
	fill.light_energy = 0.11
	add_child(fill)


func set_evening(enabled: bool) -> void:
	if _night_watch: set_night_watch(false)
	set_story_weather("")
	var environment: Environment = get_node("WinterDusk").environment
	environment.background_energy_multiplier = 1.0
	environment.sky.sky_material = _twilight if enabled else _daylight
	environment.fog_light_color = Color("#66758b") if enabled else Color("#788591")
	_twilight.set_shader_parameter("mist",environment.fog_light_color)
	environment.ambient_light_color = Color("#95a9cc") if enabled else Color("#b5c0cd")
	environment.ambient_light_energy = 0.34 if enabled else 0.43
	var sun := get_node("LowWinterSun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-13.0 if enabled else -24.0,-41.0,0.0)
	_coast.atmosphere(environment.fog_light_color,.21)
	sun.light_energy = 0.285 if enabled else 0.44
	sun.light_color = Color("#ffd3aa") if enabled else Color("#ffe6d4")

func set_night_watch(enabled: bool) -> void:
	if _night_watch == enabled: return
	_night_watch = enabled
	var environment: Environment = get_node("WinterDusk").environment
	var sun := get_node("LowWinterSun") as DirectionalLight3D
	var bounce := get_node("SnowBounce") as Light3D
	bounce.light_energy = 0.094 if enabled else 0.125
	environment.background_energy_multiplier = 0.52 if enabled else 1.0
	for lamp in _lamps:
		lamp.omni_range = 7.3 if enabled else 4.9
		lamp.omni_attenuation = 1.04 if enabled else 1.5
		lamp.light_energy = 1.82 if enabled else 0.96
	_nearest_tick = 0.0
	if not enabled:
		_apply_detail()
		set_evening(false)
		return
	set_story_weather("")
	environment.sky.sky_material = _twilight
	_apply_detail()
	environment.ambient_light_color = Color("#94a9c9")
	environment.ambient_light_energy = 0.27
	environment.fog_light_color = Color("#313e51")
	_twilight.set_shader_parameter("mist",Color("#44556d"))
	environment.fog_density = 0.013
	sun.rotation_degrees.x = -22.0
	sun.light_color = Color("#b2c7ec")
	sun.light_energy = 0.19

func set_route_light(site: String) -> void:
	if not Daylight.ROUTES.has(site): return
	_route = site
	set_market_storm(1.0)

func set_story_weather(chapter: String) -> void:
	if not _route.is_empty():
		_route = ""
		Daylight.reset(_twilight)
	_drift.hide()
	var exposure := float({"river":0.22,"signal":0.33,"crossing":0.9,"provisions":0.58,"pilot":0.055,"patrol":0.14,"ferry":0.26,"hearing":0.10}.get(chapter,0.0))
	var environment: Environment = get_node("WinterDusk").environment
	var dawn := float({"river":0.32,"provisions":0.13,"pilot":0.29,"ferry":0.44,"hearing":0.9}.get(chapter,0.0))
	_twilight.set_shader_parameter("dawn",dawn)
	if not chapter.is_empty() and chapter != "patrol":
		environment.fog_light_color = Color("#66758b").lerp(Color("#b7a39a"),dawn*0.62)
		_twilight.set_shader_parameter("mist",environment.fog_light_color)
		environment.ambient_light_energy = 0.34 + dawn*0.10
		var sun := get_node("LowWinterSun") as DirectionalLight3D
		sun.light_energy = 0.285 + dawn*0.16
		sun.rotation_degrees.x = -13.0 - dawn*8.0
	environment.fog_density = lerpf(0.0042,0.023,exposure)
	var snow := get_node("Snowfall") as CPUParticles3D
	snow.direction = Vector3(0.54 + 1.65*exposure,-1,-0.27)
	snow.initial_velocity_max = 1.56 + exposure*2.65
	snow.position = Vector3(10,7,-13) if chapter == "crossing" else Vector3(0,8.4,4)
	if chapter == "river": snow.position = Vector3(18, 7.4, -2)
	if _wind: _wind.volume_db = -17 + exposure*4
	if _materials.has("ocean"):
		_materials.ocean.set_shader_parameter("wind_strength",0.75 + exposure*0.65)


func _build_ground() -> void:
	var terrain := _branch(self, "Terrain")
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(840.0, 840.0)
	ocean.subdivide_depth = 8 if _mobile else 126
	ocean.subdivide_width = ocean.subdivide_depth
	var water := _show_mesh(terrain, Vector3(0.0, -2.06, 0.0), ocean, "ocean")
	water.name = "Sea"
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shelf := _show_mesh(terrain, Vector3.ZERO, Geometry.shape("shelf", Landscape.island), "ground")
	shelf.name = "IslandShelf"
	var bluffs := MeshInstance3D.new()
	bluffs.name = "BasaltBluffs"
	bluffs.mesh = Geometry.shape("rim", Landscape.bluffs)
	terrain.add_child(bluffs)
	bluffs.create_trimesh_collision()
	var floes := MeshInstance3D.new()
	floes.name = "ShorelineIce"
	floes.mesh = Geometry.shape("ice", Landscape.shoreline_ice)
	floes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.add_child(floes)
	terrain.add_child(_coast)
	var body := StaticBody3D.new()
	body.name = "IslandCollision"
	var collision := CollisionShape3D.new()
	var surface := shelf.mesh.create_trimesh_shape()
	surface.backface_collision = true
	collision.shape = surface
	body.add_child(collision)
	terrain.add_child(body)
	var drifts: Array[Transform3D] = []
	for site: Vector2 in [Vector2(-12.6, -1.25), Vector2(-12.0, 4.9), Vector2(12.7, -4.1),
			Vector2(11.3, 5.6), Vector2(-6.3, 16.0), Vector2(7.7, 16.4),
			Vector2(-10.1, -9.0), Vector2(4.8, -11.0)]:
		for index in range(2):
			var at := Vector3(site.x + index * 1.79, 0.0, site.y + index * 0.84)
			var size := Vector3(_rng.randf_range(1.3, 2.0), _rng.randf_range(0.16, 0.41),
				_rng.randf_range(0.65, 1.05))
			drifts.append(_scaled(at, size, -0.83 + _rng.randf_range(-0.30, 0.30)))
	# The lee of each wall collects a bank of windblown powder. Leave the
	# centre of every stoop and the walk from the south gate uncovered.
	for drift: Vector4 in [Vector4(-4.7,-2.99,1.48,0.47),Vector4(2.77,-2.97,1.45,0.41),
			Vector4(-2.96,-1.78,0.91,0.23),Vector4(0.92,-1.81,1.23,0.24),
			Vector4(-7.21,-5.36,1.43,0.40),Vector4(6.67,-4.47,1.12,0.32),
			Vector4(9.49,-4.82,0.96,0.48),Vector4(-14.08,-4.91,0.97,0.36),
			Vector4(4.74,-1.32,0.58,0.21),Vector4(-4.54,4.64,0.86,0.16)]:
		drifts.append(_scaled(Vector3(drift.x,0,drift.y), Vector3(drift.z,drift.w,0.61),0.18*sin(drift.x)))
	for side: float in [-1,1]:
		for i in 7:
			var z := -9.0 + 2.92*i
			if side<0 and z>-7 and z<-0.5 or side>0 and z>-1 and z<5: continue
			drifts.append(_scaled(Vector3(side*11.62,0,z),Vector3(0.92,0.33+0.15*sin(i*4.72),2.11),0.048))
	_batch(terrain, _snowdrift(), drifts, "snow")


## Bake short-range skylight occlusion once from the static footprint. This
## grounds the timber and masonry without a screen-space pass or any new lights.
func _ground_shade() -> void:
	var shade: Image = Geometry.library().get("shade") if _mobile else shade_map()
	if shade:
		_materials.snow.set_shader_parameter("shade", ImageTexture.create_from_image(shade))


func shade_map() -> Image:
	const SCALE := 8.0
	const CENTER := 256
	var shade := Image.create(CENTER*2,CENTER*2,false,Image.FORMAT_R8)
	for branch in ["Lodge","Bearicado","Palisade","WorkingYard","Forest","FrozenRiver"]:
		for shape: CollisionShape3D in get_node(branch).find_children("*","CollisionShape3D",true,false):
			var basis := shape.global_basis
			var center := shape.global_position
			var half: Vector3
			if shape.shape is BoxShape3D:
				half = shape.shape.size * basis.get_scale() * 0.5
			elif shape.shape is CylinderShape3D:
				half = Vector3(shape.shape.radius,shape.shape.height*0.5,shape.shape.radius)
			else: continue
			if center.y-half.y>0.12 or half.y<0.105: continue
			var c := Vector2(center.x,center.z)*SCALE+Vector2.ONE*CENTER
			var size := Vector2(half.x,half.z)*SCALE
			var blur := clampf(half.y*0.68,0.46,1.23)*SCALE
			var extent := size.length()+blur
			var axis := Vector2(basis.x.x,basis.x.z).normalized()
			for y in range(maxi(0,floori(c.y-extent)),mini(2*CENTER,ceili(c.y+extent))):
				for x in range(maxi(0,floori(c.x-extent)),mini(2*CENTER,ceili(c.x+extent))):
					var v := Vector2(x+0.5,y+0.5)-c
					var gap := (Vector2(v.dot(axis),v.cross(axis)).abs()-size).max(Vector2.ZERO)
					var occlusion := 1.0-smoothstep(0.0,blur,gap.length())
					if occlusion > shade.get_pixel(x,y).r:
						shade.set_pixel(x,y,Color(occlusion,0,0))
	shade.generate_mipmaps()
	return shade


func _snowdrift() -> ArrayMesh:
	if _powder: return _powder
	var sides := 12 if _mobile else 19
	const RADII := [0.24, 0.48, 0.74, 1.0]
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	for index in sides:
		var angle := TAU * index / sides
		var next := angle + TAU / sides
		var near := _drift_point(angle, RADII[0])
		var near_next := _drift_point(next, RADII[0])
		mesh.add_vertex(Vector3(0.23, 0.94, 0.0))
		mesh.add_vertex(near)
		mesh.add_vertex(near_next)
		for ring in range(1, RADII.size()):
			var far := _drift_point(angle, RADII[ring])
			var far_next := _drift_point(next, RADII[ring])
			mesh.add_vertex(near)
			mesh.add_vertex(far)
			mesh.add_vertex(far_next)
			mesh.add_vertex(near)
			mesh.add_vertex(far_next)
			mesh.add_vertex(near_next)
			near = far
			near_next = far_next
	mesh.index()
	mesh.generate_normals()
	_powder = mesh.commit()
	return _powder


func _drift_point(angle: float, radius: float) -> Vector3:
	var skirt := 1.0 + 0.11 * sin(angle * 5.0 + 0.8) + 0.10 * cos(angle * 3.0 - 0.5)
	var profile := pow(1.0 - radius * radius, 2.4)
	return Vector3(cos(angle) * radius * skirt + 0.23 * profile,
		profile * (0.94 + sin(angle * 2.0) * radius * 0.19) - 0.035 * radius,
		sin(angle) * radius * skirt)


func _build_lodge() -> void:
	var lodge := Architecture.lodge(self, _materials, _mobile)
	_lantern(lodge, Vector3(1.12, 2.26, 2.84))
	_lantern(lodge, Vector3(-1.79, 2.16, 2.84))
	_chimney_smoke(lodge, Vector3(2.14, 5.72, -0.90))


func _build_roof(lodge: Node3D, half_width: float, eave: float, ridge: float, half_depth: float) -> void:
	var rise := ridge - eave
	var angle := atan2(rise, half_width)
	var slope := Vector2(half_width, rise).length()
	for side in [-1.0, 1.0]:
		var pitch := _branch(lodge, "RoofPitch", Vector3(side * half_width / 2.0, (ridge + eave) / 2.0, 0.0))
		pitch.rotation.z = -side * angle
		_box(pitch, Vector3.ZERO, Vector3(slope + 0.19, 0.20, half_depth * 2.0), "dark")
		_box(pitch, Vector3(0, 0.148, 0), Vector3(slope + 0.12, 0.12, half_depth * 2.0 - 0.08), "snow")
		var strips := 12
		for index in range(strips):
			var distance := -half_depth + 0.26 + index * (half_depth * 2.0 - 0.47) / (strips - 1)
			_box(pitch, Vector3(0.0, 0.086, distance), Vector3(slope + 0.25, 0.13, 0.054), "pale")
		var eave_clumps := maxi(2, floori(half_depth * 2.0 / 0.55))
		for index in eave_clumps:
			var at_z := lerpf(-half_depth + 0.19, half_depth - 0.19, float(index) / (eave_clumps - 1))
			_box(pitch, Vector3(side * (slope / 2.0 - 0.08), 0.023, at_z),
				Vector3(0.2, 0.17 + (index % 4) * 0.048, 0.35), "snow")
	_beam(lodge, Vector3(0.0, ridge + 0.16, -half_depth - 0.12), Vector3(0.0, ridge + 0.16, half_depth + 0.12), 0.14, "snow")


func _build_palisade() -> void:
	var fence := _branch(self, "Palisade")
	var post := _fence_post()
	var powder := _snowdrift()
	var posts: Array[Transform3D] = []
	var repairs: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	_fence(fence, posts, repairs, caps, Vector3(-11.6, 0.0, 10.0), Vector3(-2.22, 0.0, 10.0), 13)
	_fence(fence, posts, repairs, caps, Vector3(2.22, 0.0, 10.0), Vector3(11.6, 0.0, 10.0), 13)
	_fence(fence, posts, repairs, caps, Vector3(-11.65, 0.0, 9.8), Vector3(-11.65, 0.0, -1.30), 14)
	_fence(fence, posts, repairs, caps, Vector3(-11.65, 0.0, -6.4), Vector3(-11.65, 0.0, -10.0), 5)
	_fence(fence, posts, repairs, caps, Vector3(11.65, 0.0, 9.9), Vector3(11.65, 0.0, 3.65), 8)
	_fence(fence, posts, repairs, caps, Vector3(11.65, 0.0, 0.35), Vector3(11.65, 0.0, -10.0), 12)
	_fence(fence, posts, repairs, caps, Vector3(-11.55, 0.0, -10.3), Vector3(-5.75, 0.0, -10.3), 8)
	_fence(fence, posts, repairs, caps, Vector3(-2.85, 0.0, -10.3), Vector3(11.55, 0.0, -10.3), 17)
	_batch(fence, post, posts, "log")
	_batch(fence, post, repairs, "wood")
	_batch(fence, powder, caps, "snow")
	for side in [-1.0, 1.0]:
		var x: float = side * 1.96
		_solid(fence, Vector3(x, 1.64, 10.04), Vector3(0.48, 3.27, 0.65))
		_box(fence, Vector3(x, 1.64, 10.04), Vector3(0.48, 3.27, 0.65), "log")
		_box(fence, Vector3(x, 3.27, 10.03), Vector3(0.58, 0.12, 0.74), "snow")
		_lantern(fence, Vector3(x, 2.75, 9.54))
		_box(fence, Vector3(x, 1.14, 9.61), Vector3(0.32, 0.59, 0.062), "cloth")
	_box(fence, Vector3(0.0, 3.1, 10.02), Vector3(4.28, 0.25, 0.57), "dark")
	_box(fence, Vector3(0.0, 3.26, 10.02), Vector3(4.31, 0.09, 0.59), "snow")
	_gate = _branch(self, "GateFront", Vector3(0.0, 0.0, 10.05))
	var barrier := _solid(_gate, Vector3(0.0, 0.585, 0.0), Vector3(3.73, 1.17, 0.41))
	barrier.name = "GateBarrier"
	barrier.add_to_group("raid_gate")
	for side in [-1.0, 1.0]:
		_solid(_gate, Vector3(side * 1.47, 1.65, 0.0), Vector3(0.76, 0.97, 0.24))
	_solid(_gate, Vector3(0, 2.09, 0.0), Vector3(3.73, 0.12, 0.16))
	_gate_dust = _make_gate_dust()
	_gate.add_child(_gate_dust)
	for index in range(10):
		var x := -1.65 + 0.366 * index
		var height := 2.03 + absf(x) * 0.088 + (index % 3) * 0.033
		if index in range(2, 8):
			height = 1.13 + 0.035 * (index % 2)
		var plank := _box(_gate, Vector3(x, height / 2.0, 0.04), Vector3(0.346, height, 0.203),
			"pale" if index % 3 == 1 else "log")
		_register_gate_piece(plank)
	for side in [-1.0, 1.0]:
		var brace := _box(_gate, Vector3(side * 0.91, 0.68, -0.112), Vector3(2.1, 0.14, 0.174), "dark")
		brace.rotation.z = side * 0.37
		_register_gate_piece(brace)
	for level in [0.57, 2.09]:
		var rail := _box(_gate, Vector3(0, level, -0.141), Vector3(3.76, 0.107, 0.13), "iron")
		_register_gate_piece(rail)
		for x in [-1.61, -0.35, 0.35, 1.61]:
			var rivet := _sphere(_gate, Vector3(x, level, -0.22), Vector3(0.052, 0.052, 0.035), "cut")
			_register_gate_piece(rivet)


func _gate_intact(intact: bool) -> void:
	if not _gate_whole or _gate_whole.visible == intact: return
	_gate_whole.visible = intact
	for piece in _gate_pieces: piece.visible = not intact


func impact_gate(ratio: float) -> void:
	var damage := clampf(ratio, 0.0, 1.0)
	_gate_intact(damage == 0.0)
	var amount := damage - _last_gate_damage
	if amount > 0.001:
		_gate_dust.amount = 31 if amount > 0.24 else 15
		_gate_dust.restart()
		_gate_dust.emitting = true
	_last_gate_damage = damage
	for index in _gate_pieces.size():
		var piece := _gate_pieces[index]
		var resting := _gate_rest[index]
		var skew := sin(float(index) * 13.1)
		if damage >= 0.999:
			piece.position = resting.origin + Vector3(skew * 0.82, -resting.origin.y + 0.12, -0.64 - absf(skew))
			piece.rotation.x = PI * 0.46 + skew * 0.10
			piece.rotation.z = skew * 0.32
		else:
			piece.transform = resting
			piece.position.z -= damage * (0.18 + absf(skew) * 0.31)
			piece.rotation.x = damage * skew * 0.23
			piece.rotation.z += damage * skew * 0.10


func reset_gate() -> void:
	_gate_intact(true)
	_last_gate_damage = 0.0
	for index in _gate_pieces.size():
		_gate_pieces[index].transform = _gate_rest[index]


func _register_gate_piece(piece: Node3D) -> void:
	_gate_pieces.append(piece)
	_gate_rest.append(piece.transform)


func _fence(parent: Node3D, weathered: Array[Transform3D], repaired: Array[Transform3D],
		crust: Array[Transform3D], start: Vector3, end: Vector3, count: int) -> void:
	var depth := end - start
	var perpendicular := Vector3.UP.cross(depth.normalized())
	for index in range(count):
		var at := start.lerp(end, float(index) / float(count - 1))
		at += perpendicular * _rng.randf_range(-0.085, 0.085)
		var height := _rng.randf_range(2.01, 2.53)
		var width := _rng.randf_range(0.86, 1.13)
		var yaw := _rng.randf_range(0, TAU)
		var wood := _scaled(at + Vector3.UP * height / 2.0, Vector3(width, height, width), yaw)
		if index % 5 == 0:
			repaired.append(wood)
		else:
			weathered.append(wood)
		if _rng.randf() < 0.39:
			var top := wood * Vector3(0.031, 0.501, -0.018)
			crust.append(_scaled(top, Vector3(0.118, 0.030, 0.102), yaw))
	for level in [0.77, 1.42]:
		_beam(parent, start + Vector3.UP * level, end + Vector3.UP * level, 0.087, "dark")
	var center := (start + end) / 2.0 + Vector3.UP * 1.16
	var spans_x := absf(depth.x) > absf(depth.z)
	_solid(parent, center, Vector3(depth.length() + 0.34, 2.32, 0.43) if spans_x
		else Vector3(0.43, 2.32, depth.length() + 0.34))


func _fence_post() -> ArrayMesh:
	const SIDES := 11
	const LEVELS := [-0.51, -0.095, 0.36, 0.47, 0.50]
	const WIDTHS := [0.245, 0.232, 0.209, 0.153, 0.111]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	for side in SIDES:
		var a := float(side) / SIDES
		var b := float(side + 1) / SIDES
		for level in range(1, LEVELS.size()):
			var bottom: float = LEVELS[level - 1]
			var top: float = LEVELS[level]
			var lower: float = WIDTHS[level - 1]
			var upper: float = WIDTHS[level]
			var points := [_post_edge(a, bottom, lower), _post_edge(a, top, upper),
				_post_edge(b, top, upper), _post_edge(b, bottom, lower)]
			var uv := [Vector2(a, bottom), Vector2(a, top), Vector2(b, top), Vector2(b, bottom)]
			for corner in [0, 2, 1, 0, 3, 2]:
				surface.set_uv(uv[corner])
				surface.add_vertex(points[corner])
		surface.set_uv(Vector2(0.5, 0.5))
		surface.add_vertex(Vector3(0.036, 0.505, -0.015))
		for progress: float in [a, b]:
			surface.set_uv(Vector2(0.5 + cos(progress * TAU) * 0.12, 0.5 + sin(progress * TAU) * 0.12))
			surface.add_vertex(_post_edge(progress, LEVELS[4], WIDTHS[4]))
	surface.index()
	surface.generate_normals()
	surface.generate_tangents()
	return surface.commit()


func _post_edge(progress: float, level: float, radius: float) -> Vector3:
	var angle := progress * TAU
	var knot := 1.0 + 0.095 * sin(angle * 3.0 + 0.8) + 0.047 * sin(angle * 5.0)
	return Vector3(cos(angle) * radius * knot + level * 0.072,
		level + maxf(0.0, level - 0.35) * sin(angle + 0.4) * 0.095,
		sin(angle) * radius * knot - level * 0.028)


func set_market_storm(range_pct: float) -> void:
	var weight := clampf(range_pct / 12.0, 0.0, 1.0)
	var environment: Environment = get_node("WinterDusk").environment
	environment.fog_density = lerpf(0.009, 0.024, weight)
	var snow := get_node("Snowfall") as CPUParticles3D
	snow.direction = Vector3(0.48 + weight * 1.5, -1.0, -0.27)
	snow.initial_velocity_max=1.34+weight*3.2
	_drift.set_wind(weight)
	var sun := get_node("LowWinterSun") as DirectionalLight3D
	var dusk := Color("#b2c7ec") if _night_watch else Color("#ffdcbe")
	sun.light_color = dusk.lerp(Color("#bed7ef"),weight)
	sun.light_energy = lerpf(.24,.18,weight) if _night_watch else lerpf(.44,.27,weight)
	var tint := Color("#38465a") if _night_watch else Color("#867e82")
	environment.fog_light_color=tint.lerp(Color("#546c87"),weight)
	if not _route.is_empty(): Daylight.apply(_route,self,_twilight,weight)
	_twilight.set_shader_parameter("mist",environment.fog_light_color)
	_coast.atmosphere(environment.fog_light_color,weight)
	if _mobile: _materials.ocean.set_shader_parameter("reflection",environment.fog_light_color)
	if _wind: _wind.volume_db = lerpf(-20,-12.5,weight)
	_materials.ocean.set_shader_parameter("wind_strength",0.63+weight*0.85)


# The water under the bridge ices over progressively as the salt level falls.
# The crossing itself has a separate instance to track the boots and sled wake.
func show_channel(cover: float) -> void:
	if not _channel:
		_channel = _shader(preload("res://assets/materials/mobile_river.gdshader") if _mobile else preload("res://raids/night/thaw.gdshader"))
		_channel.set_shader_parameter("snow",SNOW_SCAN)
		_channel.set_shader_parameter("sled",Vector2(200,200))
		_channel.set_shader_parameter("boots",Vector2(200,200))
	var water := get_node("FrozenRiver/Channel") as MeshInstance3D
	if water.material_override != _channel:
		water.material_override = _channel
		water.position.y = -0.055
	_channel.set_shader_parameter("ice_cover",cover)
	get_node("Terrain/ShorelineIce").visible = cover > 0.05


func set_thaw(enabled: bool) -> void:
	var water := get_node_or_null("FrozenRiver/Channel") as MeshInstance3D
	if water:
		water.material_override = _materials.ocean if enabled else _materials.ice
		water.position.y = -0.055 if enabled else 0.0
	var floes := get_node_or_null("Terrain/ShorelineIce") as MeshInstance3D
	if floes:
		floes.visible = not enabled


func set_landing(claimed: bool, den: bool) -> void:
	var station := get_node_or_null("EastLanding") as Node3D
	if not station and not claimed and not den:
		return
	if not station:
		station = _branch(self, "EastLanding", Vector3(23.0, 0.04, 3.9))
		var camp := _branch(station, "TradeStation")
		_box(camp, Vector3(0, 0.42, 0), Vector3(1.95, 0.76, 0.76), "wood")
		_box(camp, Vector3(0, 0.81, 0), Vector3(2.10, 0.11, 0.92), "pale")
		_crate(camp, Vector3(-0.42, 0.87, 0), 0.40)
		_crate(camp, Vector3(0.46, 0.87, 0), 0.32)
		_beam(camp, Vector3(0.97, 0, 0.28), Vector3(0.97, 2.1, 0.28), 0.082, "log")
		_pennant(camp, Vector3(0.97, 2.1, 0.28), 0.65)
		if _mobile: MobileScenery.fittings(camp,_materials,"fixed/trade")
		_solid(camp, Vector3(0, 0.42, 0), Vector3(1.95, 0.76, 0.76))
		var shelter := _branch(station, "Den", Vector3(7.2, 0, 1.3))
		_sphere(shelter, Vector3(0, 0.43, 0.94), Vector3(1.62, 1.06, 0.84), "rock")
		_sphere(shelter, Vector3(0.92, 0.21, 0.34), Vector3(0.74, 0.69, 0.87), "rock")
		var boulder := _solid(shelter, Vector3(0, 0.47, 0.94), Vector3(1.6, 1.05, 0.82))
		boulder.collision_layer = 0
		if _mobile: MobileScenery.fittings(shelter,_materials,"fixed/river-den")
	var trade := station.get_node("TradeStation") as Node3D
	trade.visible = claimed
	trade.get_child(trade.get_child_count() - 1).set_deferred("collision_layer", 1 if claimed else 0)
	station.get_node("Den").visible = den
	for body in station.get_node("Den").find_children("*","StaticBody3D",true,false):
		body.set_deferred("collision_layer", int(den))


func set_ridge(claimed: bool, den: bool) -> void:
	var site := get_node_or_null("PineRidge") as Node3D
	if not site and not claimed and not den:
		return
	if not site:
		site = _branch(self, "PineRidge", Vector3(-9.8, 0.02, 23.8))
		var shelter := _branch(site, "Den", Vector3(-1.65, 0.0, 1.67))
		for i in 7:
			var x := float(i % 4) * 0.66 - 1.12
			var z := float(i / 4) * 0.74
			var stone := _sphere(shelter, Vector3(x, 0.39 + (i % 3) * 0.15, z), Vector3(0.93, 0.92 + (i % 4) * 0.15, 1.03), "rock")
			stone.rotation = Vector3(0.13 * i, 0.81 * i, 0.34 * i)
			_sphere(shelter,stone.position + Vector3.UP * 0.36, Vector3(0.68,0.12,0.81), "snow")
		_solid(shelter, Vector3(0, 0.42, 0.15), Vector3(2.1, 0.84, 1.24))
		var camp := _branch(site, "LoggingCamp", Vector3(0.8, 0.0, -6.86))
		_box(camp, Vector3(0, 0.57, 0), Vector3(1.45, 0.94, 0.67), "log")
		_box(camp, Vector3(0, 1.08, 0), Vector3(1.56, 0.09, 0.73), "pale")
		_beam(camp, Vector3(0.78, 0, 0), Vector3(0.78, 1.95, 0), 0.071, "log")
		_pennant(camp, Vector3(0.78, 1.95, 0), 0.62)
		for index in 4:
			_beam(camp, Vector3(-0.5, 0.24, 0.86 + index * 0.24), Vector3(1.10, 0.24, 0.86 + index * 0.24), 0.13, "log")
		if _mobile:
			MobileScenery.fittings(camp,_materials,"fixed/logging")
			MobileScenery.fittings(shelter,_materials,"fixed/den")
		_solid(camp, Vector3(0, 0.53, 0), Vector3(1.52, 1.07, 0.71))
	var camp := site.get_node("LoggingCamp")
	var shelter := site.get_node("Den")
	camp.visible = claimed
	shelter.visible = den
	for body in camp.find_children("*", "StaticBody3D", true, false):
		body.set_deferred("collision_layer", int(claimed))
	for body in shelter.find_children("*", "StaticBody3D", true, false):
		body.set_deferred("collision_layer", int(den))


func _build_river() -> void:
	var river := _branch(self, "FrozenRiver")
	_show_mesh(river, Vector3.ZERO, Geometry.shape("channel", Landscape.river), "ice").name = "Channel"
	var drifts: Array[Transform3D] = []
	for sign_side in [-1.0, 1.0]:
		for index in range(12):
			var z := -20.0 + index * 3.8 + _rng.randf_range(-0.6, 0.6)
			var x: float = 17.75 + sign_side * _rng.randf_range(3.68, 4.19)
			var size := Vector3(_rng.randf_range(0.59, 1.14), _rng.randf_range(0.10, 0.23),
				_rng.randf_range(1.86, 2.65))
			drifts.append(_scaled(Vector3(x, -0.015, z), size, _rng.randf_range(-0.32, 0.32)))
			if index % 3 == 0 and absf(z - 2.0) > 3.0:
				_sphere(river, Vector3(x, -0.03, z + 1.0), Vector3(0.90, 0.39, 0.75), "rock")
	_batch(river, _snowdrift(), drifts, "snow")
	drifts.clear()
	var deck := _solid(river, Vector3(17.55, 0.085, 2.03), Vector3(8.82, 0.172, 2.22))
	deck.name = "BridgeDeck"
	deck.set_meta("footing","boards")
	for end in [-1.0, 1.0]:
		var ramp := _solid(river, Vector3(17.55 + end * 4.62, 0.06, 2.03), Vector3(0.55, 0.072, 2.22))
		ramp.rotation.z = -end * 0.28
		ramp.set_meta("footing","boards")
		# Packed snow at the sides of the deck. The 17 cm square edge
		# otherwise catches the capsule when returning from the ice.
		var bank := _solid(river, Vector3(17.55,0.044,2.03+end*1.36),Vector3(8.89,0.072,0.64))
		bank.rotation.x = end * 0.315
		bank.set_meta("footing","snow")
		for drift in 17:
			var height:=0.17+0.018*sin(drift*2.42+end)
			var width:=0.72+0.10*cos(drift*1.93)
			var point:=Vector3(13.31+drift*0.512,0.018,2.03+end*1.09)
			drifts.append(_scaled(point,Vector3(0.86,height,width),0.06*sin(drift*2.1)))
	# The load-bearing deck stays continuous. Split rough planks and fasteners
	# share one mesh, with worn travel lanes clear of the built-up edge snow.
	var planks := Architecture.MeshBatch.new(_materials)
	for plank in 34:
		var x := 13.26+plank*0.26
		var raised := sin(plank*2.54)*0.004
		var frame := Transform3D(Basis(Vector3.RIGHT,PI*0.5),Vector3(x,0.091+raised,2.03))
		planks.box(frame,Vector3.ZERO,Vector3(0.248,2.24+0.06*sin(plank*3.19),0.16),
			"wood" if plank%7 else "log",Vector2(0.87*sin(plank),0.59*cos(plank)))
		for side: float in [-1,1]:
			planks.box(frame,Vector3(0.012,side*0.836,-0.08),Vector3(0.038,0.037,0.012),"iron")
			if (plank%4 == 0 and side<0) or (plank%5 == 1 and side>0):
				var size := Vector3(0.86+0.27*cos(plank),0.046+0.022*sin(plank),0.19+0.093*cos(plank+side))
				drifts.append(_scaled(Vector3(x,0.174,2.03+side*0.993),size,0.032*sin(plank*side)))
	planks.bake(river)
	_batch(river,_snowdrift(),drifts,"snow")
	for z in [0.96, 3.16]:
		_beam(river, Vector3(13.06, 0.19, z), Vector3(21.96, 0.19, z), 0.076, "log")
	var mechanism := _branch(river, "TrapWinch", Vector3(9.92, 0.0, 3.03))
	_solid(mechanism, Vector3(0, 0.48, 0), Vector3(0.76, 0.96, 0.45))
	_box(mechanism, Vector3(0.0, 0.09, 0.0), Vector3(0.78, 0.19, 0.66), "stone")
	for side in [-1.0, 1.0]:
		_box(mechanism, Vector3(side * 0.23, 0.52, 0.0), Vector3(0.149, 0.88, 0.18), "log")
	_beam(mechanism, Vector3(-0.31, 0.59, 0), Vector3(0.31, 0.59, 0), 0.161, "cut")
	_beam(mechanism, Vector3(0.35, 0.59, 0), Vector3(0.35, 1.03, 0.23), 0.054, "iron")
	_sphere(mechanism, Vector3(0.35, 1.03, 0.23), Vector3(0.115, 0.10, 0.1), "river_cloth")
	_lantern(river, Vector3(11.3, 1.56, 3.75))


func _build_yard() -> void:
	var yard := _branch(self, "WorkingYard")
	preload("res://outpost/settlement.gd").dress(yard, _materials.snow)
	var bench := _branch(yard, "Workbench", Vector3(-6.1, 0.0, 3.95))
	_solid(bench, Vector3.UP * 0.43, Vector3(2.14, 0.86, 0.98)).collision_layer = 4
	for z in [-0.28, 0.28]:
		for x in [-0.85, 0.85]:
			_box(bench, Vector3(x, 0.37, z), Vector3(0.16, 0.74, 0.16), "dark")
	for index in range(4):
		_box(bench, Vector3(0.0, 0.8, -0.38 + 0.248 * index), Vector3(2.14, 0.142, 0.235), "pale")
	preload("res://outpost/trading_post.gd").dress(self, bench)
	_crate(yard, Vector3(-3.95, 0, 3.06), 0.69)
	_crate(yard, Vector3(-4.47, 0, 3.37), 0.54)
	_crate(yard, Vector3(5.19, 0, -1.60), 0.7)
	_crate(yard, Vector3(6.03, 0, -1.75), 0.59)
	_crate(yard, Vector3(5.19, 0.7, -1.60), 0.56)
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 3.35, 0.0, 12.3)
		_solid(yard, at + Vector3.UP * 0.77, Vector3(0.13, 1.54, 0.13))
		_box(yard, at + Vector3.UP * 0.77, Vector3(0.125, 1.54, 0.125), "wood")
		_lantern(yard, at + Vector3.UP * 1.55)
	for index in range(15):
		var at := Vector3(-29.0 + _rng.randf() * 7.0, 0.02, -12.0 + _rng.randf() * 41.0)
		_sphere(yard, at, Vector3(0.8, 0.48, 0.64) * _rng.randf_range(0.6, 1.45), "rock")


# The bundle sits on the workbench until collected. Build it after static batching
# so that taking it leaves the bench and its collision intact on mobile too.
func timber_bundle(at: Vector3) -> Node3D:
	# Three short, bound logs rest on the bottom row of loose stock.
	var pile := _branch(self,"TimberStack",at)
	var bundle := _branch(self,"TimberBundle",at+Vector3.UP*0.202)
	for row in 3:
		for i in 3-row:
			var parent := pile if row == 0 else bundle
			var center := Vector3(0,0.108+maxi(0,row-1)*0.174,(i-1+row*0.5)*0.212)
			var half := (0.80 if row==0 else 0.447) + 0.023*cos(3.7*i+row)
			_cylinder(parent,center,0.103,0.106,half*2.0,"log",14).rotation.z = PI*0.5
			for side: float in [-1,1]:
				var end := center + Vector3.RIGHT*side*half
				_cylinder(parent,end,0.087,0.087,0.006,"cut",14).rotation.z = PI*0.5
	for x: float in [-0.32,0.32]:
		var loop := [Vector3(x,0.01,-0.13), Vector3(x,0.01,0.13), Vector3(x,0.103,0.227),
			Vector3(x,0.388,0.067),Vector3(x,0.388,-0.067),Vector3(x,0.103,-0.227)]
		for i in loop.size(): _beam(bundle,loop[i-1],loop[i],0.018,"cloth")
		_beam(bundle,Vector3(x,0.386,0),Vector3(x,0.482,0),0.016,"cloth")
		_sphere(bundle,Vector3(x,0.478,0),Vector3.ONE*0.058,"cloth")
	_beam(bundle,Vector3(-0.321,0.482,0),Vector3(0.321,0.482,0),0.019,"dark")
	_beam(bundle,Vector3(-0.265,0.482,0),Vector3(0.265,0.482,0),0.021,"cloth")
	if _mobile:
		MobileScenery.rigid(pile)
		MobileScenery.rigid(bundle)
	return bundle


func _make_gate_dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = "GateImpact"
	dust.position = Vector3(0.0, 1.03, -0.24)
	dust.one_shot = true
	dust.emitting = false
	dust.amount = 31
	dust.lifetime = 0.72
	dust.explosiveness = 0.94
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.48, 0.63, 0.054)
	dust.direction = Vector3(0.0, 0.58, -1.0)
	dust.spread = 44.0
	dust.gravity = Vector3(0.0, -5.3, 0.0)
	dust.initial_velocity_min = 1.26
	dust.initial_velocity_max = 3.3
	dust.angular_velocity_min = -90.0
	dust.angular_velocity_max = 110.0
	dust.scale_amount_min = 0.65
	dust.scale_amount_max = 1.63
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shard := BoxMesh.new()
	shard.size = Vector3(0.037, 0.10, 0.026)
	shard.material = _materials["cut"]
	dust.mesh = shard
	return dust


func _crate(parent: Node3D, pos: Vector3, size: float) -> void:
	var crate := _branch(parent, "SupplyCrate", pos)
	_solid(crate, Vector3.UP * size / 2, Vector3.ONE * size).collision_layer = 4
	_box(crate, Vector3.UP * size / 2.0, Vector3.ONE * size, "wood")
	for x in [-0.4, 0.4]:
		_box(crate, Vector3(x * size, size / 2.0, size * 0.511), Vector3(0.11, size, 0.07), "pale")
	for h in [0.12, 0.86]:
		_box(crate, Vector3(0.0, h * size, size * 0.556), Vector3(size, 0.07, 0.055), "cut")
	var lid := _show_mesh(crate,Vector3(0,size,0),_snowdrift(),"snow")
	lid.scale = Vector3(size*0.56,0.087,size*0.47)
	lid.rotation.y = sin(pos.x*2.43)


func _build_distance() -> void:
	preload("res://world/scenery/headlands.gd").build(self,_materials)
	preload("res://world/scenery/shipping.gd").wreck(get_node("Terrain"),_materials)
	var clearing := StaticBody3D.new()
	clearing.name = "SouthClearing"
	add_child(clearing)
	preload("res://outpost/clearing.gd").new().build(clearing, _materials.rock, _materials.snow)
	var forest := _branch(self, "Forest")
	var woodland := StaticBody3D.new()
	woodland.name = "TreeTrunks"
	forest.add_child(woodland)
	var trunks: Array[Transform3D] = []
	var close_spruce: Array[Transform3D] = []
	var ridge_spruce: Array[Transform3D] = []
	var shore_spruce: Array[Transform3D] = []
	# Groves frame the gate and the crossing, while the center path stays clear.
	var groves := [
		[Vector2(-18.5, 4.8), Vector2(3.0, 9.6), 12],
		[Vector2(-14.8, -13.0), Vector2(6.8, 3.2), 11],
		[Vector2(2.1, -15.5), Vector2(8.4, 4.0), 11],
		[Vector2(8.4, 22.0), Vector2(5.2, 3.4), 9],
		[Vector2(27.8, -7.0), Vector2(2.0, 6.5), 10],
		[Vector2(27.7, 11.2), Vector2(2.9, 5.2), 9],
		[Vector2(-6.4, 29.5), Vector2(3.0, 2.54), 9],
		[Vector2(5.1, 31.3), Vector2(2.7, 1.52), 6],
		[Vector2(-13.4, 26.56), Vector2(4.8, .72), 10],
		[Vector2(-23.78, 16.25), Vector2(1.05, .69), 4],
		[Vector2(-9.16, 20.44), Vector2(.53, .93), 4],
		[Vector2(-24.63, -9.43), Vector2(1.31,2.83), 7],
	]
	for grove_index in groves.size():
		var grove: Array = groves[grove_index]
		var center: Vector2 = grove[0]
		var radius: Vector2 = grove[1]
		var count: int = grove[2]
		for index in count:
			var at := Vector3(center.x + _rng.randf_range(-radius.x, radius.x), 0.0,
				center.y + _rng.randf_range(-radius.y, radius.y))
			# Keep the east-bank loading slip and winch lane free of trunks.
			if grove_index == 4 and at.z > -9.65 and at.z < -3.35:
				at.z -= 6.4
			# Thin the four working clearings before placing *either* needles
			# or collision trunks. Keep the RNG sequence of the other groves.
			if grove_index == 0 and at.z < 0.36: at.z += 5.4
			if grove_index == 1 and at.x < -14.0 and at.z > -13.7: at.z -= 4.25
			if grove_index == 3 and at.x < 10.0: at.x += 7.0
			if grove_index == 4 and at.z > -11.4: at.x += 4.4
			var height := _rng.randf_range(2.45, 6.25) if grove_index < 6 else _rng.randf_range(3.9, 7.8)
			var turn := _rng.randf_range(0.0, TAU)
			var trunk_height := height * 0.97
			trunks.append(_scaled(at + Vector3.UP * trunk_height * 0.48,
				Vector3(height * 0.049, trunk_height, height * 0.049), turn))
			var trunk := CylinderShape3D.new()
			trunk.height = trunk_height
			trunk.radius = height * 0.022
			var shape := CollisionShape3D.new()
			shape.position = at + Vector3.UP * trunk_height * 0.48
			shape.shape = trunk
			woodland.add_child(shape)
			var width := height * (0.85 + fposmod(turn, 1.0) * 0.30)
			var tree := _scaled(at, Vector3(width, height, width), turn)
			if grove_index in [0, 3, 5, 6] and index % 2 == 0:
				close_spruce.append(tree)
			elif (grove_index + index) % 2 == 0:
				ridge_spruce.append(tree)
			else:
				shore_spruce.append(tree)
	_forest_batch(forest, _unit_cone(0.07, 0.50, 7), trunks, "dark")
	_forest_batch(forest, _phone_scenery.spruce(0) if _mobile else Landscape.pine(39167,5), close_spruce, "", 0)
	_forest_batch(forest, _phone_scenery.spruce(1) if _mobile else Landscape.pine(21740,3), ridge_spruce, "", 1)
	_forest_batch(forest, _phone_scenery.spruce(2) if _mobile else Landscape.pine(68741,2), shore_spruce, "", 2)
	var scree := MeshInstance3D.new()
	scree.name = "ShoreStones"
	scree.mesh = Geometry.shape("stones", Landscape.shore_stones.bind(64491))
	scree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scree)
	scree.create_trimesh_collision()

func _forest_batch(forest: Node3D, mesh: Mesh, trees: Array[Transform3D], surface := "", variant := -1) -> void:
	if not _mobile:
		_batch(forest,mesh,trees,surface)
		return
	# Keep distant shores separate without submitting a draw per small grove.
	var stands := {}
	for tree in trees:
		var grid := Vector2i(floori(tree.origin.x / 38.0),floori(tree.origin.z / 38.0))
		if not stands.has(grid):
			var slots: Array[Transform3D] = []
			stands[grid] = slots
		stands[grid].append(tree)
	for cluster: Array[Transform3D] in stands.values():
		var batch := _batch(forest,mesh,cluster,surface)
		if variant >= 0: _phone_scenery.register_spruce(batch,variant)


func _make_tracks() -> void:
	_tracks.name = "Footprints"
	add_child(_tracks)

func track_footstep(position: Vector3, yaw: float) -> void:
	var local := _tracks.to_local(position)
	local.y = maxf(0.014,local.y+0.011)
	_tracks.stamp(local,yaw-global_rotation.y)


func _chimney_smoke(lodge: Node3D, at: Vector3) -> void:
	var exhaust := CPUParticles3D.new()
	_chimneys.append(exhaust)
	exhaust.name = "ChimneySmoke"
	exhaust.position = at
	exhaust.amount = 16 if _mobile else 34
	exhaust.lifetime = 4.0
	exhaust.preprocess = 0.5 if _mobile else 3.0
	exhaust.direction = Vector3(0.22, 1.0, -0.08)
	exhaust.spread = 7.0
	exhaust.gravity = Vector3(0.55, 0.0, -0.03)
	exhaust.initial_velocity_min = 0.52
	exhaust.initial_velocity_max = 0.68
	exhaust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.34, 1.0])
	fade.colors = PackedColorArray([Color(0.59, 0.64, 0.69, 0.13),
		Color(0.50, 0.57, 0.64, 0.11), Color(0.49, 0.55, 0.63, 0.0)])
	exhaust.color_ramp = fade
	var expansion := Curve.new()
	expansion.add_point(Vector2(0.0,0.19))
	expansion.add_point(Vector2(1.0,1.0))
	exhaust.scale_amount_curve = expansion
	var cloud := QuadMesh.new()
	cloud.size = Vector2(2.15,1.78)
	var surface := StandardMaterial3D.new()
	surface.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5,0.5)
	soft.fill_to = Vector2(0.98,0.5)
	soft.width = 64
	soft.height = 64
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0,0.46,1.0])
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.38), Color(1,1,1,0)])
	surface.albedo_texture = soft
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.vertex_color_use_as_albedo = true
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud.material = surface
	exhaust.mesh = cloud
	lodge.add_child(exhaust)


func _make_snowfall() -> void:
	var snow := CPUParticles3D.new()
	snow.name = "Snowfall"
	snow.amount = 124 if _mobile else 510
	snow.lifetime = 7.8
	snow.preprocess = 1.6 if _mobile else 7.8
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(23.0, 2.6, 27.0)
	snow.position = Vector3(0.0, 8.4, 4.0)
	snow.direction = Vector3(0.54, -1.0, -0.27)
	snow.spread = 17.0
	snow.gravity = Vector3(0.05, -0.15, 0.03)
	snow.initial_velocity_min = 0.8
	snow.initial_velocity_max = 1.56
	snow.scale_amount_min = 0.35
	snow.scale_amount_max = 1.18
	var flake := SphereMesh.new()
	flake.radial_segments = 5
	flake.rings = 2
	flake.radius = 0.016
	flake.height = 0.032
	flake.material = _materials["flake"]
	snow.mesh = flake
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)


func _exit_tree() -> void:
	if is_instance_valid(_wind):
		_wind.stop()
		_wind.stream = null


func _play_wind() -> void:
	var path := "res://assets/audio/wind.wav"
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamWAV
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	_wind = AudioStreamPlayer.new()
	_wind.name = "WinterWind"
	_wind.stream = stream
	_wind.volume_db = -17.0
	add_child(_wind)
	if DisplayServer.get_name() != "headless":
		_wind.play()


func _lantern(parent: Node3D, point: Vector3) -> void:
	var lantern := _branch(parent, "Lantern", point)
	_cylinder(lantern, Vector3(0, -0.15, 0), 0.123, 0.128, 0.065, "iron", 7)
	_cylinder(lantern, Vector3(0, 0.16, 0), 0.083, 0.137, 0.078, "iron", 7)
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + PI / 4.0
		_box(lantern, Vector3(cos(angle) * 0.105, 0, sin(angle) * 0.105), Vector3(0.023, 0.31, 0.023), "iron")
	var flame := _sphere(lantern, Vector3.ZERO, Vector3(0.124, 0.197, 0.119), "ember")
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core := _sphere(lantern, Vector3(0.0, -0.028, 0.038), Vector3(0.056, 0.098, 0.043), "core")
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color("#ffac63")
	light.light_energy = 1.47
	light.omni_range = 4.9
	light.omni_attenuation = 1.5
	lantern.add_child(light)
	_lamps.append(light)
	_flames.append(flame)


func _material(color: Color, roughness := 0.84, emission := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material


func _scanned_surface(albedo: Texture2D, normal: Texture2D, tint: Color,
		tiles_per_meter: float, triplanar := false) -> StandardMaterial3D:
	var material := _material(tint, 0.89)
	material.albedo_texture = albedo
	material.normal_enabled = true
	material.normal_texture = normal
	material.normal_scale = 0.76
	material.uv1_scale = Vector3.ONE * tiles_per_meter
	material.uv1_triplanar = triplanar
	material.uv1_world_triplanar = triplanar
	return material


func _timber(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.set_meta("stain",color)
	_wood.append(material)
	_finish_board(material,_mobile and _mode<=0)
	return material


func _finish_board(material: ShaderMaterial, compact: bool) -> void:
	material.shader = preload("res://assets/materials/mobile_timber.gdshader") if compact else TIMBER
	material.set_shader_parameter("base_color",material.get_meta("stain"))
	material.set_shader_parameter("grain",TIMBER_SCAN)
	if not compact: material.set_shader_parameter("grain_normal",TIMBER_NORMAL)


func _shader(code: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = code
	return material


func _branch(parent: Node3D, label: String, at := Vector3.ZERO) -> Node3D:
	var branch := Node3D.new()
	branch.name = label
	parent.add_child(branch)
	branch.position = at
	return branch


func _show_mesh(parent: Node3D, at: Vector3, model: Mesh, surface: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = model
	piece.material_override = _materials[surface]
	parent.add_child(piece)
	piece.position = at
	return piece


func _box(parent: Node3D, at: Vector3, size: Vector3, surface: String) -> MeshInstance3D:
	var model := BoxMesh.new()
	model.size = size
	return _show_mesh(parent, at, model, surface)


func _sphere(parent: Node3D, at: Vector3, size: Vector3, surface: String) -> MeshInstance3D:
	var model := SphereMesh.new()
	model.radius = 0.5
	model.height = 1.0
	model.radial_segments = 10
	model.rings = 5
	var piece := _show_mesh(parent, at, model, surface)
	piece.scale = size
	return piece


func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, height: float,
		surface: String, sides: int = 8) -> MeshInstance3D:
	var model := _unit_cone(top, bottom, sides)
	model.height = height
	return _show_mesh(parent, at, model, surface)


func _unit_cone(top: float, bottom: float, sides: int) -> CylinderMesh:
	var model := CylinderMesh.new()
	model.top_radius = top
	model.bottom_radius = bottom
	model.height = 1.0
	model.radial_segments = sides
	model.rings = 0
	return model


func _disc(parent: Node3D, at: Vector3, radius: float, surface: String, rotation: Vector3) -> void:
	var mesh := _cylinder(parent, at, radius, radius, 0.014, surface, 8)
	mesh.rotation = rotation
	var ring := _cylinder(mesh, Vector3(0.0, 0.009, 0.0), radius * 0.66, radius * 0.66, 0.006, "pale", 8)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _beam(parent: Node3D, start: Vector3, end: Vector3, radius: float, surface: String) -> MeshInstance3D:
	var direction := end - start
	var mesh := _cylinder(parent, (end + start) * 0.5, radius, radius * 1.02, direction.length(), surface, 7)
	mesh.quaternion = Quaternion(Vector3.UP, direction.normalized())
	return mesh


func _solid(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	collision.shape = bounds
	body.add_child(collision)
	parent.add_child(body)
	body.position = pos
	return body


func _scaled(at: Vector3, size: Vector3, turn: float) -> Transform3D:
	var basis := Basis(Vector3.UP, turn).scaled(size)
	return Transform3D(basis, at)


func _batch(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], surface := "") -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for index in transforms.size():
		instances.set_instance_transform(index, transforms[index])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = instances
	if not surface.is_empty():
		batch.material_override = _materials[surface]
	parent.add_child(batch)
	return instances


func _build_village() -> void:
	var village := _branch(self, "Bearicado")
	_cabin(village, "NetMenders", Vector3(-8.0, 0.0, -6.9), -0.15, "blue_boards", 0.83)
	_cabin(village, "Watchkeepers", Vector3(7.25, 0.0, -6.04), 0.24, "red_boards", 0.92)
	_cabin(village, "Boathouse", Vector3(-15.9, 0.0, -6.5), -0.27, "blue_boards", 0.89)
	_watchtower(village, Vector3(-5.85, 0.0, 8.72))
	_add_village_sign(village)
	_shore_dock(village, Vector3(-22.65, -0.18, 25.3))


func _cabin(parent: Node3D, label: String, at: Vector3, yaw: float, siding: String, size: float) -> void:
	Architecture.cabin(parent, label, at, yaw, siding, size, _materials, _mobile)


func _watchtower(parent: Node3D, at: Vector3) -> void:
	var tower := _branch(parent, "BeaconTower", at)
	var floor_height := 3.12
	for x in [-1.04, 1.04]:
		for z in [-0.91, 0.91]:
			_solid(tower, Vector3(x, 1.70, z), Vector3(0.30, 3.40, 0.30))
			var footing := _box(tower, Vector3(x, 0.17, z), Vector3(0.62, 0.34, 0.57), "blue_stone")
			footing.rotation.y = 0.12 * signf(x * z)
			_box(tower, Vector3(x, 0.32, z), Vector3(0.52, 0.15, 0.47), "stone")
			_box(tower, Vector3(x, 1.90, z), Vector3(0.28, 3.41, 0.29), "log")
			for level in [0.58, 2.72]:
				_box(tower, Vector3(x, level, z), Vector3(0.293, 0.073, 0.306), "iron")
	for x in [-1.05, 1.05]:
		_tower_brace(tower, Vector3(x, 0.55, -0.88), Vector3(x, 2.94, 0.87), 0.09, "pale")
		_tower_brace(tower, Vector3(x, 0.55, 0.87), Vector3(x, 2.94, -0.88), 0.09, "dark")
	for z in [-0.92, 0.92]:
		_tower_brace(tower, Vector3(-1.05, 0.65, z), Vector3(1.04, 2.91, z), 0.09, "pale")
		_box(tower, Vector3(0.0, 2.75, z), Vector3(2.43, 0.25, 0.18), "dark")
	_box(tower, Vector3(0.0, floor_height, 0.0), Vector3(2.63, 0.24, 2.37), "wood")
	for side in [-1.0, 1.0]:
		for plank in range(9):
			var at_board := -0.92 + plank * 0.23
			var stain := "wood" if plank in [1, 6] else "red_boards"
			_box(tower, Vector3(side * 1.07, 3.55, at_board), Vector3(0.10, 0.68, 0.221), stain)
			_box(tower, Vector3(at_board, 3.55, side * 1.02), Vector3(0.221, 0.68, 0.10), stain)
		for z in [-1.02, 1.02]:
			_box(tower, Vector3(side * 1.1, 3.91, z), Vector3(0.19, 1.61, 0.17), "log")
		_box(tower, Vector3(side * 1.08, 3.91, 0.0), Vector3(0.17, 0.11, 2.15), "dark")
		_box(tower, Vector3(0, 3.91, side * 1.02), Vector3(2.24, 0.11, 0.16), "dark")
	_box(tower, Vector3(0.0, 3.47, 0.0), Vector3(1.31, 0.11, 1.25), "stone")
	_lantern(tower, Vector3(0.0, 4.00, -0.64))
	_lantern(tower, Vector3(0.0, 4.00, 0.58))
	_build_roof(tower, 1.49, 4.55, 5.40, 1.27)
	_beam(tower, Vector3(1.34, 4.14, 0.91), Vector3(1.34, 6.14, 0.91), 0.047, "cut")
	_pennant(tower, Vector3(1.34, 5.99, 0.91), 1.0)
	_solid(tower, Vector3(0.0, floor_height, 0.0), Vector3(2.63, 0.24, 2.37))


func _tower_brace(tower: Node3D, start: Vector3, end: Vector3, radius: float, surface: String) -> void:
	var beam := _beam(tower, start, end, radius, surface)
	var solid := _solid(tower, beam.position, Vector3(radius * 2, start.distance_to(end), radius * 2))
	solid.quaternion = beam.quaternion


func _add_village_sign(parent: Node3D) -> void:
	var sign_post := _branch(parent, "VillageSign", Vector3(4.81, 0.0, 8.91))
	sign_post.rotation.y = -0.13
	_solid(sign_post, Vector3(0, 1.09, 0), Vector3(0.15, 2.18, 0.15))
	_solid(sign_post, Vector3(0.35, 1.61, -0.07), Vector3(1.15, 0.46, 0.10))
	_box(sign_post, Vector3(0, 1.09, 0), Vector3(0.15, 2.18, 0.15), "dark")
	_box(sign_post, Vector3(0.35, 1.91, 0), Vector3(0.89, 0.099, 0.1), "pale")
	_box(sign_post, Vector3(0.35, 1.59, -0.07), Vector3(1.15, 0.42, 0.09), "dark")
	_box(sign_post, Vector3(0.35, 1.812, -0.07), Vector3(1.19, 0.06, 0.10), "snow")
	var text := Label3D.new()
	text.text = "BEARICADO"
	text.font_size = 30
	text.outline_size = 2
	text.pixel_size = 0.00245
	text.modulate = Color("#f0cb91")
	text.outline_modulate = Color("#37272d")
	text.position = Vector3(0.35, 1.59, -0.121)
	text.rotation.y = PI
	sign_post.add_child(text)


func _pennant(parent: Node3D, at: Vector3, length_scale: float) -> void:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(0.0, 0.0, 0)
	var b := Vector3(0.0, -0.47, 0)
	var c := Vector3(0.58, -0.44, -0.16)
	var d := Vector3(0.64, -0.03, -0.18)
	var tip := Vector3(1.35, -0.19, -0.12)
	var points := [a,b,c,a,c,d,d,c,tip]
	for side in 2:
		if side>0: points.reverse()
		for point: Vector3 in points:
			cloth.set_smooth_group(side)
			cloth.add_vertex(point * length_scale)
	cloth.generate_normals()
	cloth.index()
	var flag := _show_mesh(parent, at, cloth.commit(), "cloth")
	flag.material_override = _materials.cloth
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _shore_dock(parent: Node3D, at: Vector3) -> void:
	var dock := _branch(parent, "OldJetty", at)
	dock.rotation.y = 0.24
	const GRADE := 0.16
	# A short buried toe brings the changing snow shelf flush with the first board.
	var toe := _solid(dock, Vector3(0, 0.031, -1.03), Vector3(1.66, 0.09, 1.59))
	toe.rotation.x = -0.042
	toe.set_meta("footing","boards")
	var sill := _box(dock, toe.position, Vector3(1.66, 0.09, 1.59), "wood")
	sill.rotation.x = toe.rotation.x
	var deck := _solid(dock, Vector3(0, -GRADE*2.8, 2.8), Vector3(1.72, 0.13, 6.17))
	deck.rotation.x = atan(GRADE)
	deck.set_meta("footing","boards")
	for index in range(11):
		var distance := index * 0.56
		var y := -distance * GRADE
		var plank := _box(dock, Vector3(0.0, y, distance), Vector3(1.72, 0.13, 0.537), "pale" if index % 4 == 1 else "wood")
		plank.rotation.x = atan(GRADE)
		if index % 3 == 0:
			for side in [-1.0, 1.0]:
				_box(dock, Vector3(side * 0.78, y - 0.39, distance), Vector3(0.16, 2.70, 0.17), "dark")
	for side in [-1.0, 1.0]:
		var middle := Vector3(side * 0.79, -GRADE * 2.52, 2.52)
		for level in [0.49, 0.89]:
			var rail := _box(dock, middle + Vector3.UP * level, Vector3(0.075, 0.08, 5.43), "cut")
			rail.rotation.x = atan(GRADE)
		var edge := _solid(dock, middle + Vector3.UP * 0.48, Vector3(0.13, 0.88, 5.39))
		edge.rotation.x = atan(GRADE)
	_crate(dock, Vector3(-1.25, 0.0, 0.45), 0.56)
