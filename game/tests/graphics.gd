extends SceneTree

const Island := preload("res://outpost/island.tscn")
const Profile := preload("res://outpost/profile.gd")
const Graphics := preload("res://outpost/graphics.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1

func run() -> void:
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
