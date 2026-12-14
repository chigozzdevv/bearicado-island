extends RefCounted

const Duties := preload("res://characters/visuals/duties.gd")
const PALM := Duties.PALM
const HANDLE := Vector3.UP*.117
const BASE := Vector3.UP*.064

var shelf: Vector3
var age := 0.
var placing := 0.
var latch := 0.
var waiting := 0.
var turn := 0.
var warm := 0.


func _init(top: Vector3) -> void:
	shelf = top


func advance(delta: float) -> void:
	age += delta
	placing = smoothstep(.16,.88,age)
	latch = smoothstep(.57,1.07,age)*(1.-smoothstep(2.35,2.90,age))
	waiting = smoothstep(2.12,3.54,age)
	# Look across the yard between visits to the lantern.
	var beat := fmod(maxf(0.,age-3.)+.32*sin(age*.71),13.3)
	warm = smoothstep(2.68,4.52,beat)*(1.-smoothstep(7.21,8.52,beat))*waiting
	turn = waiting*(.78 + .13*cos(.96*age) - .55*smoothstep(8.7,10.,beat)*(1.-smoothstep(11.,13.,beat)))


func torso() -> Vector3:
	return Vector3(-.192*placing*(1.-waiting)-.068*warm,-.23*turn+.082*latch,.045*latch-.045*warm)


func glance() -> Vector2:
	return Vector2(.31*placing*(1.-waiting)-.85*turn, -.44*placing*(1.-waiting)-.16*warm)


func place(person, tin: Node3D) -> void:
	var chest: Node3D = person._body
	var left: Node3D = person._elbows[0]
	var lift := smoothstep(.015,.39,age)
	var pose := Basis.IDENTITY
	if lift < 1.: pose = tin.global_basis.orthonormalized().slerp(pose,lift)
	var grip := 1.-smoothstep(1.96,2.52,age)
	var slide := smoothstep(.39,.93,age)
	var drop := smoothstep(.89,1.24,age)
	var draw := smoothstep(1.46,2.,age)
	# Clear the front edge before moving the tin over the boards.
	var lip := Vector3(-.416,0.,-.182)
	var arc := lip*(1.-slide+draw) + Vector3.UP*(.138*(1.-drop)+.101*draw)
	var above := shelf + BASE + HANDLE + arc
	Duties.reach(person._arms[0],left,chest.to_local(above),-1.,lift*grip)
	if latch > .001:
		var press := smoothstep(1.39,1.56,age)*(1.-smoothstep(1.7,2.,age))
		var catch := shelf + BASE + Vector3(-.083,.062-.021*press,.036+.027*press)
		var stage := shelf + Vector3(-.34,.234,.207)
		var near := smoothstep(1.05,1.42,age)*(1.-smoothstep(1.92,2.38,age))
		catch = stage.lerp(catch,near)
		Duties.reach(person._arms[1],person._elbows[1],chest.to_local(catch),1.,latch)
	if warm > .001:
		for i in 2:
			var side := -1. if i==0 else 1.
			var at := Vector3(side*.045+.016,.378,-.338)
			at.y += .028*sin(11.*age)*side + .011*sin(2.83*age)
			Duties.reach(person._arms[i],person._elbows[i],at,side,warm)
	if age < 1.24:
		tin.global_transform = Transform3D(pose,left.to_global(PALM)-pose*HANDLE)
	else:
		tin.global_transform = Transform3D(Basis.IDENTITY,shelf+BASE)
