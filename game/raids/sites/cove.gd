extends "res://raids/sites/site.gd"
## Two ice nets, one free hand. Approach either flag first. The other
## remains on the ice while the catch is taken to the curing shed.
const Dressing := preload("res://world/scenery/batch.gd")
const Catch := preload("res://world/scenery/catch.gd")
const START := Vector3(23.9,0.10,-3.08)
const NETS := [Vector3(20.12,0.036,-5.67),Vector3(19.64,0.036,-13.26)]
const CELLAR := Works.SMOKER
const Curing := preload("res://raids/sites/curing.gd")
var smoker := Curing.new()
var forage := preload("res://raids/sites/forage.gd").new()
var selected := 0
var _shelf := Vector3.ZERO
var _baskets: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _rings: Array[MeshInstance3D] = []
var _drips: Array[CPUParticles3D] = []

func build() -> void:
	add_child(forage)
	smoker.build(self)
	for spot: Vector3 in NETS:
		var base: Node3D = world._branch(self,"IceNet",spot)
		Dressing.mount(base,world._materials,"IceHole",Catch.net)
		world._solid(base,Vector3(-0.26,0.71,0),Vector3(0.26,1.44,0.42))
		var flag: Node3D = world._branch(base,"Flag",Vector3(-0.22,1.77,0))
		world._pennant(flag,Vector3.ZERO,0.53)
		_poles.append(flag)
		var rope: MeshInstance3D = world._cylinder(base,Vector3.ZERO,0.018,0.018,1.0,"cut",7)
		_rings.append(rope)
		var basket: Node3D = world._branch(base,"Catch")
		_baskets.append(basket)
		Dressing.mount(basket,world._materials,"FishCreel",Catch.basket)
		forage.rack(basket,world._materials)
		var spray := CPUParticles3D.new()
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		spray.emission_box_extents = Vector3(.207,.036,.204)
		spray.position.y = -.169
		spray.emitting = false
		spray.lifetime = .315
		spray.amount = 22
		spray.direction = Vector3.DOWN
		spray.initial_velocity_min = .14
		spray.initial_velocity_max = .61
		spray.gravity = Vector3.DOWN*9.81
		var drop := BoxMesh.new()
		drop.size = Vector3(.009,.051,.009)
		drop.material = world._materials.rime
		spray.mesh = drop
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		basket.add_child(spray)
		_drips.append(spray)
		_haul(_baskets.size()-1,0.0)
	goal(NETS[0],"Haul either net","haul the net","pull")

func _haul(i: int, lift: float) -> void:
	var bucket := _baskets[i]
	var bob := sin(clock*6.2+i*.73)
	var tug := sin(lift*PI)
	bucket.rotation.z = .086*bob*tug
	bucket.rotation.y = .155*sin(clock*1.93+i)*tug
	bucket.position = Vector3(.04,lerpf(-.166,.67,lift)+.018*bob*tug,.025*tug*sin(clock*4.3))
	_drips[i].emitting = lift>.38 and lift<.965
	cable(_rings[i],Vector3(.04,1.62,0),bucket.transform*Vector3.UP*.52)

func tick(delta:float,state,at:Vector3,using:bool) -> void:
	forage.advance(delta,self)
	if complete: return
	if stage>=4:
		_cure(delta,state,using)
		return
	if stage%2==0:
		if stage==0 and work==0 and at.distance_to(NETS[1-selected])+0.85<at.distance_to(objective):
			selected=1-selected
			objective=NETS[selected]
		var prev := work
		var done := progress(delta,using,2.65,0.17)
		_haul(selected,smoothstep(0.0,1.0,work))
		if prev<0.32 and work>=0.32:
			cue.call("ice",objective,-8,1.18)
			startled.emit(objective,3.8)
		if done:
			haul.take(_baskets[selected],Vector3.UP*.52,Vector3(-.358,-.064,-.665),Basis(Vector3.RIGHT,.29))
			_shelf = CELLAR+Vector3(0.37,1.15,0) if stage==0 else CELLAR+Vector3(0.34,0.91,-0.85)
			_rings[selected].hide()
			_poles[selected].hide()
			step(Vector3(CELLAR.x,CELLAR.y,_shelf.z),"Take the fish to the shed","pack the catch","grip")
	else:
		var landed := progress(delta,using,1.48,0.88)
		haul.lower(_shelf,work,.18)
		if not landed: return
		forage.store(selected)
		defend(CELLAR,"catch")
		if stage==1:
			selected=1-selected
			step(NETS[selected],"Bring in the other net","haul the net","pull")
		else:
			step(Vector3(Curing.VENT.x,0,Curing.VENT.z),"Open the stove vent","open the vent")

func _cure(delta: float,state,using: bool) -> void:
	if stage==4:
		var lit := progress(delta,using,2.1)
		smoker.vent(work)
		if lit:
			cue.call("gate",Curing.VENT,-6.,.81)
			step(Vector3(Curing.LOOP.x,0,Curing.LOOP.z),"Close the smokehouse","lower the shutter","pull")
		return
	var down := progress(delta,using and smoker.passage(),2.13,.77)
	smoker.lower(self,work)
	if down:
		smoker.seal(self)
		pulse(Curing.SLOT,5.82)
		cargo = CELLAR+Vector3.LEFT*.421
		cargo_name = "smokehouse"
		strength += 31
		capacity += 31
		earned(state,"Protect the smokehouse",10)

func steal(bear) -> bool:
	if complete or not forage.take(bear): return false
	cue.call("ice_step",bear.global_position,-3.,.84)
	alarm = 0.
	return true

func draw_status(hud,camera:Camera3D,feet:Vector3) -> void:
	if is_instance_valid(forage.thief) and (feet.distance_to(objective)>RANGE or verb.is_empty()):
		hud.context_action("")
		hud.guide(camera,forage.thief.global_position+Vector3.UP*2.,false)
		hud._condition.text = "Save the catch"
		return
	super.draw_status(hud,camera,feet)
	if stage==5 and smoker.blocked and feet.distance_to(objective)<RANGE: hud._condition.text="Clear the doorway"


func hand_position(_at:Vector3) -> Vector3:
	if stage>=4: return smoker.handle(stage==4)
	if stage%2==1: return _shelf+Vector3.UP*.52
	return _baskets[selected].to_global(Vector3.UP*0.524)

func stance(_at:Vector3) -> Vector3:
	if stage==4: return objective+Vector3.LEFT*.975
	if stage==5: return objective+Vector3(-.78,0,-.249)
	if stage%2==0: return NETS[selected]+Vector3.RIGHT*0.77
	return objective+Vector3.LEFT*0.44
