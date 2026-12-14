extends RefCounted
## Brief actions after the load comes off. A nearby bear always takes priority.
const Duties := preload("res://characters/visuals/duties.gd")
var elapsed := 0.0
var ashore := false
var sheltered := -1.0
var reply := 0.0
var steady := 0.0
var breath := 0.0
var warmth := 0.0
var sway := 0.0
var glance := 0.0
var turn := -.84
var hand := 1

func _init(from_raft: bool) -> void:
	ashore = from_raft

func notice(person: Node3D, keeper: Vector3) -> void:
	if not keeper.is_finite() or elapsed > (2.31 if ashore else .12): return
	var target := person.to_local(keeper)
	turn = clampf(atan2(-target.x,-target.z),-.94,.94)
	hand = 0 if turn > 0 else 1

func shelter() -> void:
	if sheltered<0.0: sheltered = 0.0

func advance(delta: float, danger: float) -> void:
	elapsed += delta
	var t := elapsed
	var calm := 1.0 - clampf(danger,0.0,1.0)
	# Iven spreads both arms on the rolling deck, then signals from the bank.
	var start := 2.30 if ashore else .10
	steady = smoothstep(.16,.56,t)*(1.0-smoothstep(1.34,2.14,t))*calm if ashore else 0.0
	t -= start
	reply = smoothstep(0.0,.38,t)*(1.-smoothstep(.87,1.43,t))*calm
	glance = smoothstep(-.08,.32,t)*(1.-smoothstep(.97,1.44,t))*calm
	if sheltered < 0.0: return
	sheltered += delta
	t = sheltered
	breath = smoothstep(.17,.79,t)*(1.-smoothstep(2.07,3.54,t))*calm
	breath *= .94+.06*sin(5.47*t)
	var cold := fposmod(maxf(t-3.18,0.0),9.2)
	warmth = smoothstep(0.,.78,cold)*(1.-smoothstep(2.41,3.04,cold))*calm
	sway = sin(cold*10.4)

func torso() -> Vector3:
	return Vector3(-.61*breath-.078*warmth, turn*.35*glance, .081*turn*reply-.16*steady*cos(4.3*elapsed))

func place(arm: Node3D, elbow: Node3D, i: int) -> void:
	var side := -1.0 if i == 0 else 1.0
	if steady > .001:
		var roll := side*sin(4.3*elapsed)
		Duties.reach(arm,elbow,Vector3(side*(.606-.08*roll),.121+.136*roll,-.21-.157*side),side,steady)
	if reply > .001 and i == hand:
		var sweep := sin((elapsed-(2.3 if ashore else .1))*8.28)
		Duties.reach(arm,elbow,Vector3(side*(.51+.12*sweep),.91-.034*sweep,-.21),side,reply)
	if breath > .001:
		var chest := arm.get_parent() as Node3D
		var knee := Vector3(side*.158,.605,-.306)
		Duties.reach(arm,elbow,chest.transform.affine_inverse()*knee,side,breath)
	if warmth > .001:
		var mitten := Vector3(side*.058,.347+side*.036*sway,-.34)
		Duties.reach(arm,elbow,mitten,side,warmth)
