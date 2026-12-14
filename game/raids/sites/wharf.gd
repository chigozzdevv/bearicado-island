extends "res://raids/sites/site.gd"
## Each winch has a ratchet. The load hangs from a moving trolley and
## swings under acceleration. The keeper can leave the controls at any time.
const START := Vector3(-23.92,0.14,11.85)
const OUTBOARD := Works.LOAD+Vector3(0.21,0,1.38)
const INBOARD := Works.DROP+Vector3(-0.20,0,1.38)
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

func build() -> void:
	_lift=wheel(OUTBOARD)
	_lower=wheel(INBOARD)
	_cart=world._branch(self,"TravellingBlock")
	world._box(_cart,Vector3.ZERO,Vector3(0.52,0.35,0.51),"iron")
	for z in [-0.2,0.2]:
		world._cylinder(_cart,Vector3(0,0.18,z),0.132,0.132,0.09,"cut",13).rotation.x=PI*0.5
	_line = world._cylinder(self,Vector3.ZERO,0.026,0.026,1,"cut",8)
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
	if complete: return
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
			earned(state,"Protect the cargo",12)
		else:
			_rise=2.12*(1.0-smoothstep(0.0,1.0,work))
	var pendulum := maxf(0.48,2.61-_rise)
	var accel := (_speed-old)/maxf(delta,0.0001)
	_omega -= delta*((9.81*sin(_angle)+accel*cos(_angle))/pendulum+1.63*_omega)
	_angle += _omega*delta
	_pose()

func focus() -> Vector3:
	return wheel_center(_lift if stage==0 else _lower)

func hand_position(_at:Vector3) -> Vector3:
	return wheel_grip(_lift if stage==0 else _lower)

func stance(at: Vector3) -> Vector3:
	return wheel_stance(_lift if stage==0 else _lower, at)
