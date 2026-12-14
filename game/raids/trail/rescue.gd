extends Node3D
## The winch pays in one length of line per turn. Letting go sets a mechanical ratchet.
const Human := preload("res://characters/visuals/crew.gd")
const Villagers := preload("res://outpost/villagers.gd")
const WINCH := Vector3(13.24, 0.04, -7.9)
const RAFT := Vector3(22.2, 0.08, -7.9)
const END := Vector3(15.04, 0.08, -7.9)
const RAIL := Vector3(-0.436,0.795,0)
const RELAY := Vector3(19.4, 0.04, -13.7)
const LANDING := Vector3(15.12,0.2,-9.08)
const SHORE := Vector3(13.34,0.012,-9.08)
const SHELTER := Vector3(-2.24,0.012,-9.25)
const RETREAT := [Vector3(12.41,0.012,-11.24), Vector3(11.48,0.012,-11.36),
	Vector3(-3.92,0.012,-11.36), Vector3(-4.3,0.012,-10.9), Vector3(-4.3,0.012,-9.24), SHELTER]
var threat := Vector3.INF
var _escape := 0
var raft := Node3D.new()
var crank := Node3D.new()
var cable: MeshInstance3D
var tether: MeshInstance3D
var iven := Human.new()
var _pivot := Node3D.new()
var _speed := 0.0
var _age := 0.0
var ratio := 0.0
var ashore := false
var guided := false
var _standing := 0.0
var _on_planks := false

func build(winter) -> void:
	add_child(_pivot)
	_pivot.position = WINCH
	winter._box(_pivot, Vector3.UP*0.1, Vector3(0.87,0.20,1.48), "stone")
	for side: float in [-1,1]:
		winter._box(_pivot, Vector3(0,0.6,side*0.55),Vector3(0.21,1.13,0.15),"log")
		winter._box(_pivot, Vector3(0,1.18,side*0.55),Vector3(0.24,0.08,0.19),"snow")
	_pivot.add_child(crank)
	crank.position.y = 0.92
	for i in 16:
		var z := -0.40 + i * 0.05
		winter._beam(crank,Vector3(0,0,z),Vector3(0,0,z+0.048),0.19+0.009*sin(i),"cut")
	for z: float in [-0.47, 0.47]:
		winter._beam(crank, Vector3(0,0,z-0.03),Vector3(0,0,z+0.03),0.32,"iron")
	winter._beam(crank, Vector3(0,0,-0.76),Vector3(0,0,0.79),0.058,"iron")
	winter._beam(crank, Vector3(0,0,0.76),Vector3(0,0.32,0.76),0.054,"iron")
	winter._beam(crank, Vector3(0,0.32,0.76),Vector3(0,0.32,1.03),0.055,"wood")
	winter._solid(_pivot,Vector3.UP*0.57,Vector3(0.65,1.2,1.43))
	# The gangway meets the open side of the raft, clear of the rail and cable.
	var walkway := (LANDING + SHORE)*0.5 - Vector3.UP*0.054
	var angle := atan2(LANDING.y - SHORE.y, LANDING.x - SHORE.x)
	var size := Vector3(SHORE.distance_to(LANDING)+0.58,0.1,0.86)
	for z: float in [-0.29,0,0.29]:
		var plank: Node3D = winter._box(self,walkway + Vector3.BACK*z,Vector3(size.x,size.y,0.28),"wood")
		plank.rotation.z = angle
	var boards: StaticBody3D = winter._solid(self,walkway,size)
	boards.rotation.z = angle
	boards.set_meta("footing","boards")
	add_child(raft)
	raft.position = RAFT
	for i in 7:
		var z := 0.21 * (i-3)
		winter._beam(raft,Vector3(-0.89,0,z),Vector3(0.88+0.07*sin(i),0,z),0.107,"log")
	for x: float in [-0.61,0.61]:
		winter._box(raft, Vector3(x,0.13,0),Vector3(0.12,0.075,1.44),"wood")
	winter._beam(raft,Vector3(-0.73,0,0),Vector3(-0.73,0.45,0),0.07,"cut")
	var base := Vector3(0.62,0.165,-0.48)
	winter._cylinder(raft,base+Vector3.UP*0.075,0.064,0.106,0.15,"iron")
	winter._cylinder(raft,base+Vector3.UP*0.231,0.079,0.072,0.19,"core",12)
	winter._cylinder(raft,base+Vector3.UP*0.349,0.044,0.113,0.069,"iron",12)
	winter._cylinder(raft,base+Vector3.UP*0.399,0.05,0.05,0.051,"iron")
	for edge: float in [-1.0,1.0]:
		var at := base + Vector3(edge*0.064,0,0.062)
		winter._beam(raft,at+Vector3.UP*0.127,at+Vector3.UP*0.342,0.009,"iron")
		at.z -= 0.124
		winter._beam(raft,at+Vector3.UP*0.127,at+Vector3.UP*0.342,0.009,"iron")
	var lamp := OmniLight3D.new()
	raft.add_child(lamp)
	lamp.position = Vector3(0.62,0.43,-0.48)
	lamp.light_color = Color("#ff9b4c")
	lamp.light_energy = 2.7
	lamp.omni_range = 4.2
	# The lookout stays anchored to the raft with his right hand as it rolls.
	for sign_z: float in [-1,1]:
		var top := RAIL + Vector3(0,0,sign_z*0.32)
		winter._beam(raft,Vector3(-0.55,0.1,top.z),top,0.035,"log")
		winter._beam(raft,top-Vector3.UP*0.046,top+Vector3.UP*0.035,0.044,"iron")
	winter._beam(raft,RAIL-Vector3.BACK*0.35,RAIL+Vector3.BACK*0.35,0.025,"pale")
	iven.role = "wall"
	iven.identity = "Iven"
	raft.add_child(iven)
	iven.position = Vector3(0.08,0.12,0)
	iven.rotation.y = PI/2
	iven.set_pose("stranded")
	cable = winter._cylinder(self, WINCH, 0.025, 0.025, 1.0,"cut",10)
	var cleat: Node3D = winter._branch(self, "Cleat", RELAY)
	winter._cylinder(cleat,Vector3.UP*0.47,0.12,0.15,0.95,"log",14)
	winter._beam(cleat,Vector3(-0.38,0.79,0),Vector3(0.38,0.79,0),0.085,"iron")
	for i in 4:
		winter._cylinder(cleat,Vector3.UP*(0.52+i*0.057),0.18,0.18,0.049,"pale",16)
	winter._pennant(cleat,Vector3(0,1,0),0.58)
	winter._solid(cleat,Vector3.UP*0.52, Vector3(0.34,1.04,0.34))
	tether = winter._beam(self, RELAY + Vector3.UP*0.61, RAFT+Vector3(0.57,0.15,-0.53),0.027,"cut")
	advance(0, false)

func advance(delta: float, operating: bool, player := Vector3.INF) -> void:
	if ratio == 1.0 and iven.get_parent() == self:
		_disembark(delta,player)
		return
	_age += delta
	_speed = move_toward(_speed, 1.0 if operating and ratio < 1 else 0.0, delta * (2.5 if operating else 8.0))
	ratio = minf(1, ratio + delta*_speed/26.0)
	raft.position = RAFT.lerp(END, ratio)
	var swell := 1.0 - smoothstep(0.96,1.0,ratio)
	raft.position.y += 0.034*sin(_age*2.13)*swell
	raft.rotation.z = 0.045*sin(_age*1.83)*swell
	raft.rotation.x = 0.056*sin(_age*1.3)*swell
	crank.rotation.z = -ratio*TAU*7
	iven.balance_on_raft(raft.rotation.z, _speed, iven.transform.affine_inverse() * (RAIL+Vector3.FORWARD*0.144))
	if tether.visible:
		var knot := RELAY + Vector3.UP*0.61
		var tie := raft.to_global(Vector3(0.57,0.15,-0.53))
		tether.position = (knot + tie)*0.5
		tether.scale.y = tie.distance_to(knot)/tether.mesh.height
		tether.quaternion = Quaternion(Vector3.UP,knot.direction_to(tie))
	var start := WINCH + Vector3.UP*0.91
	var end := raft.to_global(Vector3(-0.73,0.41,0))
	cable.position = (start + end)*0.5
	cable.scale.y = start.distance_to(end)
	cable.quaternion = Quaternion(Vector3.UP,start.direction_to(end))
	if ratio == 1.0:
		_speed = 0.0
		iven.reparent(self)
		iven.recovery = Human.Recovery.new(true)
		iven.set_pose("idle")

func _disembark(delta: float, player: Vector3) -> void:
	iven.recovery.notice(iven,player)
	_standing += delta
	if _standing < 0.48:
		Villagers.face(iven, LANDING, delta)
	elif not _on_planks:
		_on_planks = Villagers.walk(iven, LANDING, 1.26, delta)
	elif not ashore:
		ashore = Villagers.walk(iven, SHORE, 1.68, delta)
	elif not guided:
		_escape = retreat(iven, threat, _escape, delta, player)


# The bridge is barred. Round the north end of the palisade behind the lodge.
static func retreat(person: Human, bear: Vector3, leg: int, delta: float, player := Vector3.INF, shelter := SHELTER) -> int:
	if leg >= RETREAT.size():
		if person.recovery: person.recovery.shelter()
		person.watch_pack(bear,bear.distance_squared_to(person.global_position)<18.)
		Villagers.face(person, RETREAT[-2], delta)
		return leg
	var gap := person.global_position.distance_squared_to(bear)
	person.watch_pack(bear, gap < 18.0)
	var target: Vector3 = shelter if leg==RETREAT.size()-1 else RETREAT[leg]
	var speed := 4.65 if gap < 49.0 else 3.64
	if Villagers.walk(person, target, speed, delta, "flee",player):
		return leg+1
	if leg < RETREAT.size()-1 and person.position.distance_squared_to(target) < 0.12:
		return leg+1
	return leg
