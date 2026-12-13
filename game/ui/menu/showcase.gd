extends SubViewportContainer

const Sword := preload("res://characters/defender/sword.gd")

var _blade: Node3D
var _t := 0.0
var _glowing := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	_blade = Sword.new()
	stage.add_child(_blade)
	_blade.position = Vector3(0, -0.41, 0)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.35
	stage.add_child(camera)
	camera.position = Vector3(0.15, 0, 2.15)
	camera.look_at(Vector3(0, 0, 0))
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#abbac5")
	environment.ambient_light_energy = 0.85
	world.environment = environment
	stage.add_child(world)
	_light(stage, Vector3(-2, 2, 3), Color("#ffdeb5"), 2.3)
	_light(stage, Vector3(2, -1, 1), Color("#a5e4fb"), 1.4)


func _light(stage: Node3D, at: Vector3, color: Color, energy: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	stage.add_child(lamp)
	lamp.position = at
	lamp.look_at(Vector3.ZERO)


func display(id: String) -> void:
	_glowing = id in ["ember","frost"]
	_blade.call("set_finish", id)
	_blade.call("set_energy", 0.0, 0.0)


func _process(delta: float) -> void:
	_t += delta
	if _glowing: _blade.call("set_energy",0.49+sin(2.1*_t)*0.18,0.0)
	_blade.rotation = Vector3(-0.08, -0.30 + sin(_t * 0.58) * 0.27, -0.32)
