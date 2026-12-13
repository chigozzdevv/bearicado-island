extends SubViewportContainer
## Live portraits use the same clothes, faces and movements as the people on the ice.
const Human := preload("res://characters/visuals/human.gd")
const ROLES := {"Iven":"wall", "Mara":"runner", "Tova":"traps"}
var faces: Array = []
var camera: Camera3D
var age := 0.0

func stage(first: String, second: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#b9cde5")
	world.environment.ambient_light_energy = 0.68
	view.add_child(world)
	camera = Camera3D.new()
	camera.fov = 36
	view.add_child(camera)
	for i in 2:
		var actor := Human.new()
		actor.role = ROLES[[first, second][i]]
		view.add_child(actor)
		actor.position = Vector3(-0.242,0.0,0.025) if i == 0 else Vector3(0.28,-0.018,-0.19)
		actor.rotation.y = PI + 0.37 if i == 0 else PI - 0.54
		actor.set_pose("brief" if i == 0 else "listen")
		faces.append(actor)
	_light(view, Vector3(-1.8, 1.25, 2.1), Color("#ffcf99"), 0.96)
	_light(view, Vector3(1.4, 1.1, -1.1), Color("#94dfff"), 1.84)
	_light(view, Vector3(0.6, 1.7, 1.7), Color("#d2d9ef"), 0.21)
	_process(0.0)

func _light(view: SubViewport, at: Vector3, tone: Color, energy: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = tone
	sun.light_energy = energy
	view.add_child(sun)
	sun.position = at
	sun.look_at(Vector3.ZERO)

func _process(delta: float) -> void:
	if faces.size() != 2: return
	age += delta
	var line := 0 if age < 5.4 else 1
	for i in 2:
		faces[i].set_pose("brief" if i == line and age < 10.4 else "listen")
	camera.position = Vector3(-0.05 + sin(age * 0.32) * 0.064, 1.55, 2.14 - 0.12 * smoothstep(0.0, 8.0, age))
	camera.look_at(Vector3(0, 1.34, 0))

