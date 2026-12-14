extends Node3D
## A stretcher has one rigid frame. Two sets of feet follow the sloping
## gangway independently, then the whole party rides the vessel's roll.
const Human := preload("res://characters/visuals/human.gd")
const Porter := preload("res://characters/visuals/crew.gd")
const Batch := preload("res://world/scenery/batch.gd")
const Litter := preload("res://world/scenery/litter.gd")
const Gang := preload("res://world/scenery/gangway.gd")
const START := -14.27
const END := -34.34
const TRACK := Gang.HINGE.z
var pair: Array[Node3D] = []
var cot: MeshInstance3D
var head: Node3D
var rider: String
var _face: MeshInstance3D
var _lid := -1
var _elapsed := 0.
var _x := START
var _speed := 0.
var _jolt := 0.
var _aboard := false
var _contact: AnimatableBody3D
var blocked := false
var lowering := 0.
var tending := 0.
var _offset := .0
var _carrying_y := 0.
var _boat: Node3D


func build(site, roster: Dictionary) -> void:
	cot = Batch.mount(self,site.world._materials,"Stretcher",Litter.frame)
	var cast: Array[String] = []
	for status in [1,0]:
		for id in ["Soren","Nils","Liv"]+roster.keys():
			if id not in cast and roster.get(id,0 if roster.is_empty() else 2)==status: cast.append(id)
	rider = cast.pop_front() if cast.size()>0 else "Soren"
	for i in 2:
		var member := Porter.new()
		member.role = "runner"
		member.identity = cast.pop_front() if not cast.is_empty() else ""
		member.rail_load = cot
		for side in 2: member.rail_grips.append(Litter.handle(-1. if i==0 else 1.,side))
		member.rotation.y = PI*.5
		member._cycle = .09+.385*i
		add_child(member)
		if member._backpack: member._backpack.hide()
		pair.append(member)
	# Keep the roster's actual face and cap. The rest of the patient
	# is inside the quilt and takes no animation or drawing time.
	var patient := Human.new()
	patient.role = "runner"
	patient.identity = rider
	add_child(patient)
	head = patient._head
	_face = patient._face
	_lid = patient._blink_index
	head.reparent(cot,false)
	patient.free()
	head.position = Litter.PILLOW
	_contact = AnimatableBody3D.new()
	_contact.name = "VillagerBody"
	_contact.collision_layer = 0
	_contact.collision_mask = 0
	_contact.sync_to_physics = false
	var body := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.955,.32,.676)
	body.position.y = .094
	body.shape = shape
	_contact.add_child(body)
	cot.add_child(_contact)
	_pose(.0,0.)
	_solid(false)
	hide()


func _solid(on: bool) -> void:
	var mask := 4 if on else 0
	_contact.collision_layer = mask
	for person in pair: person.get_node("VillagerBody").collision_layer = mask


func bring(boat: Node3D) -> void:
	_boat = boat
	_solid(true)
	show()


func recoil() -> void:
	_jolt = .725
	for actor in pair: actor.alarm.recoil()


func _height(x: float, deck: float) -> float:
	var step := .093*smoothstep(-21.26,-20.71,x)
	var y := .093-step
	if x<Gang.HINGE.x:
		var end := Gang.HINGE.x-Gang.SPAN
		if x>end:
			y = lerpf(.118,deck,(Gang.HINGE.x-x)/Gang.SPAN)
		else:
			var normal := _boat.global_basis.y
			var edge := _boat.to_global(Vector3(0,1.868,0))
			y = edge.y-(normal.x*(x-edge.x)+normal.z*(TRACK+_offset-edge.z))/normal.y
	return y


func _pose(deck: float, amount: float) -> void:
	var a := _height(_x-Litter.GRIP,deck)
	var b := _height(_x+Litter.GRIP,deck)
	var shock := sin((_jolt/.725)*PI)
	var phase := (START-_x)*TAU/1.14
	var cant := sin(phase+.3)*.016*amount+shock*.104
	var rise := sin(phase*2.)*.019*amount+sin(_elapsed*2.52)*.006
	var floor_y := (a+b)*.5
	cot.position = Vector3(_x,floor_y+Litter.TOP+rise-.039*shock,TRACK+_offset)
	cot.rotation = Vector3(cant,0,atan2(b-a,Litter.GRIP*2.)+rise*.33)
	for i in 2:
		var who = pair[i]
		var grip: Vector3 = cot.transform*Vector3((-1. if i==0 else 1.)*Litter.GRIP,0,0)
		who.position = Vector3(grip.x,a if i==0 else b,grip.z)
		who.follow_ground(grip.x> -22.1 and grip.x< -19.98)
		who.set_motion(_speed)
		who.set_pose("walk" if _speed>.06 else "idle")
	_breathe()


func _breathe() -> void:
	var facing := Basis(Vector3.UP,PI*.5)*Basis(Vector3.RIGHT,1.08+sin(_elapsed*2.51)*.016)
	head.rotation = (facing*Basis(Vector3.UP,.099+sin(_elapsed*.915)*.108)).get_euler()
	head.position.y = Litter.PILLOW.y+.007*sin(_elapsed*2.51)
	if _face and _lid>=0: _face.set_blend_shape_value(_lid,.812+.18*sin(_elapsed*.91))


func position_on_pier() -> Vector3:
	var at := cot.global_position
	return Vector3(at.x,at.y-Litter.TOP,at.z)

func move(delta: float, feet: Vector3) -> bool:
	_elapsed += delta
	if _aboard:
		_set_down(delta,feet)
		_breathe()
		return true
	_jolt = maxf(.0,_jolt-delta)
	var before := _x
	var ahead := _x-feet.x
	# Keep the heavy load out of the keeper's capsule. Only the wide part
	# of the pier can accommodate a sidestep; the ramp is single-file.
	var near := ahead>-.9 and ahead<4.2
	var by := feet.z-TRACK
	var shift := 0.
	if near and absf(by)<1.07 and _x>-27.25 and _x<-18.:
		shift = clampf((.79-absf(by)),0.,.39)*(-1. if by>0 else 1.)
	_offset = move_toward(_offset,shift,delta*.698)
	blocked = ahead>.31 and ahead<2.1 and absf(by-_offset)<.681
	var remain := maxf(.0,_x-END)
	var limit := minf(1.89,sqrt(3.35*remain))
	if _x<-27.7: limit = minf(limit,1.45)
	if blocked or _jolt>.39: limit = 0.
	_speed = move_toward(_speed,limit,delta*(7.4 if blocked else 3.36))
	_x -= minf(remain,_speed*delta)
	if before==_x: _speed = 0.
	var edge := _boat.to_global(Vector3(2.07,1.888,2.95))
	_pose(edge.y,minf(_speed*.68,1.))
	if _x>END: return false
	_solid(false)
	for actor in pair:
		actor.set_motion(0.)
		actor.set_pose("idle")
	reparent(_boat,true)
	_carrying_y = cot.position.y
	_aboard = true
	return true

func _set_down(delta: float, feet: Vector3) -> void:
	lowering+=delta
	if lowering<.29: return
	var first = pair[0]
	var medic = pair[1]
	if tending<=.535: first.set_pose("tend")
	medic.set_pose("tend")
	var amount := maxf(minf(first._kneel,medic._kneel),float(tending>.0))
	cot.position.y = _carrying_y-(Litter.TOP-.604)*amount
	if amount<.998: return
	tending+=delta
	first.rail_weight = 1.-smoothstep(.085,.463,tending)
	if tending>.535:
		if first.rail_load:
			first.rail_load = null
			first.set_pose("idle")
		first.rotation.y = PI*.5 - PI*smoothstep(1.05,2.1,tending)
		if tending>1.99 and not first.recovery:
			first.recovery = Human.Recovery.new(false)
			first.recovery.notice(first,feet)
	var hand := smoothstep(.12,1.05,tending)
	var lift := .115*sin(hand*PI)
	medic.rail_grips[0] = Litter.handle(1.,0).lerp(Vector3(.756,.289,.118),hand)+Vector3.UP*lift
	medic.rail_grips[1] = Litter.handle(1.,1).lerp(Vector3(.745,.15,-.196),hand)+Vector3.UP*(lift+hand*.021*cos(tending*4.))
