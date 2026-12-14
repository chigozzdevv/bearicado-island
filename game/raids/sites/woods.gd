extends "res://raids/sites/site.gd"
## Walk behind a log trolley. Stay at the crossbar to push, break off to
## intercept a raider, then catch the bar wherever the cart rolled to rest.
const Batch := preload("res://world/scenery/batch.gd")
const Mill := preload("res://world/scenery/mill.gd")
const Saw := preload("res://world/scenery/sawmill.gd")
const Lumber := preload("res://raids/sites/lumber.gd")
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
var _deck: MeshInstance3D
var _chock: MeshInstance3D
var _fly: MeshInstance3D
var _logs: Array[MeshInstance3D] = []
var _transfer := 0.0
var saw := Lumber.new()

func build() -> void:
	cart = world._branch(self,"LogTrolley",Works.RAIL)
	var mat: Dictionary = world._materials
	Batch.mount(cart,mat,"RailBed",Mill.rail_bed)
	_deck = Batch.mount(cart,mat,"TimberDeck",Mill.deck)
	_deck.position = Mill.HINGE
	_chock = Batch.mount(cart,mat,"LogChock",Mill.chock)
	_chock.position = Mill.HINGE
	_fly = Batch.mount(self,mat,"MillWheel",Mill.wheel)
	_fly.position = Works.MILL + Mill.FLY
	_load = world._solid(cart,Vector3.UP*0.69,Vector3(1.56,1.11,1.48))
	_track.shape = _load.get_child(0).shape
	_track.collision_mask = 8
	for s in [-1.0,1.0]:
		for z in [-0.56,0.56]:
			var tire := Batch.mount(cart,mat,"RailWheel",Mill.rail_wheel)
			tire.position = Vector3(.54*s,.227,z)
			_wheels.append(tire)
	for i in 5:
		var timber := Batch.mount(cart,mat,"PineLog",Mill.log_roll)
		timber.position = _rest(i)
		timber.rotation.x = i*1.35
		_logs.append(timber)
	saw.fit(self,_logs[3])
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
	if stage>=3:
		_stack(delta)
		_produce(delta,state,at,using)
		return
	if stage == 0 or stage == 2:
		var arm := _catch if stage==0 else _hook
		var latched := progress(delta,using,1.5)
		arm.rotation.x = work*1.02
		if latched:
			if stage==0: step(cart.position+Vector3.BACK*1.55,"Push from behind","push the logs","push")
			else:
				pulse(cart.position,4.0)
				step(Vector3(Saw.PIVOT.x,0,Saw.PIVOT.z),"Start the sawmill","engage the mill")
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

func _produce(delta: float,state,at: Vector3,using: bool) -> void:
	match stage:
		3:
			var engaged := progress(delta,using,1.67)
			saw.clutch.rotation.x = lerpf(-.34,.953,smoothstep(0,1,work))
			if engaged:
				step(Saw.RACK,"Guard the sawmill")
		4:
			if _transfer<4.76 or not saw.run(delta,cue): return
			if verb.is_empty():
				cargo = Saw.RACK
				cargo_name = "boards"
				goal(Saw.RACK,"Take the boards","lift the boards")
			if progress(delta,using,.69):
				haul.take(saw.holder,Lumber.HANDLE,Vector3(-.319,-.098,-.71),Basis(Vector3.UP,1.382)*Basis(Vector3.BACK,.056),.61)
				cargo = Works.MILL+Vector3.FORWARD*1.87
				cargo_name = "mill"
				step(Saw.POST,"Close the gap in the fence","fit the boards")
		5:
			var gap := (at-Saw.POST)*Vector3(1,0,1)
			blocked = using and absf(gap.z)>.574 and saw.obstructed()
			var locked := progress(delta,using and absf(gap.z)>.574 and not blocked,1.87,1.7)
			saw.position_boards(haul,work)
			if locked:
				saw.fasten(self)
				rebuilt.emit(Saw.POST)
				cargo = Saw.POST
				cargo_name = "fence"
				capacity += 40
				strength += 40
				pulse(Saw.POST,4.78)
				earned(state,"Hold the fence",8)


func approaches(lanes: Array) -> Array:
	if not complete: return lanes
	return [Vector3(-19.1,.07,-4.24),Vector3(-12.93,.07,-2.36),
		Vector3(-6.64,.07,-12.67),Vector3(-13.57,.07,-14.13)]


func _rest(i: int) -> Vector3:
	# The logs leave in the order they roll off the front of the tipped load.
	return Vector3(.048*sin(i*5.4),.656+.363*(i%2),-.427+.214*i)


func _stack(delta: float) -> void:
	if _transfer>=4.76: return
	var old := _transfer
	_transfer += delta
	var opening := smoothstep(0.,.44,_transfer)
	_chock.rotation.x = -1.64*opening
	_deck.rotation.x = -.27*(smoothstep(.37,1.81,_transfer)-smoothstep(3.21,4.59,_transfer))
	_fly.rotation.x -= delta*4.85*(opening-smoothstep(3.,4.76,_transfer))
	for i in _logs.size():
		var roll := .43+.39*i
		var t := clampf((_transfer-roll)/1.44,0.,1.)
		var p := _rest(i)
		var start := Mill.HINGE + _deck.basis*(p-Mill.HINGE)
		var dest := Vector3(p.x,.498+.03*i,-3.058+.445*i)
		var log_pose := start.lerp(dest,t*t*(1.72-.72*t))
		# The upper row settles onto the metal rollers as it leaves the bed.
		var settle := smoothstep(.16,.71,t)
		var rail := .705+.068*log_pose.z
		log_pose.y = lerpf(log_pose.y,maxf(dest.y,rail),settle)
		_logs[i].position = log_pose
		_logs[i].rotation.x = i*1.35+(log_pose.z-p.z)/.206
		if old<roll+1.44 and _transfer>=roll+1.44:
			cue.call("board_step",_logs[i].global_position,-6.,.71+i*.047)
	if old<3.48 and _transfer>=3.48:
		cargo = Works.MILL + Vector3.FORWARD*1.87
		_load.position.y = .307
		_track.shape.size.y = .49


func draw_status(hud,camera:Camera3D,feet:Vector3) -> void:
	super.draw_status(hud,camera,feet)
	if blocked: hud._condition.text = "Clear the rails" if stage==1 else "Clear the gap"

func stance(at: Vector3) -> Vector3:
	if stage==1: return cart.position+Vector3.BACK*1.63
	if stage==5:
		var offset := at-Saw.POST
		var side := 1. if offset.z>=0. else -1.
		if absf(offset.x)>.62 and absf(offset.z)<.725:
			return Vector3(at.x,0,Saw.POST.z+side*.863)
		return Saw.POST+Vector3(0,0,.853*side)
	return Vector3.INF

func hand_position(_at: Vector3) -> Vector3:
	if stage==3: return saw.clutch.to_global(Vector3.UP*.382)
	if stage==4: return Lumber.LIFT+Lumber.HANDLE
	if stage==5: return Saw.POST+Saw.CENTER+Lumber.HANDLE
	if stage==1: return cart.to_global(Vector3(-0.14,1.15,0.99))
	return (_catch if stage==0 else _hook).to_global(Vector3.UP*0.53)
