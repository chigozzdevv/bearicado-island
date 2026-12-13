extends "res://raids/sites/site.gd"
## Walk behind a log trolley. Stay at the crossbar to push, break off to
## intercept a raider, then catch the bar wherever the cart rolled to rest.
const START := Vector3(-19.13,0.11,-2.01)
const LOCK := Works.RAIL + Vector3(-1.34,0,0.24)
const BRAKE := Works.MILL + Vector3(1.28,0,1.56)
var cart: Node3D
var _catch: Node3D
var _hook: Node3D
var _wheels: Array[MeshInstance3D] = []
var speed := 0.0
var distance := 0.0
var _load: StaticBody3D
var _track := PhysicsShapeQueryParameters3D.new()
var blocked := false
var _rattle := 0.0

func build() -> void:
	cart = world._branch(self,"LogTrolley",Works.RAIL)
	world._box(cart,Vector3.UP*0.374,Vector3(1.5,0.15,1.49),"dark")
	_load = world._solid(cart,Vector3.UP*0.69,Vector3(1.56,1.11,1.48))
	_track.shape = _load.get_child(0).shape
	_track.collision_mask = 8
	for s in [-1.0,1.0]:
		for z in [-0.56,0.56]:
			var tire: MeshInstance3D = world._cylinder(cart,Vector3(0.54*s,0.227,z),0.175,0.175,0.137,"iron",16)
			tire.rotation.z=PI*0.5
			world._box(tire,Vector3(0,-0.075*s,0),Vector3(0.21,0.019,0.032),"cut")
			_wheels.append(tire)
		for x in [-0.57,0.57]:
			world._box(cart,Vector3(x,0.89,0.74*s),Vector3(0.095,1.01,0.075),"iron")
		world._beam(cart,Vector3(0.53*s,0.4,0.64),Vector3(0.53*s,1.15,0.99),0.044,"iron")
	world._beam(cart,Vector3(-0.58,1.15,0.99),Vector3(0.58,1.15,0.99),0.064,"pale")
	for i in 5:
		var row := 0 if i < 3 else 1
		var center := Vector3(0.06*sin(i*5.4),0.669+0.365*row,[0.43,0.0,-0.43,0.215,-0.215][i])
		world._beam(cart,center-Vector3.RIGHT*0.86,center+Vector3.RIGHT*0.86,0.217,"log")
		for x in [-0.871,0.871]:
			world._cylinder(cart,center+Vector3.RIGHT*x,0.181,0.184,0.022,"cut",14).rotation.z=PI*0.5
		if row==1: world._sphere(cart,center+Vector3.UP*0.193,Vector3(1.67,0.08,0.23),"snow")
	_catch = _lever(LOCK)
	_hook = _lever(BRAKE)
	defend(Works.RAIL,"logs")
	goal(LOCK,"Release the trolley","release the brake")

func _lever(spot: Vector3) -> Node3D:
	world._box(self,spot+Vector3.UP*0.33,Vector3(0.25,0.66,0.24),"dark")
	world._solid(self,spot+Vector3.UP*0.35,Vector3(0.26,0.70,0.25))
	var lever: Node3D = world._branch(self,"Brake",spot+Vector3.UP*0.62)
	world._beam(lever,Vector3.ZERO,Vector3.UP*0.52,0.037,"iron")
	world._sphere(lever,Vector3.UP*0.53,Vector3(0.126,0.16,0.126),"cloth")
	return lever

func tick(delta:float,state,at:Vector3,using:bool) -> void:
	if complete: return
	if stage == 0 or stage == 2:
		var arm := _catch if stage==0 else _hook
		var latched := progress(delta,using,1.5)
		arm.rotation.x = work*1.02
		if latched:
			if stage==0: step(cart.position+Vector3.BACK*1.55,"Push from behind","push the logs","push")
			else:
				pulse(cart.position,4.0)
				earned(state,"Guard the mill",8)
		return
	var pushing := using and at.z > cart.position.z+0.92 and absf(at.x-cart.position.x)<0.68
	speed = move_toward(speed,1.08 if pushing else 0.0,delta*(0.86 if pushing else 2.6))
	var length := Works.MILL.distance_to(Works.RAIL)
	# A stopped bear ahead of the load takes the weight. Never slide through it.
	var travel := minf(length-distance,speed*delta)
	blocked = false
	_rattle = maxf(0.0,_rattle-delta)
	if travel > 0.0:
		_track.transform = _load.global_transform.translated(Vector3.FORWARD*(travel+0.12))
		if not get_world_3d().direct_space_state.intersect_shape(_track,1).is_empty():
			speed=0
			travel=0
			blocked=true
			if _rattle <= 0.0:
				# The axle jars to a halt. A nearby raider can recoil, but
				# the load still waits for the track itself to clear.
				pulse(cart.position+Vector3.FORWARD*0.79,1.65)
				_rattle = 3.2
	var last := floori(distance*1.8)
	distance += travel
	if floori(distance*1.8)>last: cue.call("board_step",cart.position,-10,0.79)
	work = distance/length
	cart.position = Works.RAIL.lerp(Works.MILL,work)
	for tire in _wheels: tire.rotation.x = -distance/0.175
	cargo = cart.position
	objective = cart.position+Vector3.BACK*1.55
	if distance >= length-0.001:
		speed = 0.0
		step(BRAKE,"Lock the trolley","lock the brake")

func draw_status(hud,camera:Camera3D,feet:Vector3) -> void:
	super.draw_status(hud,camera,feet)
	if blocked: hud._condition.text="Clear the rails"

func stance(_at: Vector3) -> Vector3:
	return cart.position+Vector3.BACK*1.63 if stage==1 else Vector3.INF

func hand_position(_at: Vector3) -> Vector3:
	if stage==1: return cart.to_global(Vector3(-0.14,1.15,0.99))
	return (_catch if stage==0 else _hook).to_global(Vector3.UP*0.53)
