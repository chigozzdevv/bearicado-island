extends Node3D
## A single mould goes from the furnace to the village. The ram falls by
## gravity, the tray yields to traffic and the lift takes up the slack.
const F := preload("res://world/scenery/foundry.gd")
const Batch := preload("res://world/scenery/batch.gd")
const Vapour := preload("res://characters/visuals/expression.gd")
const RAISED := 2.013
const CONTACT := .363
const DECK := 1.204
const TRAVEL := 3.578
const ROPES := [Vector3(-.727,0.,0),Vector3(.727,0.,0)]
var tray: Node3D
var hammer: Node3D
var lever: Node3D
var wheel: Node3D
var stamped := false
var cooled := 0.
var _age := 0.
var _fall := 0.
var _time := 0.
var _speed := 1.
var _prev := 0
var _strands: Array[MeshInstance3D] = []
var _runner: MeshInstance3D
var _spray: CPUParticles3D
var _mist: CPUParticles3D
var _sparks: CPUParticles3D
var _blocked := PhysicsShapeQueryParameters3D.new()


func install(site,conditions: String) -> void:
	var w = site.world
	_speed = float({"storm":.77,"red":.87,"frost":.94,"thaw":1.17}.get(conditions,1.))
	Batch.mount(self,w._materials,"StampWorks",F.works)
	hammer = Batch.mount(self,w._materials,"DropHammer",F.head)
	hammer.position = F.STAMP+Vector3.UP*RAISED
	lever = Batch.mount(self,w._materials,"HammerTrip",F.trip)
	lever.position = F.LEVER
	wheel = site.wheel(F.VALVE,"blue_boards")
	w._solid(self,F.STAMP+Vector3.UP*1.418,Vector3(1.919,2.868,1.441))
	w._solid(self,F.LEVER-Vector3.UP*.261,Vector3(.238,1.179,.241))
	w._solid(self,F.LIFT+Vector3(0,1.227,-1.266),Vector3(2.515,2.508,1.024))
	for s in [-1,1]:
		w._solid(self,F.LIFT+Vector3(1.253*s,2.25,-.818),Vector3(.262,4.52,.263))
	w._solid(self,F.LIFT+Vector3(1.072,.648,-.164),Vector3(.322,1.403,.29))
	w._solid(self,F.WALL+Vector3(0,.616,0),Vector3(2.582,1.251,.859))
	tray = Batch.mount(self,w._materials,"PlateCarrier",F.mould)
	tray.position = F.DIE
	w._solid(tray,Vector3.UP*.17,Vector3(1.551,.334,.57)).collision_layer = 4
	var room := BoxShape3D.new()
	room.size = Vector3(.193,1.728,.63)
	_blocked.shape = room
	_blocked.collision_mask = 2|8
	_runner = Batch.mount(self,w._materials,"GantryRunner",F.trolley)
	_runner.position = F.LIFT+Vector3.UP*(F.HEIGHT-.228)
	for side in ROPES:
		_strands.append(w._cylinder(self,Vector3.ZERO,.021,.021,1.,"cut",7))
	_lines(_runner.position+Vector3.DOWN*.713)
	_effects(w)


func _effects(w) -> void:
	_mist = Vapour.breath(self)
	_mist.position = F.LIFT+Vector3(.224,.39,0.)
	_mist.direction = Vector3(-.3,1.,.04)
	_mist.initial_velocity_min = 1.54
	_mist.initial_velocity_max = 2.654
	_mist.spread = 36.
	_mist.one_shot = false
	_mist.explosiveness = 0.
	_mist.lifetime = 1.62
	_mist.amount = 39 if not w._mobile else 23
	_mist.scale_amount_min = 1.9
	_mist.scale_amount_max = 5.2
	_mist.gravity = Vector3(-.068,.53,-.129)
	_mist.emitting = false
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.amount = 71 if w._mobile else 149
	_sparks.one_shot = true
	_sparks.lifetime = .495
	_sparks.explosiveness = .967
	_sparks.direction = Vector3(.223,.414,1.)
	_sparks.initial_velocity_min = 2.566
	_sparks.initial_velocity_max = 6.894
	_sparks.spread = 76.
	_sparks.gravity = Vector3(0,-11.829,0)
	_sparks.position = F.STAMP+Vector3(0,.631,.625)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(.685,.037,.08)
	_sparks.mesh = _fleck(w._materials.core,Vector3(.024,.024,.059))
	add_child(_sparks)
	_spray = CPUParticles3D.new()
	_spray.amount = 46 if w._mobile else 86
	_spray.emitting = false
	_spray.lifetime = .388
	_spray.direction = Vector3(-1.,-.218,0.)
	_spray.spread = 9.
	_spray.gravity = Vector3(0,-9.81,0)
	_spray.initial_velocity_min = 2.337
	_spray.initial_velocity_max = 3.845
	_spray.position = F.LIFT+Vector3(.869,1.079,0.)
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(.01,.014,.194)
	_spray.mesh = _fleck(w._materials.snow,Vector3(.046,.025,.02))
	add_child(_spray)


func _fleck(material: Material,size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh


func handle() -> Vector3:
	return lever.global_transform*F.HANDLE


func _lines(hook: Vector3) -> void:
	for i in ROPES.size():
		var strand := _strands[i]
		var end: Vector3 = hook+ROPES[i]
		var origin: Vector3 = _runner.position+ROPES[i]
		var axis := origin-end
		strand.position = (origin+end)*.5
		strand.scale.y = maxf(.01,axis.length())
		strand.quaternion = Quaternion(Vector3.UP,axis.normalized())


func _feed(site,dt: float,from: Vector3,to: Vector3) -> bool:
	if tray.position.x>=to.x-.0001: return true
	_blocked.transform = Transform3D(Basis.IDENTITY,tray.global_position+Vector3(.89,.81,0))
	if not get_world_3d().direct_space_state.intersect_shape(_blocked,1).is_empty():
		site.goal(tray.position,"Clear the rails")
		return false
	_age = minf(1.,_age+dt/3.82)
	tray.position = from.lerp(to,smoothstep(0.,1.,_age))
	if site.founding: site.cargo = tray.position
	var tooth := floori((tray.position.x-from.x)*2.1)
	if tooth!=_prev:
		_prev = tooth
		site.cue.call("gate",tray.position,-17.,.833+.069*(tooth%3))
	if _age<1.: return false
	_age = 0.
	_prev = 0
	return true


func advance(site,state,dt: float,using: bool) -> void:
	match site.stage:
		3:
			site.goal(F.LEVER,"Reach the hammer")
			if not _feed(site,dt,F.DIE,F.STAMP): return
			site.goal(F.LEVER,"Drop the hammer","trip the hammer")
			lever.rotation.z = -1.285*smoothstep(.15,.96,site.work)
			if not site.progress(dt,using, .699): return
			lever.rotation.z = -1.285
			site.step(F.VALVE,"Reach the cooling valve")
		4:
			site.goal(F.VALVE,"Reach the cooling valve")
			if not _strike(site,dt): return
			if not _feed(site,dt,F.STAMP,F.LIFT): return
			site.goal(F.VALVE,"Cool the plates","open the valve")
			wheel.rotation.z = site.work*TAU
			if not site.progress(dt,using,1.86): return
			_spray.emitting = true
			site.cue.call("quench",F.LIFT,-6.)
			site.step(F.LIFT,"Cover the lift")
			if site.founding: site.defend(F.VALVE,"lift")
		5:
			if _send(site,dt): site.earned(state,"Keep the lift safe",0 if site.founding else 12)


func _strike(site,dt: float) -> bool:
	if _fall>=1.472: return true
	_fall += dt
	var down := minf(RAISED-CONTACT,4.905*_fall*_fall)
	var reset := smoothstep(.895,1.461,_fall)
	hammer.position.y = RAISED - down*(1.-reset)
	lever.rotation.z = -1.285*(1.-reset)
	if not stamped and down>=RAISED-CONTACT-.001:
		stamped = true
		_sparks.restart()
		_sparks.emitting = true
		site.cue.call("press",F.STAMP,-5.)
		site.pulse(F.STAMP,6.52)
		site._bars.hide()
		site._struck.show()
		site._hot_light.light_energy = 4.65
		if OS.has_feature("mobile"): Input.vibrate_handheld(72,.71)
	return _fall>1.46


func _send(site,dt: float) -> bool:
	_time += dt*_speed
	cooled = smoothstep(.23,2.314,_time)
	_spray.emitting = _time<1.793
	_mist.emitting = _time>.229 and _time<2.127
	if cooled>0.:
		site._hot.set_shader_parameter("heat",1.-cooled)
		site._hot_light.light_energy = 2.*(1.-cooled)
	var lower := smoothstep(.323,2.126,_time)
	var rise := smoothstep(2.35,5.417,_time)
	var over := smoothstep(5.5,8.52,_time)
	var drop := smoothstep(8.521,10.32,_time)
	_runner.position = F.LIFT.lerp(F.WALL,over)+Vector3.UP*(F.HEIGHT-.228)
	var sway := sin((over-.5)*TAU)*.074
	tray.position = F.LIFT.lerp(F.WALL,over)+Vector3(0,lerpf(TRAVEL*rise,DECK,drop),sway)
	_lines((_runner.position+Vector3.DOWN*.713).lerp(tray.position+Vector3.UP*.21,lower))
	if _time>2.36 and _prev==0:
		_prev=1
		site.cue.call("line_ashore",F.LIFT,-9.,.875)
	if _time<10.32: return false
	site.cue.call("gate",F.WALL,-6.,.74)
	return true
