extends RefCounted
## Fit contacts to the displayed pose. Each lobe is measured in the coat's
## bind space. Cache its inverse only when this animal is tested for contact.

var _skeleton: Skeleton3D
var _bones := PackedInt32Array()
var _bind: Array[Transform3D] = []
var _pose: Array[Transform3D] = []
var dirty := true

func fit(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_lobe("Pelvis",Vector3(0,.935,.82),Vector3(.485,.58,.628))
	_lobe("Spine",Vector3(0,1.05,.20),Vector3(.51,.647,.738))
	_lobe("Chest",Vector3(0,1.166,-.265),Vector3(.565,.707,.683))
	_lobe("Neck",Vector3(0,1.264,-.665),Vector3(.448,.465,.445))
	_lobe("Head",Vector3(0,1.268,-.967),Vector3(.325,.342,.311))
	_lobe("Head",Vector3(0,1.158,-1.243),Vector3(.139,.134,.198))
	_lobe("Jaw",Vector3(0,1.06,-1.167),Vector3(.148,.087,.194))
	for side: String in ["L","R"]:
		var x := -1. if side=="L" else 1.
		_lobe("Fore"+side+"Upper",Vector3(.356*x,.889,-.275),Vector3(.252,.538,.282))
		_lobe("Fore"+side+"Lower",Vector3(.411*x,.404,-.177),Vector3(.174,.379,.191))
		_lobe("Fore"+side+"Paw",Vector3(.402*x,.13,-.313),Vector3(.146,.142,.209))
		_lobe("Hind"+side+"Upper",Vector3(.271*x,.74,.886),Vector3(.214,.469,.32))
		_lobe("Hind"+side+"Lower",Vector3(.312*x,.375,.891),Vector3(.14,.339,.212))
		_lobe("Hind"+side+"Paw",Vector3(.304*x,.123,.886),Vector3(.143,.126,.226))
	_pose.resize(_bind.size())

func _lobe(joint: String, center: Vector3, radii: Vector3) -> void:
	var bone := _skeleton.find_bone(joint)
	_bones.append(bone)
	var unit := Transform3D(Basis.from_scale(radii),center)
	_bind.append(unit.affine_inverse()*_skeleton.get_bone_global_rest(bone))

func _refresh() -> void:
	for i in _pose.size():
		_pose[i] = _bind[i]*_skeleton.get_bone_global_pose(_bones[i]).inverse()
	dirty = false

func nearest_joint(point: Vector3) -> int:
	if dirty: _refresh()
	var joint := _bones[0]
	var nearest := INF
	for i in _pose.size():
		var gap := absf((_pose[i]*point).length_squared()-1.)
		if gap < nearest:
			nearest = gap
			joint = _bones[i]
	return joint

func entry(origin: Vector3, ray: Vector3, limit: float) -> float:
	var middle := origin - Vector3.UP
	var length := ray.length_squared()
	if length < 0.000001: return INF
	var near := clampf(-middle.dot(ray)/length,0.,limit)
	if (middle+ray*near).length_squared()>4.41: return INF
	if dirty: _refresh()
	var first := limit
	for local: Transform3D in _pose:
		var point := local*origin
		var distance := point.length_squared()-1.
		if distance <= 0.: return 0.
		var line := local.basis*ray
		var inward := -point.dot(line)
		if inward<=0.: continue
		var a := line.length_squared()
		var disc := inward*inward-a*distance
		if disc>=0.: first = minf(first,(inward-sqrt(disc))/a)
	return first if first<limit else INF
