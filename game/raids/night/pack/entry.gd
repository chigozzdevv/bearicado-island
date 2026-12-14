extends RefCounted
## Entry clearings are shared by the territory and its return patrol.
## Buildings and the camera can change during a night. Check both at
## the time the animal arrives, even while the route grid is loading.
const LANES := {
	"harbour": [
		Vector3(-24,.06,17.9),Vector3(-12.32,.06,24.24),Vector3(-22.32,.06,10.58),
		Vector3(-14,.06,23.83),Vector3(-25.4,.06,19.86),Vector3(-18.9,.06,13.2),
		Vector3(-10.98,.06,14.08)],
	"pass": [
		Vector3(-1.62,.06,-23.54),Vector3(4,.06,-14.03),Vector3(-16.13,.06,-14.11),
		Vector3(-11,.06,-12.32),Vector3(2,.06,-22),Vector3(-13.38,.06,-20.86),
		Vector3(-17.5,.06,-12.7)],
	"pine": [
		Vector3(-24.68,.06,-5.7),Vector3(-13.3,.06,-15.2),Vector3(-24,.06,1.5),
		Vector3(-13.8,.06,-2.83),Vector3(-11.5,.06,-12.22),Vector3(-18.32,.06,1.51)],
	"cove": [
		Vector3(22.84,.06,-17.56),Vector3(13.8,.06,-12.2),Vector3(15.4,.06,-2.4),
		Vector3(30.7,.06,-3.1),Vector3(25.54,.06,-14.8),Vector3(18.68,.06,-19.03),
		Vector3(23.16,.06,-0.52),Vector3(30.64,.06,-6.24)],
	"flats": [
		Vector3(-2.8,.06,19.9),Vector3(10.9,.06,15.6),Vector3(-0.8,.06,29.7),
		Vector3(13.7,.06,26.88),Vector3(8.61,.06,28.86),Vector3(-2.8,.06,24.4),
		Vector3(3.3,.06,13.4)],
	"wharf": [
		Vector3(-24.5,.06,-2.8),Vector3(-20.36,.06,13.56),Vector3(-26.4,.06,0.38),
		Vector3(-26,.06,14),Vector3(-16.65,.06,11.94),Vector3(-17.5,.06,-1.04),
		Vector3(-27.68,.06,11.36),Vector3(-18.04,.06,4.55)],
	"ridge": [
		Vector3(-21.2,.06,13.7),Vector3(3,.06,27),Vector3(-22,.06,19.5),
		Vector3(-15,.06,12.76),Vector3(-4,.06,27.23),Vector3(4,.06,20.56),
		Vector3(-16,.06,21),Vector3(-4,.06,22.32),Vector3(-20.32,.06,23.86)],
	"summit": [
		Vector3(-22,.06,19.5),Vector3(4,.06,20.56),Vector3(-21.2,.06,13.7),
		Vector3(8.69,.06,24.14),Vector3(-16,.06,21),Vector3(3,.06,27),
		Vector3(11.32,.06,26.32),Vector3(-4,.06,27.23),Vector3(-4,.06,22.32),
		Vector3(-15,.06,12.76),Vector3(-20.32,.06,23.86)],
	"winch": [
		Vector3(17.42,.06,-20.08),Vector3(13.2,.06,-19.35),Vector3(21.04,.06,-18.4),
		Vector3(27.32,.06,-3),Vector3(14.2,.06,-0.55),Vector3(26.68,.06,-10.32),
		Vector3(13.35,.06,-14.55)],
	"river": [
		Vector3(20.3,.06,-14.3),Vector3(15,.06,-14.5),Vector3(21,.06,-16),
		Vector3(25.38,.06,-14),Vector3(29.8,.06,-1.7),Vector3(29.8,.06,2.1),
		Vector3(20.7,.06,10.3),Vector3(15.2,.06,11.3),Vector3(27.32,.06,-3),
		Vector3(26.68,.06,-10.32)],
	"north": [
		Vector3(8.9,.05,-20.3),Vector3(-4.3,.05,-18.7),
		Vector3(13.45,.05,-18.20),Vector3(4.13,.05,-20.1),
		Vector3(1,.05,-21.6),Vector3(-1.5,.05,-20.4)],
	"gate": [
		Vector3(0,.05,25),Vector3(3.12,.05,25),Vector3(-3.12,.05,25),
		Vector3(5.2,.05,24.4),Vector3(-5.2,.05,24.4),Vector3(2,.05,27.7),
		Vector3(-1.33,.05,28),Vector3(-4.73,.05,27.83)]
}
const Bear := preload("res://raids/night/pack/ursid.gd")
var _used: Array[Vector3] = []
var _probe := PhysicsShapeQueryParameters3D.new()
var _cast := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	_probe.collision_mask = 1 | 4 | 8
	_probe.margin = .046
	_cast.collision_mask = 1 | 4


func clear() -> void:
	_used.clear()


func ground(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	_cast.from = at + Vector3.UP*2.7
	_cast.to = at - Vector3.UP*.52
	var hit := space.intersect_ray(_cast)
	if hit.is_empty() or hit.normal.y<.76 or hit.position.y<-.17 or hit.position.y>.24:
		return Vector3.INF
	at.y = hit.position.y + .018
	return at


func _fits(space: PhysicsDirectSpaceState3D, b: Bear, at: Vector3, focus: Vector3) -> bool:
	# The body is a horizontal capsule. A clear paw print can still put
	# the shoulder inside a tree, especially on the turn out of cover.
	var bearing := focus - at
	var turn := Basis(Vector3.UP,atan2(-bearing.x,-bearing.z))
	_probe.transform = Transform3D(turn,at) * b._body.transform
	return space.intersect_shape(_probe,1).is_empty()


func _exposed(pack, camera: Camera3D, at: Vector3, focus: Vector3, size: float) -> bool:
	var eye := camera.global_position
	var chest := at + Vector3.UP*size
	if camera.is_position_in_frustum(chest) and pack._visible_line(eye,chest): return true
	# A tree trunk can hide the centre without screening either end.
	var axis := at.direction_to(focus)*size
	for sample: Vector3 in [chest+axis, chest-axis*.83, chest+Vector3.UP*.32*size]:
		if camera.is_position_in_frustum(sample) and pack._visible_line(eye,sample): return true
	return false


func _rank(pack, b: Bear, camera: Camera3D, at: Vector3, focus: Vector3) -> float:
	var rank := 0.
	for other in pack.bears:
		if other == b or other.hp<=0: continue
		var apart := at.distance_to(other.global_position)
		if apart<2.1: return -INF
		rank -= maxf(0.,4.22-apart)
	if is_instance_valid(pack.escort) and pack.escort.global_position.distance_squared_to(at)<24.:
		return -INF
	if camera:
		var eye := camera.global_position
		var point := at + Vector3.UP*b.size
		var span := eye.distance_to(point)
		if span<5.8: return -INF
		var heading := (-camera.global_basis.z).dot(eye.direction_to(point))
		rank -= maxf(0.,8.9-span)*1.18
		if heading>.12 and _exposed(pack,camera,at,focus,b.size):
			rank -= 7.+maxf(0.,13.-span)
			if span<12.15: rank -= 20.
		# Prefer a screened approach from the side to a pack appearing
		# directly behind the player whenever the weather turns.
		rank -= maxf(0.,-.18-heading)*6.
		if b.id==1 or b.slot==0:
			rank += 3.14*heading
		elif pack.freeze in ["red","storm"]:
			rank += .35*heading
		else:
			rank += .96*heading
	for previous in _used:
		if previous.distance_squared_to(at)<4.: rank -= 2.96
	return rank - absf(at.distance_to(focus)-10.35)*.27


func choose(pack, b: Bear, options: Array, focus: Vector3, anchor: Vector3, preferred := Vector3.INF) -> Vector3:
	var space: PhysicsDirectSpaceState3D = pack.get_world_3d().direct_space_state
	var camera: Camera3D = pack.get_viewport().get_camera_3d()
	_probe.shape = b._shape
	_probe.exclude = [b.get_rid()]
	var best := -INF
	var found := Vector3.INF
	# Try the intended opening first. If a new workshop or another
	# animal blocks a narrow bank, search alongside it before giving up.
	for ring in 3:
		var steps := 1 if ring==0 else 6
		for index in options.size()*steps:
			var lane: Vector3 = options[(b.id+pack._rush+index/steps)%options.size()]
			if ring:
				var turn := (index%steps)*TAU/steps + ring*.48
				lane += Vector3(cos(turn),0,sin(turn))*2.36*ring
			var offset := 0.
			if preferred.is_finite(): offset = -minf(20.,lane.distance_to(preferred))*.51
			var score := _rank(pack,b,camera,lane,focus) + offset
			if score<=best or (ring and score < -18. and found.is_finite()): continue
			if pack.paths:
				var start: Vector3 = pack.paths.spawn(lane,anchor)
				if not start.is_equal_approx(lane):
					lane = start
					score = _rank(pack,b,camera,lane,focus) + offset
					if score<=best: continue
			var at := ground(space,lane)
			if not at.is_finite() or not _fits(space,b,at,focus): continue
			best = score
			found = at
			if ring and best > -5.: break
		if found.is_finite() and best> -20.: break
	if found.is_finite():
		_used.append(found)
		if _used.size()>3: _used.pop_front()
	return found
