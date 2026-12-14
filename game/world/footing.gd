extends RefCounted
## Outside the inner shelf, test the actual support ahead. Piers, the
## moving gangway and the deck extend past the island in different places.
# Low steps are solid for the keeper. The pack samples their height
# beneath its paws without treating the whole footprint as a wall.
const STEP := 32
const CENTER := Vector3(3.2,0,3.6)
const INNER := 24.0*24.0
const EDGE := -.205
var _probe := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	_probe.collision_mask = 1 | 16 | STEP


func supported(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	_probe.from = at+Vector3.UP*.43
	_probe.to = at - Vector3.UP*.64
	var hit := space.intersect_ray(_probe)
	if hit.is_empty(): return false
	# The sloping jetty reaches the skiff well below the snow line.
	if hit.position.y<EDGE: return hit.collider.get_meta("footing","")=="boards"
	return hit.normal.y>.682


func step(actor: Node3D, stride: Vector3) -> Vector3:
	var at := actor.global_position
	if at.distance_squared_to(CENTER)<INNER or stride.length_squared()<.0000001: return stride
	var space := actor.get_world_3d().direct_space_state
	var facing := stride.normalized()
	var next := at+stride
	if supported(space,next+facing*.58): return stride
	# Shorten the last steps. Sideways movement is still possible along
	# the edge, including the angled end of the harbour boardwalk.
	if supported(space,next+facing*.19): return stride*.73
	var side := (at-CENTER).cross(Vector3.UP).normalized()
	var along := side*stride.dot(side)
	if along.length_squared()>.04*stride.length_squared() and supported(space,at+along+along.normalized()*.20):
		return along
	return Vector3.ZERO
