extends Node3D
## The water, loose ice, paw strokes and keeper's footing all follow the
## same travelling front. The actual riverbank remains solid on both sides.
const Spill := preload("res://world/scenery/spillway.gd")
const Batch := preload("res://world/scenery/batch.gd")
const Vapour := preload("res://characters/visuals/expression.gd")
const GATE := Spill.GATE
const COUNT := 42
const CAP := 24
const BEADS := 7
var hand: MeshInstance3D
var panel: MeshInstance3D
var mist: CPUParticles3D
var foam: CPUParticles3D
var plates: MultiMeshInstance3D
var wakes: MultiMeshInstance3D
var spray: MultiMeshInstance3D
var _bursts := PackedVector3Array()
var _directions := PackedVector3Array()
var shards: Array[Vector4] = []
var opened := 0.
var pools: Array[MeshInstance3D] = []
var _levels := PackedFloat32Array()
var _clock := 0.
var _last_wake := -10.
var _age := 0.
var _mouth := -1.
var _slot := 0
var _rings: Array[Vector4] = []
var _strokes: Dictionary = {}
var _channel: ShaderMaterial
var _player: Node3D
var _released := false


func build(site) -> void:
	var mat: Dictionary = site.world._materials
	panel = Batch.mount(self,mat,"TideSluice",Spill.panel)
	panel.position = GATE
	site.world._solid(panel,Vector3(.034,1.11,0),Vector3(.49,1.26,1.519))
	hand = Batch.mount(panel,mat,"TideArm",Spill.arm)
	hand.position = Spill.PIVOT
	plates = _instances(Batch.mount(self,mat,"TideIce",Spill.fragment),COUNT)
	wakes = _instances(Batch.mount(self,mat,"TideRipple",Spill.ring),CAP)
	spray = _instances(Batch.mount(self,mat,"TideSpray",Spill.drop),CAP*BEADS)
	_bursts.resize(CAP)
	_directions.resize(CAP*BEADS)
	_levels.resize(CAP)
	_rings.resize(CAP)
	_rings.fill(Vector4(0,-10,0,0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 17279
	for i in COUNT:
		var x := rng.randf_range(14.9,20.36)
		var z := rng.randf_range(12.76,20.27)
		shards.append(Vector4(x, rng.randf_range(.116,.514), z, rng.randf_range(-.36,.36)))
	mist = _jet(GATE+Vector3(1.462,.061,0),1.2,2.4,1.4)
	mist.gravity = Vector3(.74,.26,0)
	mist.scale_amount_min = 1.55
	mist.scale_amount_max = 3.9
	foam = _jet(GATE+Vector3(.947,.233,0),2.65,4.1,.397)
	foam.gravity = Vector3(.53,-6.4,0)
	foam.scale_amount_min = 1.2
	foam.scale_amount_max = 2.
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	foam.emission_box_extents = Vector3(.044,.094,.395)


func _instances(proto: MeshInstance3D, total: int) -> MultiMeshInstance3D:
	var display := MultiMeshInstance3D.new()
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.mesh = proto.mesh
	pool.instance_count = total
	pool.visible_instance_count = 0
	display.multimesh = pool
	display.material_override = proto.material_override
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
	proto.free()
	return display


func _jet(at: Vector3, low: float, high: float, life: float) -> CPUParticles3D:
	var jet := Vapour.breath(self)
	jet.position = at
	jet.direction = Vector3(1,.1,0)
	jet.initial_velocity_min = low
	jet.initial_velocity_max = high
	jet.spread = 22.
	jet.one_shot = false
	jet.explosiveness = 0.
	jet.lifetime = life
	jet.amount = 18
	jet.emitting = false
	return jet


func grip() -> Vector3:
	return hand.global_transform * Spill.GRIP


func release() -> void:
	_released = true
	foam.emitting = true
	mist.emitting = true


func advance(delta: float, channel: ShaderMaterial, position_on_arc: float, seconds: float) -> void:
	hand.rotation.z = smoothstep(.0,1.,position_on_arc)*1.383
	_clock += delta
	if _clock-_last_wake<.91 or wakes.multimesh.visible_instance_count>0: _ripples()
	if not channel: return
	if _channel != channel:
		_channel = channel
		_mouth = -1.
	if _released:
		_age += delta
		if _age-delta<.83: panel.position.y = -1.23*smoothstep(.15,.83,_age)
		opened = minf(1.,_age/seconds)
		foam.emitting = opened<.86
		mist.emitting = opened<1.
		_debris(seconds)
	if opened!=_mouth:
		_mouth = opened
		_channel.set_shader_parameter("brine_front",opened)


func _exit_tree() -> void:
	if _channel: _channel.set_shader_parameter("brine_front",-1.)
	if is_instance_valid(_player):
		_player.wading = 0.
		_player.water_offset = 0.


func depth(at: Vector3) -> float:
	if opened<=0 or at.x<13.74 or at.x>21.5 or at.z<=9. or at.z>=23.: return 0.
	var shore := absf(at.x-17.72-.54*sin(.2*at.z))
	var line := 12.74 + 10.*opened + cos((at.z-GATE.z)*.43)*.67
	var zone := smoothstep(9.,13.,at.z)*(1.-smoothstep(20.5,23.,at.z))
	return (1.-smoothstep(1.31,3.31,shore))*smoothstep(at.x-.71,at.x+.64,line)*zone


# In the basins the water really rises over the bed. The river
# instead displaces swimmers below its ice collision surface.
func pan_level(at: Vector3) -> float:
	if at.z<21.54 or at.z>26.06 or at.x<.73 or at.x>8.87: return 0.
	for basin in pools:
		if absf(at.x-basin.position.x)<1.063:
			return basin.position.y+.045
	return 0.


func soak(at: Vector3,surface: float) -> float:
	return clampf((surface-at.y-.016)*1.68,0.,.26)


func wade(player: Node3D) -> void:
	_player = player
	var at := player.global_position
	var surface := pan_level(at)
	player.wading = depth(at) if surface==0. else soak(at,surface)
	player.water_offset = .411*player.wading if surface==0. else 0.
	if player.wading>.04: stroke(player,1.,player._speed,surface)


func stroke(body: Node3D, mass: float, pace: float, surface := 0.) -> void:
	var key := body.get_instance_id()
	if _strokes.get(key,-1.)>_clock: return
	if surface>0.:
		if pace<.18: return
		mass *= .52
		pace *= .73
	_last_wake = _clock
	_levels[_slot] = surface
	_strokes[key] = _clock + clampf(.69/(.45+pace),.178,.82)
	var where := body.global_position - body.global_basis.z*(mass*.264)
	_rings[_slot] = Vector4(where.x,_clock,where.z, mass*clampf(pace*.37,.45,1.3))
	var side := 1. if _slot%2 else -1.
	_bursts[_slot] = Vector3(where.x,maxf(surface,.066),where.z)+body.global_basis.x*(side*mass*.273)
	if pace>.67:
		for i in BEADS:
			var speed := (.52+.44*sin(1.97*i+where.x))*clampf(.62*pace,.68,1.66)
			var kick := Vector3((.61+.28*cos(i))*side,1.51+.79*sin(i*1.36),(.5-.92*cos(i*2.88)))
			_directions[_slot*BEADS+i] = body.global_basis * kick * speed
	else: _bursts[_slot] = Vector3.ZERO
	_slot = (_slot+1)%CAP


func _ripples() -> void:
	var count := 0
	var count_spray := 0
	for k in CAP:
		var r := _rings[k]
		var time := _clock-r.y
		var age := time/.898
		if age>1.: continue
		var size := (.37+age*1.14)*r.w
		var center := Vector3(r.x+.19*age,.089-age*age*.034,r.z+.101*age)
		if _levels[k]>0.:
			center.y=_levels[k]+.012-age*age*.013
			size *= .53
		var rim := Basis(Vector3.UP,r.y*25.).scaled_local(Vector3(size,.17,size*.83))
		wakes.multimesh.set_instance_transform(count,Transform3D(rim,center))
		count+=1
		if time>.71 or _bursts[k]==Vector3.ZERO: continue
		for i in BEADS:
			var v := _directions[k*BEADS+i]
			var rise := v.y-4.905*time
			if rise<=0.: continue
			var tip := _bursts[k]+v*time+Vector3.DOWN*(4.905*time*time)
			var width := .024*r.w*(1.-age*.64)
			var shape := Basis.from_scale(Vector3(width,width*(1.+absf(rise-.85)*.94),width))
			spray.multimesh.set_instance_transform(count_spray,Transform3D(shape,tip))
			count_spray+=1
	spray.multimesh.visible_instance_count=count_spray
	wakes.multimesh.visible_instance_count=count


func _debris(seconds: float) -> void:
	if _age>seconds+4.: return
	var count := 0
	for piece in shards:
		var start := (piece.x-12.74-cos((piece.z-GATE.z)*.43)*.67)*.1*seconds
		var t := _age-start
		if t<0. or t>3.9: continue
		var wash := 1.-smoothstep(.0,.793,t)
		var scale_by := piece.y*(1.-smoothstep(1.,4.,t)*.56)
		var center := Vector3(piece.x+minf((20.58-piece.x)*.5,t*.295),-.151*smoothstep(2.42,3.89,t),piece.z+piece.w*t)
		center.y += .093+sin(t*5.7+piece.z)*.032+sin(t*4.82)*.253*wash
		var tilt := piece.w*2.39*wash+sin(t*3.47+piece.x)*.091
		var turn := Basis(Vector3.UP,piece.y*13.+t*piece.w*1.7)*Basis(Vector3.BACK,tilt)
		plates.multimesh.set_instance_transform(count,Transform3D(turn.scaled_local(Vector3.ONE*scale_by),center))
		count+=1
	plates.multimesh.visible_instance_count = count
