extends RefCounted
## The launch lifts the case clear of its gunwale, swings it outboard and
## pays out line until the handle settles within reach of the jetty.
const Batch := preload("res://world/scenery/batch.gd")
const ARM := Vector3(1.11,2.72,.60)
const HANDLE := Vector3(.02,.493,0) * Vector3(.82,.88,.73)
const STATION := Vector3(-22.27,-.427,30.834)
const POST := Vector3(-21.61,-.87,30.29)
const TRAVEL := 4.7
const OCHRE := Color("#af6323")
const IRON := Color("#403e38")
const STEEL := Color("#635c4f")
var case: Node3D
var _ship: Node3D
var _jib: Node3D
var _line: MeshInstance3D
var _block: Node3D
var _origin: Transform3D
var _clock := 0.0
var _loose := 0.0
var _released := false

func install(site, boat) -> void:
	var palette: Dictionary = site.world._materials
	_ship = boat._ship
	case = boat._cases[1]
	case.get_node("Mesh").scale = Vector3(.82,.88,.73)
	_origin = case.transform
	Batch.mount(_ship,palette,"Davit",_post)
	_jib = Batch.mount(_ship,palette,"DavitArm",_arm)
	_line = site.world._cylinder(site,Vector3.ZERO,.014,.014,1,"dark",6)
	_block = Batch.mount(site,palette,"DavitBlock",_tackle)
	pose(site,case.to_global(HANDLE))

func _swing() -> Transform3D:
	var swell := _ship.global_transform
	var transfer := smoothstep(1.04,3.88,_clock)
	var reach := smoothstep(2.07,4.35,_clock)
	var end := swell.affine_inverse() * STATION
	var point := Vector3(lerpf(_origin.origin.x,1.81,transfer),.75,lerpf(_origin.origin.z,end.z,reach))
	point.x = lerpf(point.x,end.x,smoothstep(3.35,4.68,_clock))
	point.y += 1.21*smoothstep(.04,1.68,_clock)
	point.y = lerpf(point.y,end.y,smoothstep(3.22,TRAVEL,_clock))
	# Pendulum lag fades as the deckhand steadies the hook.
	var lag := sin(transfer*PI)*sin(_clock*4.12)
	point.x += lag*.074
	var out := swell*Transform3D(Basis(Vector3.BACK,lag*.057),point)
	return out.interpolate_with(Transform3D(Basis.IDENTITY,STATION),smoothstep(3.43,TRAVEL,_clock))

func pose(site, end: Vector3) -> void:
	# The top sheave stays over the hook as both the ship and the arm move.
	var boom := _ship.to_local(end) - ARM
	boom.y = 0
	_jib.position = ARM
	_jib.rotation.y = atan2(-boom.x,-boom.z)
	_jib.scale.z = maxf(.10,boom.length())
	_block.global_position = end+Vector3.UP*.096
	site.cable(_line,_ship.to_global(ARM+boom),_block.global_position)

func advance(site,delta:float) -> bool:
	if not _released:
		_clock = minf(TRAVEL,_clock+delta)
		case.global_transform = _swing()
		pose(site,case.to_global(HANDLE))
	elif _loose<1:
		_loose = minf(1.0,_loose+delta*.84)
		var end := STATION+HANDLE+Vector3.UP*.32*smoothstep(0,.92,_loose)
		pose(site,end)
	return _clock>=TRAVEL

func release(site) -> void:
	_released = true
	case.reparent(site)
	site.haul.take(case,HANDLE,Vector3(-.413,-.144,-.726),Basis(Vector3.RIGHT,.15),.62)

static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"Davit",_post)
	Batch.mount(parent,palette,"DavitArm",_arm)
	Batch.mount(parent,palette,"DavitBlock",_tackle)

static func _post(g: Batch) -> void:
	g.pole(ARM-Vector3.UP*1.95,ARM,.095,.073,OCHRE,10)
	for h in [0.,.39,1.5]:
		g.pole(ARM-Vector3.UP*(h+.12),ARM-Vector3.UP*h,.113,.113,IRON,9)
	g.pole(ARM-Vector3.UP*1.65,Vector3(.68,.77,.41),.041,.039,STEEL)
	g.ring(ARM-Vector3.UP*.31,Vector3.UP,.086,.016,IRON)

static func _arm(g: Batch) -> void:
	g.pole(Vector3.ZERO,Vector3.FORWARD*.94,.072,.054,OCHRE,10)
	g.pole(Vector3.DOWN*.34,Vector3.FORWARD*.72,.034,.029,IRON,6)
	g.pole(Vector3.FORWARD*.88,Vector3.FORWARD*1.04,.062,.062,STEEL,9)
	g.ring(Vector3.FORWARD,Vector3.RIGHT,.071,.02,IRON)

static func _tackle(g: Batch) -> void:
	g.pole(Vector3.DOWN*.04,Vector3.UP*.075,.055,.048,OCHRE,8)
	g.ring(Vector3.DOWN*.082,Vector3.RIGHT,.045,.009,IRON,12)
