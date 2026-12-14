extends "res://raids/sites/site.gd"
## Each winch has a ratchet. The load hangs from a moving trolley and
## swings under acceleration. The keeper can leave the controls at any time.
const START := Vector3(-23.92,0.14,11.85)
const OUTBOARD := Works.LOAD+Vector3(0.21,0,1.38)
const INBOARD := Works.DROP+Vector3(-0.20,0,1.38)
const Gang := preload("res://world/scenery/gangway.gd")
const LOADERS := [Vector3(-17.18,.06,2.4),Vector3(-22.8,.06,16.3),Vector3(-14.35,.04,13.3),Vector3(-20.2,.06,-1.03)]
const LANDING := [Vector3(-17.28,.05,12.72),Vector3(-25.73,.05,.38),Vector3(-25.32,.05,15.46),Vector3(-15.06,.05,5.06)]
var crossing := preload("res://raids/sites/boarding.gd").new()
var carriers := preload("res://raids/sites/porters.gd").new()
var _lift: Node3D
var _lower: Node3D
var _cart: Node3D
var _line: MeshInstance3D
var _freight: Node3D
var _slings: Node3D
var _landing := PhysicsShapeQueryParameters3D.new()
var _rise := 0.0
var _speed := 0.0
var _along := 0.0
var _omega := 0.0
var _angle := 0.0
var _ratchet := 0
var _haulage := 0.
var _hook: Node3D

func start(winter, sound: Callable, spec: Dictionary) -> void:
	super.start(winter,sound,spec)
	add_child(crossing)
	crossing.build(self,spec.get("conditions","offline"))
	add_child(carriers)
	carriers.build(self,spec.get("roster",{}))

func approaches(lanes: Array) -> Array:
	if stage==4: return LOADERS
	return LANDING if stage>=5 else lanes

func build() -> void:
	_lift=wheel(OUTBOARD)
	_lower=wheel(INBOARD)
	_cart=world._branch(self,"TravellingBlock")
	world._box(_cart,Vector3.ZERO,Vector3(0.52,0.35,0.51),"iron")
	for z in [-0.2,0.2]:
		world._cylinder(_cart,Vector3(0,0.18,z),0.132,0.132,0.09,"cut",13).rotation.x=PI*0.5
	_line = world._cylinder(self,Vector3.ZERO,0.026,0.026,1,"cut",8)
	_hook=world._branch(self,"Clevis")
	world._box(_hook,Vector3(0,.038,0),Vector3(.139,.21,.128),"iron")
	world._cylinder(_hook,Vector3(0,-.013,0),.062,.062,.157,"cut",10).rotation.x=PI*.5
	_freight=world._branch(self,"Freight")
	const SIZE := 1.07
	world._crate(_freight,Vector3.ZERO,SIZE)
	var bounds := BoxShape3D.new()
	bounds.size = Vector3.ONE*SIZE
	_landing.shape = bounds
	_landing.transform = Transform3D(Basis.IDENTITY,Works.DROP+Vector3.UP*0.62)
	_landing.collision_mask = 8
	_slings=world._branch(_freight,"Sling")
	for x in [-0.47,0.47]:
		for z in [-0.47,0.47]:
			world._beam(_slings,Vector3(x,1.02,z),Vector3.UP*1.52,0.029,"cut")
		world._box(_freight,Vector3(x,0.526,0),Vector3(0.075,1.09,1.095),"iron")
	for i in 3:
		world._box(_freight,Vector3(0,0.33+i*0.17,0.554),Vector3(0.41,0.096,0.036),"river_cloth")
	_pose()
	goal(OUTBOARD,"Raise the cargo","wind the hoist")

func _pose() -> void:
	_cart.position = Works.LOAD.lerp(Works.DROP,_along)+Vector3.UP*4.13
	var length := 4.13-1.52-_rise
	var hook := _cart.position+Vector3(sin(_angle),-cos(_angle),0)*length
	_hook.position=hook
	cable(_line,_cart.position,hook)
	_freight.rotation.z = _angle
	_freight.position = hook-_freight.basis.y*1.52
	if stage==0 or stage==2:
		var wheel_at := _lift if stage==0 else _lower
		wheel_at.rotation.z=work*TAU*(2.0 if stage==0 else -2.0)
		var count := floori(work*9)
		if count!=_ratchet:
			cue.call("gate",wheel_at.global_position,-19,1.13)
			_ratchet=count

func tick(delta:float,state,at:Vector3,using:bool) -> void:
	crossing.secure(self)
	if stage>=3:
		_depart(delta,state,at,using)
		return
	var old := _speed
	if stage==0:
		if progress(delta,using,3.68):
			step(INBOARD,"Follow the cargo")
		_rise = 2.12*smoothstep(0.0,1.0,work) if stage==0 else 2.12
	elif stage==1:
		var length := Works.DROP.x-Works.LOAD.x
		# Traverse only under escort. A keeper sprinting away or drawn
		# into an ambush leaves the crate hanging safely above the deck.
		var nearby := at.distance_to(_cart.position-Vector3.UP*4.13)<3.3
		var target_speed := minf(1.14,sqrt(maxf(0,2.0*(1.0-_along)*length))) if nearby else 0.0
		_speed=move_toward(_speed,target_speed,delta*1.28)
		_along=minf(1.0,_along+_speed*delta/length)
		if _along>=1: _speed=0.0
		goal(_cart.position+Vector3(0,-4.13,1.55),"Walk beside the cargo" if nearby else "Return to the cargo")
		if _along>=1 and absf(_angle)<0.055 and absf(_omega)<0.25:
			_ratchet=0
			step(INBOARD,"Lower the cargo","lower the cargo")
	elif stage==2:
		var clear := at.distance_to(Works.DROP)>1.13
		# Keep the load up if anyone moves into the landing square.
		if work>0.29:
			if not get_world_3d().direct_space_state.intersect_shape(_landing,1).is_empty():
				clear=false
		if not clear: instruction="Clear the landing"
		else: instruction="Lower the cargo"
		verb="lower the cargo" if clear else ""
		if progress(delta,using and clear,3.1):
			_rise=0
			_angle=0
			_omega=0
			pulse(Works.DROP,4.85)
			defend(Works.DROP,"cargo")
			step(Gang.CATCH,"Lower the gangway","release the gangway")
		else:
			_rise=2.12*(1.0-smoothstep(0.0,1.0,work))
	var pendulum := maxf(0.48,2.61-_rise)
	var accel := (_speed-old)/maxf(delta,0.0001)
	_omega -= delta*((9.81*sin(_angle)+accel*cos(_angle))/pendulum+1.63*_omega)
	_angle += _omega*delta
	_pose()

func _reel(delta: float) -> void:
	_haulage = minf(1.82,_haulage+delta)
	_slings.scale.y = lerpf(1.,.092,smoothstep(0.,.61,_haulage))
	_slings.position.y = 1.063*(1.-_slings.scale.y)
	var pivot := lerpf(1.52,1.12,smoothstep(0.,.61,_haulage))
	var lift := smoothstep(.61,1.82,_haulage)
	_hook.position = _freight.position+Vector3(.117*sin(lift*TAU),lerpf(pivot,3.69,lift),0.)
	cable(_line,_cart.position,_hook.position)

func _depart(delta: float,state,at: Vector3,using: bool) -> void:
	if _haulage<1.82: _reel(delta)
	match stage:
		3:
			crossing.open(work)
			if not progress(delta,using,2.03): return
			crossing.open(1.)
			cue.call("line_ashore",Gang.HINGE,-7.,.84)
			carriers.bring(crossing.boat)
			defend(carriers.position_on_pier(),"stretcher")
			step(cargo,"Cover the stretcher")
		4:
			crossing.open(1.)
			var safe := carriers.move(delta,at)
			cargo = carriers.position_on_pier()
			objective = cargo
			instruction = "Clear the gangway" if carriers.blocked else "Cover the stretcher"
			if safe and carriers.tending>.16:
				# Check the deck before inviting the keeper to untie the boat.
				var boarder := crossing.intruder()
				if boarder.is_finite():
					goal(boarder,"Clear the deck")
					return
				cue.call("bell",Gang.POST,-8.)
				cargo = Vector3.INF
				alarm = 0.
				step(Gang.POST,"Cast off","slip the mooring rope")
		5:
			carriers.move(delta,at)
			crossing.open(1.)
			var danger := crossing.intruder()
			if danger.is_finite():
				goal(danger,"Clear the deck")
				work = move_toward(work,0.,delta)
				crossing.unhook(work)
				return
			goal(Gang.POST,"Cast off","slip the mooring rope")
			crossing.unhook(work)
			if progress(delta,using,1.58):
				crossing.cast_off()
				cue.call("line_ashore",Gang.POST,-8.,1.1)
				defend(Works.DROP,"cargo")
				step(Works.DROP,"Guard the stores")
		_:
			carriers.move(delta,at)
			if crossing.sail(self,delta) and not complete: earned(state,"Protect the stores",12)

func _exit_tree() -> void:
	# The coaster belongs to the settlement and outlives this encounter.
	if is_instance_valid(carriers) and carriers.get_parent()!=self and carriers.is_inside_tree():
		carriers.queue_free()

func strike(damage: int) -> void:
	if stage!=4:
		super.strike(damage)
		return
	if not cargo.is_finite() or not _state or _state.phase=="complete": return
	carriers.recoil()
	cue.call("thud",cargo,-4.,.91)
	alarm = 1.71
	strength = maxi(0,strength-damage)
	if strength==0: _state._end(false,"cargo")

func focus() -> Vector3:
	if stage==3: return Gang.CATCH+Gang.WHEEL
	if stage>=5: return Gang.POST+Vector3.UP*.94
	return wheel_center(_lift if stage==0 else _lower)

func hand_position(_at:Vector3) -> Vector3:
	if stage>=3: return crossing.hold(stage==3)
	return wheel_grip(_lift if stage==0 else _lower)

func stance(at: Vector3) -> Vector3:
	if stage==3: return Gang.CATCH+Vector3(.961,0,.03)
	if stage==5: return Gang.POST+Vector3(.891,0,.038)
	return wheel_stance(_lift if stage==0 else _lower, at)
