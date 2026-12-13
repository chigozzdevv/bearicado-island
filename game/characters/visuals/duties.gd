extends RefCounted
## Assignments may change every dusk. The villager's face, build and clothing
## stay with that person even when they move from supplies to the river.
const IDENTITIES := {
	# face, parka, yoke, wool, height, girth, jaw width, head height, hat
	"Mara":  ["runner","315957","1a3136","d7a955",1.000,1.000,1.00,1.00,"hood"],
	"Iven":  ["wall","374c5f","304156","b85334",1.000,1.000,1.00,1.00,"beard"],
	"Tova":  ["traps","777c4e","3d4e3f","bf6a45",1.000,1.000,1.00,1.00,"plaits"],
	"Runa":  ["traps","794239","503030","c2a575",0.954,1.012,1.05,0.99,"hood"],
	"Edda":  ["runner","4a465c","302c40","be7655",0.985,1.033,1.04,0.98,"plaits"],
	"Liv":   ["traps","476c77","263e4d","dad1b7",1.031,0.966,0.96,1.05,"cap"],
	"Nils":  ["wall","766343","493927","d69340",1.041,1.069,1.06,0.96,"cap"],
	"Signe": ["runner","933e2c","682820","d9d2a5",1.019,0.982,0.97,1.05,"cap"],
	"Kari":  ["traps","3f485a","2a3540","b14c39",0.973,0.948,1.03,1.05,"plaits"],
	"Astrid":["runner","976137","5c402b","557471",0.966,0.984,1.00,1.03,"hood"],
	"Oskar": ["wall","44533d","243027","af935c",0.984,1.04,0.97,1.03,"beard"],
	"Soren": ["wall","673931","442522","788b8b",1.019,0.966,1.01,1.03,"hood"],
}
const PALM := Vector3(0, -0.321, -0.012)
var cargo: Node3D
var hammer: Node3D
var home: Transform3D
var peg: Node3D
var grip := 0.0
var labour := 0.0
var pass_over := 0.0
var warn := 0.0
var escape := 0.0
var age := 0.0
var blow := 0.0
var raised := 0.0
var lift := 0.0
var list := 0.0
var stamp := 0.0
var anchor := Vector3(0.144,0.657,-0.475)
var rail := Vector3.ZERO

func attach(torso: Node3D) -> void:
	cargo = Node3D.new()
	cargo.name = "CarrySocket"
	cargo.position = Vector3(0,0.234,-0.33)
	torso.add_child(cargo)

func advance(pose: String, weight: float, delta: float) -> void:
	var rise := 1.0-exp(-delta*14)
	grip = lerpf(grip, float(pose == "carry"), rise)
	pass_over = lerpf(pass_over, float(pose == "offer"), rise)
	labour = lerpf(labour, weight if pose == "brace" else 0.0, rise)
	warn = lerpf(warn, weight if pose == "alarm" else 0.0, rise)
	escape = lerpf(escape, float(pose == "flee"), rise)
	age = age + delta if pose == "brace" else 0.0
	# Lift slowly, drive down, let the head rebound, then set again.
	var u := fposmod(age / 0.84, 1.0)
	raised = smoothstep(0.06,0.51,u)*(1.0-smoothstep(0.51,0.72,u))
	blow = smoothstep(0.49,0.72,u)*(1.0-smoothstep(0.72,0.86,u))
	lift = smoothstep(0.66,0.86,u)*(1.0-smoothstep(0.86,1.0,u))*0.18
	if hammer:
		if labour > 0.28 and hammer.get_parent() == peg:
			hammer.reparent(peg.get_parent().get_node("ArmR/Elbow"),false)
		elif labour <= 0.28 and hammer.get_parent() != peg:
			hammer.reparent(peg,false)
			hammer.transform = home
# Two rigid links, solved in the torso frame. The elbow pole keeps the joint
# outboard, even when crossing the forearm beneath a timber or reaching down.
static func reach(arm: Node3D, elbow: Node3D, target: Vector3, side: float, weight: float) -> void:
	if weight < 0.001: return
	var line := target - arm.position
	var upper := elbow.position.length()
	var lower := PALM.length()
	var d := clampf(line.length(),0.065,upper+lower-0.001)
	var axis := line.normalized()
	var pole := Vector3(0.47*side,-0.81,0.36)
	pole = (pole-axis*pole.dot(axis)).normalized()
	var along := (upper*upper-lower*lower+d*d)/(2.0*d)
	var hinge := axis*along+pole*sqrt(maxf(0,upper*upper-along*along))
	var top := Quaternion(elbow.position.normalized(), hinge.normalized())
	var bottom := top.inverse()*Quaternion(PALM.normalized(),(axis*d-hinge).normalized())
	arm.quaternion = arm.quaternion.slerp(top,weight)
	elbow.quaternion = elbow.quaternion.slerp(bottom,weight)

func place(arm: Node3D, elbow: Node3D, i: int, kneel: float, stranded: bool, time: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	if grip > 0.001:
		reach(arm,elbow,cargo.position+Vector3(side*0.218,-0.103,-0.020),side,grip)
	if labour > 0.001:
		# Left hand holds the end while the right arm seats it.
		var chest := arm.get_parent() as Node3D
		var goal := Vector3(-0.21,1.114,-0.358)
		if i == 1:
			goal = Vector3(0.263+raised*0.07,1.352+0.23*(raised+lift)-blow*0.014,-0.25+0.107*raised)
		reach(arm,elbow,chest.transform.affine_inverse()*goal,side,labour)
		if i == 1 and hammer and hammer.get_parent() == elbow:
			# Resolve after IK so the head meets the top of the beam even as
			# the torso rolls, without lagging behind the wrist by a frame.
			var wrist := chest.basis * arm.basis * elbow.basis
			hammer.basis = wrist.orthonormalized().inverse()*Basis(Vector3.RIGHT,-1.11+1.43*raised-0.80*blow)
			hammer.position = PALM + hammer.basis*Vector3(-0.02,0.17,0.023)
	if i == 0:
		reach(arm,elbow,Vector3(-0.18,0.248,-0.444),side,pass_over)
	if i == 1:
		reach(arm,elbow,Vector3(0.168,0.47-0.27*warn,-0.432),side,warn)
	if kneel > 0.001:
		if stranded:
			var call := smoothstep(0.00,0.43,sin(time*2.56))*(1.0-stamp)
			var free := Vector3(-0.275-0.12*call,0.38+call*0.58,-0.394+0.11*call)
			reach(arm,elbow,free if i==0 else rail,side,kneel)
		else:
			var point := Vector3(-0.155,0.013,-0.273) if i==0 else Vector3(-0.077,0.239,-0.244)
			reach(arm,elbow,point,side,kneel)
