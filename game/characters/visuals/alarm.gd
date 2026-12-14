extends RefCounted
## One recoil over a sustained cover pose. Keyed at flinch, contact, weight
## transfer, hold and recovery. Feet stay with the locomotion solver.
const COVER := [
	Vector4(0.0,0.0,0.0,0.0), Vector4(0.085,0.18,0.52,0.20),
	Vector4(0.19,0.91,1.0,0.96), Vector4(0.31,1.0,0.91,1.0),
	Vector4(0.47,0.79,0.75,0.85), Vector4(0.72,0.66,0.73,0.77),
	Vector4(0.94,0.24,0.35,0.21),Vector4(1.14,0,0,0)
]
var where := Vector3.INF
var close := false
var _age := 1.14
var _side := 1.0
var _on := false
var bend := 0.0
var flinch := 0.0
var shelter := 0.0
var focus := 0.0
var turn := 0.0

func recoil() -> void:
	_age = 0.065

func step(actor: Node3D,delta:float) -> void:
	if close and not _on and _age>0.76: _age=0.0
	_on=close
	_age=minf(0.72 if close else 1.14,_age+delta)
	for i in range(1,COVER.size()):
		var a: Vector4=COVER[i-1]
		var b: Vector4=COVER[i]
		if _age>b.x: continue
		var pose:=a.lerp(b,smoothstep(a.x,b.x,_age))
		bend=pose.y
		flinch=pose.z
		shelter=pose.w
		break
	var watching := where.is_finite()
	if watching:
		var local := actor.to_local(where)
		if absf(local.x)>0.28: _side=-signf(local.x)
		var desired := atan2(-local.x,-local.z)
		if local.z>0 and absf(local.x)<0.28: desired=_side*PI
		turn=move_toward(turn,clampf(desired,-1.35,1.35),delta*5.8)
	focus=lerpf(focus,float(watching),1.0-exp(-delta*(16.0 if watching else 4.8)))

func shield(arm:Node3D,elbow:Node3D,index:int,weight:=1.) -> void:
	var pose := shelter*weight
	if pose<=0: return
	var near_side := (_side>0)==(index==0)
	arm.rotation=arm.rotation.lerp(Vector3(1.26 if near_side else 0.66,0.23*_side,-0.28 if index==0 else 0.28),pose)
	elbow.rotation.x=lerpf(elbow.rotation.x,1.42 if near_side else 1.08,pose)
