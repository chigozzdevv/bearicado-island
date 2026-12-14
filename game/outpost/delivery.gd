extends RefCounted
## Optional daylight runs follow the existing openings and reverse the same
## trail on the way home. The package is only delivered by ringing the bell.
const Territories := preload("res://world/territories.gd")
const Bell := preload("res://outpost/watch_bell.gd")
const YARD := [Vector2(1.4,1.8),Vector2(-3.6,0.65)]
const WEST := [Vector2(-6.17,0.15),Vector2(-6.28,-3.73),Vector2(-13.38,-3.66),Vector2(-14.11,12.05)]
const CLIMB := [Vector2(-12.49,-5.75),Vector2(-12.49,-9.6),Vector2(-13.04,-12.95)]
const PATHS := {
	"river": [Vector2(8.4,2),Vector2(12.1,2.02),Vector2(22.4,2.02),Vector2(24.3,2.98)],
	"ridge": [Vector2(-12.4,13.3),Vector2(-10.47,15.6)],
	"harbour": [Vector2(-16.85,13.82),Vector2(-17.03,18.88),Vector2(-19.3,20.07)],
	"pass": [Vector2(-7.97,-13.56),Vector2(-6.96,-16.69)],
}
const GOODS := {"river":"a spare brace","ridge":"a medical kit","harbour":"12 supplies","pass":"iron (+30 gate)"}
var trail_site := ""
var parcel := ""
var carried := false
var destination := Vector3.ZERO
var _trail := PackedVector2Array()
var _leg := 0
var _detour := -1
var kit: Node3D
var _package: Node3D
var _post: Node3D
var _barrier: StaticBody3D


func prepare(game, world) -> void:
	var spec: Dictionary = game._director.encounter
	if spec.get("mode") != "winter" or spec.has("journey") or int(spec.get("winter_night",0)) < 3:
		return
	# A field watch is a one-way walk. A village watch can use the same
	# bends for an optional round trip to pick up materials.
	trail_site = spec.get("relief","")
	if trail_site != "":
		destination = game._night.entry_point()
		_walk_to_site(game)
		return
	var settlements: Array = game._expansion.core_plots().filter(func(id): return Territories.side(id) not in spec.get("closed",[]))
	if settlements.is_empty(): return
	parcel = settlements[(int(spec.winter_night)-3) % settlements.size()]
	if parcel != "river":
		_trail.append_array(PackedVector2Array(YARD))
		_trail.append_array(PackedVector2Array(WEST))
		if parcel == "pass":
			_trail.remove_at(_trail.size()-1)
			_trail.append_array(PackedVector2Array(CLIMB))
	else:
		# The bridge is open to traffic in daylight. The watch closes it at dusk.
		_open_bridge(game)
	_trail.append_array(PackedVector2Array(PATHS[parcel]))
	destination = Vector3(_trail[-1].x,0,_trail[-1].y)
	_package = world._branch(world, "DayParcel", destination)
	world._crate(_package,Vector3.ZERO,0.62)
	kit = Bell.supply_tin()
	_package.add_child(kit)
	kit.scale = Vector3.ONE * 1.75
	kit.position = Vector3.UP * 0.795


func _open_bridge(game) -> void:
	_post = game._night.posts._river
	_barrier = game._night.posts._river_body
	_post.hide()
	_barrier.collision_layer = 0

func _walk_to_site(game) -> void:
	if trail_site in ["river","cove"]:
		_open_bridge(game)
		_trail.append_array(PackedVector2Array(PATHS.river.slice(0,3)))
		_trail.append(Vector2(24.35,1.65))
	else:
		_trail.append_array(PackedVector2Array(YARD))
		_trail.append_array(PackedVector2Array(WEST))
		if trail_site in ["pine","pass"]: _trail.remove_at(_trail.size()-1)
		match trail_site:
			"pine": _trail.append(Vector2(-16.52,-3.13))
			"pass":
				_trail.append_array(PackedVector2Array(CLIMB))
				destination = Vector3(-8.02,.08,-13.12)
			"flats": _trail.append_array(PackedVector2Array([Vector2(-10.48,13.4),Vector2(-2.4,13.4),Vector2(2.73,14.26)]))
			"wharf": _trail.append_array(PackedVector2Array([Vector2(-16.70,13.65),Vector2(-21.6,14.62)]))
			"ridge": _trail.append(Vector2(-11.36,13.56))
			"harbour":
				if game._director.encounter.has("route"):
					# Approach the tool roll on the open side of the runners.
					_trail[-1] = Vector2(-15.56,11.83)
					_trail.append(Vector2(-15.26,13.37))
	_trail.append(Vector2(destination.x,destination.z))

func trailhead() -> Vector3:
	# Once the crew have packed, join them on the last stretch of open road.
	# Keep the arrival continuous, including all the bends around solid walls.
	var span := 0.0
	for i in range(_trail.size()-2, -1, -1):
		span += _trail[i].distance_to(_trail[i+1])
		if span >= 13.0 and (trail_site not in ["river","cove"] or i==0):
			_leg = i + 1
			_detour = 2
			return Vector3(_trail[i].x,0.08,_trail[i].y)
	return Vector3(-1.6,0.08,6.75)

func clear() -> void:
	if is_instance_valid(_post):
		_post.show()
		_barrier.collision_layer = 1
		_post = null
		_barrier = null
	if is_instance_valid(_package):
		_package.queue_free()
		_package = null
	parcel = ""
	trail_site = ""
	carried = false
	_leg = 0
	_detour = -1
	_trail.clear()


func collect() -> void:
	carried = true
	kit.hide()
	_trail.reverse()
	_leg = 1


func guide(at: Vector3, bell: Vector3) -> Vector3:
	var feet := Vector2(at.x,at.z)
	# A player who took the supplies first is on the other side of the
	# timber stack. Lead them out along its open edge before joining the trail.
	if not carried:
		const DETOUR := [Vector2(-5.48,5.83),Vector2(-1.91,5.73)]
		if _detour < 0: _detour = 0 if at.x < -3.1 and at.z > 3.0 else DETOUR.size()
		while _detour < DETOUR.size() and feet.distance_to(DETOUR[_detour]) <= 0.82:
			_detour += 1
		if _detour < DETOUR.size():
			return Vector3(DETOUR[_detour].x,0,DETOUR[_detour].y)
	# Skip passed bends if the player took a shortcut.
	for i in range(_trail.size()-1, _leg-1, -1):
		if feet.distance_to(_trail[i]) <= 0.82:
			_leg = i+1
			break
	if _leg >= _trail.size(): return bell if carried else destination
	return Vector3(_trail[_leg].x,0,_trail[_leg].y)


func prompt() -> String:
	if trail_site != "": return "Head to " + Territories.title(trail_site)
	if carried:
		return "Bring the parcel to the bell"
	return "Optional   ·   " + Territories.title(parcel)
