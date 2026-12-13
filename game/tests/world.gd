extends SceneTree
## Sweep a defender-sized capsule using the player's collision mask. Rays alone
## would miss holes a whole player can walk into, and cannot prove a route is open.

const Winter = preload("res://outpost/winter.gd")
const Watch = preload("res://outpost/villagers.gd")
var _failures := 0
var _world: Node3D
var _body = preload("res://characters/defender/defender.tscn").instantiate()

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAILED: ", message)

func _blocked(a: Vector3, b: Vector3) -> bool:
	return _body.test_move(Transform3D(Basis.IDENTITY, a), b - a, null, 0.001, true)

func _floor_y(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 2.0, 5)
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.y if not hit.is_empty() else - 1000.0

func _walk_cycle(actor: Node3D) -> void:
	var raw_extent := 0.0
	var hem := -0.177 if actor.role == "wall" else - 0.235
	var vertices: Array[PackedVector3Array] = []
	for leg: Node3D in actor._legs:
		vertices.append(leg.get_node("Mesh").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	var aligned := true
	for speed in [2.05, 3.50, 7.1]:
		actor.set_motion(speed)
		for step in 42:
			actor._process(1.0 / 54.0)
			for side in 2:
				var cloth: ShaderMaterial = actor._thigh_fabric[side]
				var fitted: Transform3D = cloth.get_shader_parameter("thigh_to_coat")
				var current: Transform3D = actor._body.transform.affine_inverse() * actor._legs[side].transform
				aligned = aligned and current.is_equal_approx(fitted) and cloth.get_shader_parameter("inside_coat") and is_equal_approx(cloth.get_shader_parameter("hem_height"), hem)
				aligned = aligned and is_equal_approx(cloth.get_shader_parameter("knee_angle"), actor._knees[side].rotation.x)
				for vertex in vertices[side]:
					var garment_point := current * vertex
					if garment_point.y < hem or garment_point.y > 0.11:
						continue
					var normalized := Vector2(garment_point.x / 0.193, (garment_point.z - 0.008) / 0.156)
					raw_extent = maxf(raw_extent, normalized.length())
	_check(aligned and raw_extent > 1.01, "%s coat-space fitting tracks each thigh through walk, jog and sprint" % actor.role)


func _run() -> void:
	_world = Winter.new()
	root.add_child(_world)
	var watch := Watch.new()
	_world.add_child(watch)
	root.add_child(_body)
	for frame in 3: await physics_frame
	for lane in [[-8.5, 10.0], [-3.15, 10.0], [0.0, 10.05], [1.96, 10.04], [7.3, 10.0]]:
		_check(_blocked(Vector3(lane[0], 0.08, lane[1] - 1), Vector3(lane[0], 0.08, lane[1] + 1)), "Closed south wall at x=%s stops a sprint" % lane[0])
	_check(not _blocked(Vector3(10.78, 0.20, 1.95), Vector3(13.08, 0.20, 1.95)), "River opening is wide enough for the defender")
	_check(not _blocked(Vector3(-10.9, 0.08, -3.7), Vector3(-13.25, 0.08, -3.7)), "West pier passage is walkable")
	_check(not _blocked(Vector3(-4.3, 0.08, -9.2), Vector3(-4.3, 0.08, -11.5)), "North passage stays open")
	_check(not _blocked(Vector3(-1.5, 0.08, 13.4), Vector3(-1.5, 0.08, 16.4)), "New watch spawn has a clear approach")
	_check(_blocked(Vector3(1.26, 0.07, 2.6), Vector3(1.26, 0.07, 1.7)), "The runner occupies physical space")
	_check(_blocked(Vector3(5.15, 0.07, 5.06), Vector3(5.15, 0.07, 4.05)), "The lookout occupies physical space")
	_check(_blocked(Vector3(4.0, 0.06, 8.91), Vector3(5.2, 0.06, 8.91)), "Village sign is solid")
	_check(_blocked(Vector3(9.92, 0.07, 1.85), Vector3(9.92, 0.07, 3.15)), "Winch cannot be walked through")
	_check(_blocked(Vector3(4.98, 0.03, 4.42), Vector3(6.68, 0.03, 4.42)), "Bell frame cannot be walked through")
	_check(_blocked(Vector3(-3.35, 0.05, 11.6), Vector3(-3.35, 0.05, 12.6)), "Gate lantern posts stop movement")
	_check(_blocked(Vector3(-7.5, 0.05, 0.78), Vector3(-7.5, 0.05, 1.65)), "Chopping block is solid")
	_check(_blocked(Vector3(4.08, 0.05, -1.60), Vector3(5.26, 0.05, -1.60)), "Stacked supplies are solid")
	_check(_blocked(Vector3(-6.1, 0.05, 2.8), Vector3(-6.1, 0.05, 4.05)), "Workbench is solid")
	_check(_blocked(Vector3(1.42, 0.46, -1.09), Vector3(1.42, 0.46, -2.15)), "Lodge porch upright is solid")
	_check(_blocked(Vector3(2.08, 0.48, -2.49), Vector3(0.84, 0.48, -2.49)), "Lodge porch side rail is solid")
	_check(_floor_y(Vector3(0.36, 0.52, -2.45)) > 0.34, "Lodge deck actually supports both sides of the porch")
	_check(_floor_y(Vector3(-1.11, 0.41, -1.48)) > 0.12, "Front steps meet the landing")
	_check(_blocked(Vector3(-1.11, 0.43, -2.15), Vector3(-1.11, 0.43, -3.36)), "Lodge door and wall are solid")
	var settlement = _world.get_node("Bearicado")
	for label in ["NetMenders", "Watchkeepers", "Boathouse"]:
		var cabin: Node3D = settlement.get_node(label)
		_check(_blocked(cabin.to_global(Vector3(0, 0.12, 2.55)), cabin.to_global(Vector3(0, 0.12, 0.6))), "%s rotated wall stops the defender" % label)
	_check(absf(_floor_y(Vector3(17.4, 0.3, 2.03)) - 0.171) < 0.04, "Bridge deck supports feet above the ice")
	var dock: Node3D = settlement.get_node("OldJetty")
	_check(_blocked(dock.to_global(Vector3(0, -0.12, 1.6)), dock.to_global(Vector3(1.34, -0.12, 1.6))), "Pier rail holds the player above the shore")
	var outer_deck := dock.to_global(Vector3(0, -0.74, 5.04))
	_check(absf(_floor_y(outer_deck) - outer_deck.y) < 0.06, "Outer gangway supports feet above open water")
	var forest := _world.get_node("Forest")
	var trunks := forest.get_node_or_null("TreeTrunks")
	var blocks_tree := false
	if trunks and trunks.get_child_count() > 0:
		var trunk: Vector3 = trunks.get_child(0).global_position
		blocks_tree = _blocked(Vector3(trunk.x - 0.85, 0.32, trunk.z), Vector3(trunk.x + 0.4, 0.32, trunk.z))
	_check(blocks_tree, "Solid trunks match the rendered evergreens")
	_check(_blocked(Vector3(-5.9, 0.16, 17.4), Vector3(-5.9, 0.16, 19.0)), "Snow-capped granite blocks movement in the south clearing")
	_walk_cycle(watch.runner)
	_walk_cycle(watch.scout)
	_body.global_position = Vector3(0, 0.05, 7.4)
	_body.velocity = Vector3.ZERO
	_body.set_view(PI, 0.0, true)
	_body.touch_input = Vector2.UP
	for frame in 48: await physics_frame
	_check(_body.position.z > 9.25 and _body.position.z < 9.65, "Holding forward at sprint speed physically stops against the gate")
	_body.global_position = Vector3(10.10, 0.06, 2.02)
	_body.velocity = Vector3.ZERO
	_body.set_view(-PI / 2.0, 0.0, true)
	for frame in 59: await physics_frame
	_check(_body.position.x > 14 and _body.position.y > 0.14, "The same controller can run through the river opening and onto the deck")
	_body.touch_input = Vector2.ZERO
	_world.queue_free()
	_body.queue_free()
	await create_timer(0.40).timeout
	quit(1 if _failures else 0)
