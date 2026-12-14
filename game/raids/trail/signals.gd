extends Node3D
## Reusable visible trail markers. Each lamp has separate wick, sparks and local light.
var flames: Array[Node3D] = []
var _light: OmniLight3D
var _embers: CPUParticles3D
var _age := 0.0
var fuel := 0.0

func build(winter, at: Vector3) -> void:
	position = at
	winter._cylinder(self, Vector3.UP * 0.23, 0.33, 0.45, 0.46, "stone", 12)
	for n in 3:
		var side := Vector3(cos(n*TAU/3),0,sin(n*TAU/3))
		winter._beam(self,side * 0.37,side * 0.19 + Vector3.UP * 1.04,0.065,"dark")
	winter._cylinder(self, Vector3.UP * 0.91, 0.41, 0.18, 0.24, "iron", 18)
	for n in 9:
		var side := Vector3(cos(n*TAU/9),0,sin(n*TAU/9))
		winter._beam(self, side*0.34 + Vector3.UP*0.98, -side*0.18 + Vector3.UP*1.24, 0.058,"log")
	for n in 4:
		var fire := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.90,1.06)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/materials/vapour.gdshader")
		mat.set_shader_parameter("flame",true)
		mat.set_shader_parameter("offset", n*4.03)
		quad.material = mat
		fire.mesh = quad
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.rotation.y = n*PI/4.0
		add_child(fire)
		flames.append(fire)
	winter._solid(self, Vector3.UP*0.51, Vector3(0.59,1.02,0.59))
	_light = OmniLight3D.new()
	_light.light_color = Color("#ffac64")
	_light.omni_range = 8.0
	_light.position.y = 1.74
	add_child(_light)
	_embers = CPUParticles3D.new()
	_embers.position.y = 1.15
	_embers.amount = 38
	_embers.lifetime = 1.65
	_embers.local_coords = false
	_embers.gravity = Vector3(0.65,0.61,0.1)
	_embers.direction = Vector3.UP
	_embers.spread = 27
	_embers.initial_velocity_min = 0.45
	_embers.initial_velocity_max = 1.7
	_embers.scale_amount_min = 0.28
	var spark := BoxMesh.new()
	spark.size = Vector3(0.019,0.04,0.019)
	spark.material = winter._materials.gold
	_embers.mesh = spark
	add_child(_embers)
	_process(0)

func _process(delta: float) -> void:
	if not _light: return
	_age += delta
	_light.light_energy = sqrt(fuel)*(2.82 + 0.3*sin(_age*9.4) + 0.32*sin(_age*19.1))
	_embers.emitting = fuel > 0.01
	for n in flames.size():
		var flame := flames[n]
		flame.visible = fuel > 0.0
		if not flame.visible: continue
		flame.scale.y = sqrt(fuel) * (0.98 + 0.11*sin(_age*10+n*2.6) + 0.06*cos(_age*17-n*1.3))
		flame.position.y = 0.98 + 0.53*flame.scale.y
		flame.rotation.z = -0.09+0.07*cos(_age*9.1 + n)


func rim(at: Vector3) -> Vector3:
	var offset := at-global_position
	offset.y = 0
	return global_position+Vector3.UP*1.03+offset.normalized()*0.395
