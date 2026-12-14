extends RefCounted
## The lookout brings a single case from the keeper back to the same sled
## that brought the broken beacon lens down to the shore.
const Villagers := preload("res://outpost/villagers.gd")
const Human := preload("res://characters/visuals/crew.gd")
const Prints := preload("res://outpost/bootprints.gd")
const STOP := Vector3(-21.52,.012,23.16)
const TRACK := [STOP,Vector3(-16.88,.012,21.98),Vector3(-15.27,.012,17.22),Vector3(-14.67,.012,15.10)]
const OFFSET := Vector3(0,-.093,-.080)
var person: Human
var _leg := 3
var _prints := Prints.new()
var _foot := 0
var _reached := false
var _load: Node3D
var _frame: Node3D
var _placing := 0.0
var _first: Transform3D

func start(site,roster: Dictionary) -> void:
	person = Human.new()
	person.identity = "Edda"
	if not roster.is_empty():
		for condition in [0,1]:
			for id in ["Edda"] + roster.keys():
				if roster.get(id,2)==condition:
					person.identity=id
					break
			if roster.get(person.identity,2)==condition: break
	person.role = "runner"
	site.add_child(person)
	site.add_child(_prints)
	person.global_position = TRACK.back()
	person.follow_ground(true)
	person.rotation.y = PI
	_frame = person.cargo_socket()
	person.visible = false

func _walk(at:Vector3,feet:Vector3,pace:float,dt:float) -> bool:
	var arrives := Villagers.walk(person,at,pace,dt,"carry" if _load else "walk",feet)
	var step := int(person._cycle > .5)
	if _foot!=step and person._speed>.06: _prints.plant(person,step)
	_foot = step
	return arrives

func approach(site,feet: Vector3,dt: float) -> void:
	if not person.visible: person.show()
	if not _reached:
		if _walk(TRACK[_leg-1],feet,2.4,dt):
			if _leg>1: _leg-=1
			elif person.position.distance_to(STOP)<1.12:
				_reached = true
				person.recovery = Human.Recovery.new(false)
				person.recovery.notice(person,feet)
	else:
		Villagers.face(person,feet,dt)
		if site.stage>=5:
			person.set_pose("carry" if feet.distance_to(person.position)<2.87 else "offer")

func receive(site, amount:float) -> void:
	var socket := _frame.global_transform
	var target := socket*OFFSET
	site.haul.lower(target,amount,.066,socket.basis.orthonormalized())
	if amount<1.: return
	_load = site.davit.case
	_load.reparent(_frame)
	person.set_pose("carry")

func deliver(site,feet: Vector3,dt:float) -> bool:
	var near := feet.distance_to(person.global_position)<5.4
	if _leg<TRACK.size():
		if _walk(TRACK[_leg],feet,1.88 if near and not site.endangered else 0.,dt):
			if person.position.distance_to(TRACK[_leg])<.94:
				_leg+=1
				if _leg==TRACK.size():
					_load.reparent(site)
					_first = _load.global_transform
		person.set_pose("carry")
		site.objective = person.global_position
		var verb := "Protect " if near else "Return to "
		site.instruction = verb+person.identity
		return false
	var sled: Node3D = site.port.get_node("FishersSledge")
	var base := sled.global_transform * Transform3D(Basis.IDENTITY, Vector3(.02,.84,.53))
	_placing = minf(1.,_placing+dt*.72)
	person.set_motion(0.0)
	Villagers.face(person,base.origin,dt)
	person.set_pose("interact",sin(_placing*PI))
	_load.global_transform = _first.interpolate_with(base,smoothstep(.04,.93,_placing))
	_load.global_position += Vector3.UP*sin(_placing*PI)*.21
	if _placing<1: return false
	person.set_pose("idle")
	person.recovery = Human.Recovery.new(false)
	person.recovery.notice(person,feet)
	person.recovery.shelter()
	return true

func hand_position() -> Vector3:
	return _frame.to_global(OFFSET+Vector3.UP*.437)
