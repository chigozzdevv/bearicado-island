extends SceneTree

const Island := preload("res://outpost/island.tscn")
const Profile := preload("res://outpost/profile.gd")
const Graphics := preload("res://outpost/graphics.gd")
var failures := 0

func _breakable_scenery() -> void:
	var winter := preload("res://outpost/winter.gd").new()
	winter._mobile = true
	root.add_child(winter)
	var lamp := winter.get_node("Lodge/Lantern")
	var light: OmniLight3D
	for child in lamp.get_children():
		if child is OmniLight3D: light = child
	var whole: MeshInstance3D = winter.get_node("Lodge/Fittings")
	var finishes: PackedVector2Array = whole.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var glow := false
	for finish in finishes:
		if finish.x == 6.: glow = true
	check(glow and light and winter._flames.is_empty(),"Mobile lanterns share the facade surface and retain working lights")
	var stone: StandardMaterial3D = winter._materials.stone
	var slate: StandardMaterial3D = winter._materials.slate
	check(not stone.normal_texture and not slate.normal_texture,"Performance avoids loading unused normal maps")
	Profile.data().set_value("graphics","mode",1)
	winter.apply_graphics()
	check(stone.normal_enabled and stone.normal_texture and slate.normal_texture and stone.normal_texture!=slate.normal_texture,"Balanced loads both normal maps on demand")
	Profile.data().clear()
	winter.apply_graphics()
	check(not stone.normal_texture and not slate.normal_texture,"Returning to Performance releases both maps")
	var gate := winter._gate_whole
	var plank := winter._gate_pieces[0]
	check(gate.visible and not plank.visible, "The closed gate draws once")
	winter.impact_gate(0.25)
	check(not gate.visible and plank.visible and plank.transform != winter._gate_rest[0], "Separate boards bend on impact")
	winter.impact_gate(1.0)
	for i in 10:
		var timber := winter._gate_pieces[i]
		var height := timber.position.y
		var limit := 0.25 if i >= 2 and i <= 7 else 0.4
		check(height >= 0.07 and height < limit and absf(timber.basis.y.y) < 0.22 and timber.position.z < -0.5,
			"Gate plank %d settles on the village side with a low passage through the middle" % i)
	winter.reset_gate()
	check(gate.visible and not plank.visible and plank.transform == winter._gate_rest[0], "Rebuilt gate restores the original boards")
	var posts := preload("res://raids/night/posts.gd").new()
	winter.add_child(posts)
	posts.configure(winter)
	var sheet := posts._intact
	var board: Node3D = posts._slats[2]
	check(sheet.visible and not board.visible and sheet.get_parent()==posts.wicket,"Whole river boards share the turning wicket")
	var original := board.transform
	posts.sync({"gate":100,"river":62})
	check(not sheet.visible and board.visible and original!=board.transform,"The first impact separates the boards")
	posts.sync({"gate":100,"river":0})
	check(posts._river_body.collision_layer==0 and board.visible,"The broken wicket opens the physical lane")
	posts.sync({"gate":100,"river":100})
	check(sheet.visible and not board.visible and board.transform==original and posts._river_body.collision_layer==1,"River repairs restore the intact wicket and collision")
	posts.free()
	var store := preload("res://raids/night/storehouse.gd").new()
	winter.add_child(store)
	store.build(winter._materials)
	check(store._whole.visible and not store._pieces[0].visible, "Intact storehouse boards share one surface")
	store.damage_to(90)
	check(not store._whole.visible and not store._pieces[0].visible and store._pieces[1].visible, "The first loose board exposes the remaining structure")
	store.damage_to(0)
	check(store.debris_count == 15 and not store._whole.visible, "A breach leaves no intact facade")
	var colors := {}
	for site: String in winter.Daylight.ROUTES:
		winter.set_route_light(site)
		winter.set_market_storm(1.0)
		var sky: Environment = winter.get_node("WinterDusk").environment
		var mist := sky.fog_density
		var tint := sky.fog_light_color
		var sun: Color = winter.get_node("LowWinterSun").light_color
		colors[tint] = true
		winter.set_market_storm(10.0)
		check(sky.fog_density > mist and sky.fog_light_color != tint, "Storm changes visibility at "+site)
		winter.set_market_storm(1.0)
		check(sky.fog_light_color.is_equal_approx(tint) and sun.is_equal_approx(winter.get_node("LowWinterSun").light_color), "Light returns after a storm at "+site)
	check(colors.size() == 8, "Location light survives market updates")
	winter.set_evening(false)
	check(winter._route.is_empty() and winter._twilight.get_shader_parameter("tint") == Vector3.ZERO, "Route lighting clears on return")
	winter.free()


func _clothing_distance() -> void:
	var actor := preload("res://characters/visuals/crew.gd").new()
	actor.role = "runner"
	actor.identity = "Mara"
	root.add_child(actor)
	var outline := actor._distance
	if not outline:
		outline = preload("res://characters/visuals/distance.gd").new()
		outline.dress(actor,Color("315957"),Color("1a3136"),Color("d7a955"),Color("693926"),"hood")
	outline.select(18*18,0)
	outline.follow(actor)
	check(outline.active and not actor._face.visible, "Distant clothing replaces the detailed face")
	var before := outline.pose(actor.global_transform.affine_inverse(),0)
	actor._body.position.y += .08
	outline.follow(actor)
	var after := outline.pose(actor.global_transform.affine_inverse(),0)
	check(after.origin.y > before.origin.y+.075, "Distant clothing follows the chest")
	if DisplayServer.get_name() != "headless":
		check(outline._buffer.get_instance_transform(0).is_equal_approx(after), "Rendered clothing receives the animated pose")
	outline.select(15*15,0)
	check(outline.active, "Small camera movements do not switch outfits")
	outline.select(13*13,0)
	check(not outline.active and actor._face.visible, "Facial animation returns at close range")
	var coat := actor._body.get_node("Mesh") as MeshInstance3D
	check(coat.lod_bias < actor._face.lod_bias, "The coat simplifies before the face on Performance")
	outline.select(2, 2)
	check(is_equal_approx(coat.lod_bias, 1.0), "High restores garment detail")
	actor.free()


func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1

func run() -> void:
	_breakable_scenery()
	_clothing_distance()
	var profile := Profile.data()
	check(Graphics.selected(true)==0 and Graphics.selected(false)==2,"Fresh phones start on Performance and desktops on High")
	profile.set_value("graphics","mode",19)
	check(Graphics.selected(true)==0,"Invalid preferences fall back to the device default")
	profile.clear()
	var app := Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	app._menu.show_page("settings")
	for frame in 3: await process_frame
	var world=app._village.get_node("Winter")
	var buttons=app._menu._column.get_node("Graphics")
	var physics := Engine.physics_ticks_per_second
	for i in 3:
		var option=buttons.get_child(i)
		option.button_pressed=true
		option.pressed.emit()
		await process_frame
		check(Graphics.selected()==i and world._mode==i,option.text+" applies immediately")
		check(world.get_node("LowWinterSun").shadow_enabled==(i!=0),"Shadow budget follows the preset")
		check(Engine.physics_ticks_per_second==physics,"Physics rate stays constant")
	check(is_equal_approx(Graphics.scale_for(960,2400),0.40),"Performance limits the 3D layer on a 2400 pixel screen")
	var control := Graphics.new()
	control.apply(root,true,0)
	control.sample(0.09)
	for i in 63: control.sample(1.0 / 60.0)
	check(control._width == 960, "A single hitch does not resize the scene")
	for second in 3:
		for i in 4: control.sample(0.046)
		for i in 51: control.sample(0.016)
	check(control._width < 960, "Repeated long frames trigger a reduction even at a high average")
	control.apply(root,true,0)
	for i in 21: control.sample(0.05)
	check(control._width==720,"Repeated frame drops reduce the resolution within bounds")
	for i in 1100: control.sample(1.0/60.0)
	check(control._width==960,"Stable frames restore the original limit")
	control.apply(root,true,1)
	for i in 180: control.sample(0.05)
	check(control._width==1440,"Balanced keeps its fixed budget")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
