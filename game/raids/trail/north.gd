extends Node3D
## Iven comes home along the back of the lodge. The open stretch of snow
## gives the keeper a lead on him, enough to turn the wheel under cover.
const Gate := preload("res://world/scenery/postern.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Villagers := preload("res://outpost/villagers.gd")
const CORNER := Vector3(12.99,.04,-11.71)
const WHEEL := Gate.SILL+Vector3(1.41,.03,-.68)
const TRAIL := [Vector3(12.72,.012,-11.39),Vector3(11.45,.012,-11.36),
	Vector3(3.43,.012,-11.36), Vector3(-2.12,.012,-11.60),
	Gate.OPEN,Gate.DOOR,Rescue.SHELTER]
var gate := Gate.new()
var leg := 0
var sheltered := false
var through := false
var _returning := false
var _stroke := 0.
var _primed := false


func build(winter, crossing: bool) -> void:
	add_child(gate)
	gate.build(winter,crossing)
	_stroke = 1. if crossing else 0.


func approach(at: Vector3) -> Vector3:
	if at.z > -10.94 and at.x > 11.6: return CORNER
	if at.z < -10.30 or at.x > 11.6: return WHEEL
	return Gate.DOOR


func passage(at: Vector3) -> Vector3:
	if at.z > -10.94 and at.x > 11.6: return CORNER
	if at.z < -10.36 and absf(at.x-Gate.SILL.x)>.71: return Gate.OPEN
	return Gate.DOOR


func follow(cargo: Rescue, feet: Vector3, clear: bool, delta: float, opened: bool, work: float) -> void:
	if not _primed:
		# Let the last timber runner clear the opening before it shuts.
		if clear and feet.x>11.8: _returning=true
		if _returning:
			_stroke = maxf(0.,_stroke-delta*.68)
			gate.set_stroke(_stroke)
			_primed = is_zero_approx(_stroke)
	elif work!=_stroke or opened:
		_stroke = 1. if opened else work
		gate.set_stroke(_stroke)
	if not cargo.ashore: return
	var person := cargo.iven
	through = opened and feet.z > -10.0 and feet.x < 11.15
	if leg >= TRAIL.size():
		if person.recovery: person.recovery.shelter()
		person.watch_pack(Vector3.INF,false)
		Villagers.face(person,Gate.DOOR,delta)
		sheltered=true
		return
	if leg==4 and not opened:
		person.set_pose("brace")
		person.set_motion(0.)
		Villagers.face(person,feet,delta)
		return
	var near := cargo.threat.distance_squared_to(person.global_position)<23.0
	var pace := 2.64 if near else 1.72
	if leg>=5: pace=1.35
	if Villagers.walk(person,TRAIL[leg],pace,delta,"flee" if near else "limp",feet):
		leg+=1
	elif leg in [0,1,2,3] and person.position.distance_squared_to(TRAIL[leg])<.10:
		leg+=1
