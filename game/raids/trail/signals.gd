extends Node3D
## The cold basket, the first spark and the open flame share a hand-sized rim.
const Batch := preload("res://world/scenery/batch.gd")
const Watchfire := preload("res://world/scenery/watchfire.gd")
var _flame: MeshInstance3D
var _coals: MeshInstance3D
var _light: OmniLight3D
var _embers: CPUParticles3D
var _age := 0.0
var _surge := 0.
var _spark := 0.
var fuel := 0.0
var _spent := false

func build(winter, at: Vector3) -> void:
	position = at
	Batch.mount(self,winter._materials,"SignalBasket",Watchfire.basket)
	_coals = Batch.mount(self,winter._materials,"Coals",Watchfire.coals)
	_coals.position.y = 1.046
	_flame = MeshInstance3D.new()
	_flame.mesh = _crossed_flame()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/materials/vapour.gdshader")
	mat.set_shader_parameter("flame",true)
	mat.set_shader_parameter("offset",fposmod(at.x*7.4+at.z*3.47,11.))
	_flame.material_override = mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	winter._solid(self, Vector3.UP*0.51, Vector3(0.59,1.02,0.59)).set_meta(&"upright",true)
	_light = OmniLight3D.new()
	_light.light_color = Color("#ffac64")
	_light.omni_range = 8.0
	_light.position.y = 1.74
	add_child(_light)
	_embers = CPUParticles3D.new()
	_embers.position.y = 1.15
	_embers.amount = 21 if winter._mobile else 40
	_embers.emitting = false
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

static var _mesh: ArrayMesh

static func _crossed_flame() -> ArrayMesh:
	if _mesh: return _mesh
	var quads := SurfaceTool.new()
	quads.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 3:
		var across := Vector3.RIGHT.rotated(Vector3.UP,n*PI/3.)
		for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			quads.set_color(Color(1.0-.426*n,1,1))
			quads.set_uv(uv)
			quads.add_vertex(across*(uv.x-.5)+Vector3.UP*(1.-uv.y))
	quads.index()
	_mesh = quads.commit()
	return _mesh


func strike(progress: float) -> void:
	_spark = smoothstep(.44,1.,progress)
	if progress>=1.:
		fuel = 1.
		_spark = 0.
		_surge = 1.


func feed() -> void:
	fuel = minf(1.,fuel+.66)
	_surge = 1.


func burn_out() -> void:
	_spent = true

func _process(delta: float) -> void:
	if _spent:
		fuel = maxf(0.,fuel-delta*.145)
		if fuel==0.: set_process(false)
	if not _light: return
	_age += delta
	_surge = move_toward(_surge,0.,delta*1.24)
	var heat := sqrt(fuel)+.44*sin(_surge*PI)+.17*_spark
	_light.visible = heat>.001
	_embers.emitting = heat>.02
	_coals.visible = heat>.14
	_flame.visible = heat>.001
	if not _flame.visible: return
	_light.light_energy = heat*(2.88+.23*sin(_age*9.4)+.24*sin(_age*19.1))
	_flame.scale = Vector3(.515+.507*heat,heat*(1.49+.096*sin(_age*10)+.081*cos(_age*17)),.515+.507*heat)
	_flame.position.y = 1.04
	_flame.rotation.z = -.095+.046*cos(_age*9.1)


func rim(at: Vector3) -> Vector3:
	var offset := at-global_position
	offset.y = 0
	return global_position+Vector3.UP*1.03+offset.normalized()*.414
