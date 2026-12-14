extends SceneTree
## Run with a graphics device from game/ via --script ../tools/android/atlas.gd.
## The phone can then show current holdings without a second 3D render.
const Map := preload("res://assets/map/overhead.gd")
const Winter := preload("res://outpost/winter.gd")
const Sites := preload("res://world/settlements.gd")
var view := SubViewport.new()


func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()


func _capture() -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for tick in 3:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Atlas capture requires a graphics device.")
		quit(1)
		return
	view.size = Map.SIZE*Map.SCALE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var world := Winter.new()
	view.add_child(world)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.set_orthogonal(Map.SIZE.y,.2,350.)
	camera.position = Map.CENTRE+Map.TILT
	camera.look_at(Map.CENTRE)
	camera.make_current()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.set_evening(false)
	for specks: CPUParticles3D in world.find_children("*","CPUParticles3D",true,false):
		specks.hide()
	var sky: Environment = world.get_node("WinterDusk").environment
	sky.fog_enabled = false
	sky.ambient_light_color = Color("#99bdd7")
	sky.ambient_light_energy = .41
	var sun: DirectionalLight3D = world.get_node("LowWinterSun")
	sun.light_energy = .78
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 122.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.rotation_degrees = Vector3(-48.,-64.,0.)
	var areas: Array[String] = []
	areas.assign(Map.AREAS.keys())
	Sites.show_sites(world,areas,"")
	Sites.show_sites(world,[],"")
	var tiles := Map.tiles()
	var bottom := 0
	for region: Rect2i in tiles.values(): bottom = maxi(bottom,region.end.y)
	var atlas := Image.create(view.size.x,bottom,false,Image.FORMAT_RGB8)
	var base: Image = await _capture()
	atlas.blit_rect(base,Rect2i(Vector2i.ZERO,base.get_size()),Vector2i.ZERO)
	for id: String in areas:
		var active: Array[String] = [id]
		Sites.show_sites(world,active,"")
		world.set_landing(id=="river",false)
		world.set_ridge(id=="ridge",false)
		var image: Image = await _capture()
		var rect: Rect2i = Map.AREAS[id]
		var clip := Rect2i((rect.position-Map.ORIGIN)*Map.SCALE,rect.size*Map.SCALE)
		atlas.blit_rect(image,clip,tiles[id].position)
	var output := "res://assets/map/settlements.webp"
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	var result := atlas.save_webp(output,true,.965)
	print("Atlas ",atlas.get_size()," ",output)
	root.remove_child(view)
	view.free()
	quit(result)
