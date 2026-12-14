extends RefCounted
const Batch := preload("res://world/scenery/batch.gd")
const Smoker := preload("res://world/scenery/smoker.gd")
const Vapour := preload("res://characters/visuals/expression.gd")
const CELLAR := preload("res://world/workshops.gd").SMOKER
const VENT := CELLAR+Smoker.ARM
const LOOP := CELLAR+Smoker.HATCH+Vector3(-.167,0,-.119)
const SLOT := CELLAR+Smoker.DOOR+Vector3.UP*1.12
const SIZE := Vector3(.128,2.095,2.89)
const SLATS := 12
var smoke: CPUParticles3D
var flame := MeshInstance3D.new()
var closed: StaticBody3D
var blocked := false
var _bellows: MeshInstance3D
var _ring: MeshInstance3D
var _cord: MeshInstance3D
var _grille := MultiMesh.new()
var _clear := PhysicsShapeQueryParameters3D.new()
var _shut := -1.

func build(site) -> void:
	var mat: Dictionary = site.world._materials
	_bellows = Batch.mount(site,mat,"Draught",Smoker.draught)
	_bellows.position = VENT
	_ring = Batch.mount(site,mat,"ShutterRope",Smoker.loop)
	_ring.position = LOOP
	_cord = site.world._cylinder(site,LOOP,.016,.016,1.,"cut",7)
	smoke = Vapour.breath(site)
	smoke.position = CELLAR+Smoker.FLUE
	smoke.one_shot = false
	smoke.explosiveness = 0.
	smoke.amount = 25
	smoke.lifetime = 2.75
	smoke.direction = Vector3.UP
	smoke.gravity = Vector3(-1.32,.132,.17)
	smoke.initial_velocity_min = .51
	smoke.initial_velocity_max = 1.15
	smoke.scale_amount_min = 2.6
	smoke.scale_amount_max = 6.54
	var quad := QuadMesh.new()
	quad.size = Vector2(.64,.519)
	flame.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/materials/vapour.gdshader")
	material.set_shader_parameter("flame",true)
	flame.material_override = material
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position = CELLAR+Smoker.BASE+Vector3(-.546,.46,0)
	site.add_child(flame)
	vent(0.)
	var source := Batch.mount(site,mat,"SmokeSlat",Smoker.slat)
	_grille.transform_format=MultiMesh.TRANSFORM_3D
	_grille.mesh=source.mesh
	_grille.instance_count=SLATS
	var curtain := MultiMeshInstance3D.new()
	curtain.multimesh=_grille
	curtain.material_override=source.material_override
	source.free()
	curtain.position = CELLAR+Smoker.DOOR+Vector3.UP*2.174
	site.add_child(curtain)
	_clear.shape = BoxShape3D.new()
	_clear.shape.size = SIZE+Vector3(.485,0,.026)
	_clear.transform.origin = SLOT+Vector3.RIGHT*.193
	_clear.collision_mask = 2|8
	lower(site,0.)

func vent(fraction: float) -> void:
	_bellows.rotation.x = lerpf(-.92,1.74,smoothstep(0.,1.,fraction))
	flame.visible = fraction>.04
	flame.scale = Vector3.ONE*maxf(.01,sqrt(fraction))
	smoke.emitting = fraction>.36

func passage() -> bool:
	blocked = not flame.get_world_3d().direct_space_state.intersect_shape(_clear,1).is_empty()
	return not blocked

func lower(site, fraction: float) -> void:
	var length := smoothstep(.024,1.,fraction)
	if _shut == length: return
	if floori(length*SLATS/3.) > floori(maxf(0.,_shut)*SLATS/3.):
		site.cue.call("board_step",SLOT,-11.,1.24-length*.433)
	_shut = length
	_ring.position = LOOP+Vector3.DOWN*(length*.782)
	site.cable(_cord,LOOP+Vector3.UP*.13,_ring.position+Vector3.UP*.072)
	# Roll the unexposed slats onto the spool instead of stretching them.
	for i in SLATS:
		var dist := length*SLATS*.174-(i+.5)*.174
		var wind := maxf(-dist/.176,0.)
		var radius := .178-.0046*wind
		var off := Vector3(.178-radius*cos(wind),radius*sin(wind)-maxf(0.,dist),0)
		_grille.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,-wind),off))

func seal(site) -> void:
	closed = site.world._solid(site,SLOT,SIZE)
	closed.name = "FishShutter"
	site.rebuilt.emit(SLOT)

func handle(lighting: bool) -> Vector3:
	if lighting: return _bellows.to_global(Vector3(-.223,.284,0))
	return _ring.global_position+Vector3.DOWN*.097
