extends SceneTree
## Covers the playable eye camera, movement, first-person action and visible equipment.

const Defender := preload("res://characters/defender/defender.gd")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(_wall(Vector3(0.0, -0.15, 0.0), Vector3(32.0, 0.3, 32.0)))
	var player := Defender.new()
	stage.add_child(player)
	player.position = Vector3(0.0, 0.05, 0.0)
	player.set_view(0.0)
	await create_timer(0.18).timeout

	var start := player.position
	var eye := player.view_camera()
	var hands := eye.get_node("FirstPersonHands")
	var right := hands.get_node("RightGlove") as Node3D
	var left := hands.get_node("LeftGlove") as Node3D
	var blade := right.get_node("AuroraSword") as Node3D
	var tip := Vector3(0.04, 0.91, 0.0)
	_check(eye.current and absf(eye.global_position.y - player.global_position.y - 1.65) < 0.035,
		"play begins looking from a human eye height")
	_check(player.find_children("*", "Camera3D", true, false).size() == 1, "the player has one gameplay camera")
	_check(eye.is_position_in_frustum(right.to_global(Vector3.FORWARD * 0.09)) and
		eye.is_position_in_frustum(left.to_global(Vector3.FORWARD * 0.09)), "both modeled gloves fit in the camera")
	_check(eye.is_position_in_frustum(blade.to_global(tip)), "the blade tip and hilt are framed at rest")

	player.touch_input = Vector2(0.0, -0.09)
	await create_timer(0.18).timeout
	_check(player.position.distance_to(start) < 0.04, "analog drift stays neutral")
	player.touch_input = Vector2(0.0, -1.0)
	await create_timer(0.32).timeout
	_check(player.position.z < start.z - 0.7, "forward moves along the camera heading")
	player.touch_input = Vector2.ZERO
	await create_timer(0.23).timeout
	_check(Vector2(player.velocity.x, player.velocity.z).length() < 0.12, "release brakes promptly")
	player.set_view(PI / 2.0)
	player.touch_input = Vector2(0.0, -1.0)
	var turned_start := player.position
	await create_timer(0.23).timeout
	_check(player.position.x < turned_start.x - 0.35, "movement stays camera-relative after turning")
	player.active = false
	await physics_frame
	await physics_frame
	_check(Vector2(player.velocity.x, player.velocity.z).length() < 0.01, "a paused defender comes to a stop")

	player.active = true
	player.touch_input = Vector2.ZERO
	player.position = Vector3(0.0, 0.05, 0.0)
	player.set_view(0.0)
	var initial := -eye.global_basis.z
	player.set_sensitivity(0.5)
	player.look_delta(Vector2(120, 0))
	var low := initial.angle_to(-eye.global_basis.z)
	player.set_view(0)
	player.set_sensitivity(2.0)
	player.look_delta(Vector2(120, 0))
	_check(low > 0.10 and initial.angle_to(-eye.global_basis.z) > low * 3.8, "mouse look is immediate and uses the settings multiplier")
	player.set_view(0.0)
	player.look_delta(Vector2(120, 0), true)
	var thumb := -eye.global_basis.z
	_check(initial.angle_to(thumb) > 0.85, "right-thumb input changes the view before the next action")
	await create_timer(0.13).timeout
	_check(thumb.angle_to(-eye.global_basis.z) < .001, "a released thumb leaves the view where it stopped")
	player.set_view(0.0, 12.0)
	_check((-eye.global_basis.z).y < 0.98, "looking up cannot flip the horizon")
	player.set_view(0.0)
	stage.add_child(_wall(Vector3(0.0, 1.5, -1.1), Vector3(3.4, 3.0, 0.12)))
	player.touch_input = Vector2(0, -1)
	await create_timer(0.55).timeout
	_check(player.position.z >= -0.75 and player.position.z < -0.62, "sprinting into a thin wall stops the capsule in front of it")
	_check((player.collision_mask & 8) != 0, "the capsule also respects the moving bear collision layer")
	_check(eye.global_position.z >= -0.75 and hands.visible, "the eye stays on the playable side of solid cover")
	player.touch_input = Vector2.ZERO
	await create_timer(0.2).timeout

	player.in_night = true
	for direction in [1, -1]:
		player.touch_input = Vector2(direction,0)
		await create_timer(0.06).timeout
		player.touch_input = Vector2.ZERO
		await create_timer(0.06).timeout
		player.touch_input = Vector2(direction,0)
		await create_timer(0.08).timeout
		_check((player._impulse.x > 3.0 if direction > 0 else player._impulse.x >= 0.0), "double tap pushes off" if direction > 0 else "recovery prevents chaining the opposite dash")
		player.touch_input = Vector2.ZERO
	await create_timer(1.2).timeout
	var edge := player.position.x + 1.0
	stage.add_child(_wall(Vector3(edge, 1.5, 0), Vector3(0.12,3.0,5.0)))
	for tap in 2:
		player.touch_input = Vector2.RIGHT
		await create_timer(0.07).timeout
		player.touch_input = Vector2.ZERO
		await create_timer(0.07).timeout
	await create_timer(0.3).timeout
	_check(player.position.x < edge - 0.35 and player.position.x > edge - 0.55, "sidestepping respects a thin wall")
	player.in_night = false
	player.position = Vector3.ZERO
	await create_timer(0.55).timeout
	var rest := right.position
	player.set_alert(true)
	await create_timer(0.36).timeout
	_check(right.position.y - rest.y > 0.009, "the defender lifts the grip when a bear is present")
	player.set_finish("frost")
	player.set_powered(true)
	await create_timer(0.25).timeout
	var finish := blade.get_node("ForgedSword").material_override as ShaderMaterial
	_check(is_equal_approx(finish.get_shader_parameter("finish"), 1.0) and float(finish.get_shader_parameter("surge")) > 0.9,
		"the equipped frost finish and power mode reach the visible sword material")
	hands.set_process(false)
	var guard_before := eye.to_local(blade.to_global(tip))
	player.swing_sword(true)
	var furthest := 0.0
	var appeared := false
	for frame in 15:
		hands._update_pose(0.016)
		var current := eye.to_local(blade.to_global(tip))
		furthest = maxf(furthest, guard_before.distance_to(current))
		appeared = appeared or hands._arc.get_surface_count() > 0
	_check(furthest > 0.65, "the visible sword sweeps through the player's sightline")
	_check(appeared, "an actual blade-edge trail follows the timed swing")
	for frame in 28:
		hands._update_pose(0.016)
	_check(guard_before.distance_to(eye.to_local(blade.to_global(tip))) < 0.025 and hands._arc.get_surface_count() == 0,
		"the sword recovers into the ready pose and the trail clears")
	var pose_side := bool(hands._swing_side)
	player.swing_sword(false)
	for frame in 9:
		hands._update_pose(0.016)
	_check(bool(hands._swing_side) != pose_side and guard_before.distance_to(eye.to_local(blade.to_global(tip))) > 0.18,
		"a second swing follows the alternate cut")
	for frame in 28:
		hands._update_pose(0.016)
	player.set_powered(false)
	player.set_finish("ember")
	for frame in 24:
		hands._update_pose(0.016)
	_check(float(finish.get_shader_parameter("surge")) < 0.01 and is_equal_approx(finish.get_shader_parameter("finish"), 2.0),
		"power expires while preserving the equipped cosmetic finish")
	var sleeve_rest := left.position
	var lens := left.get_node("BeaconLens") as Node3D
	var glove := left.get_node("WatchGlove") as MeshInstance3D
	var fitted := right.get_node("SwordGrip") as MeshInstance3D
	_check(fitted.transform.is_equal_approx(blade.transform), "sword and fitted fingers share the same grip frame")
	_check(not lens.visible, "the free hand starts empty")
	player.set_carrying_lens(true)
	for frame in 24:
		hands._update_pose(0.016)
	_check(lens.visible and glove.get_blend_shape_value(0) > 0.99 and left.position.distance_to(sleeve_rest) > 0.030,
		"picking up the lens raises the off-hand and closes a fitted cradle around the cartridge")
	player.swing_sword()
	for frame in 10:
		hands._update_pose(0.016)
	player.confirm_sword_contact()
	hands._update_pose(0.032)
	_check(hands._contact_age < 0.05 and lens.visible and glove.get_blend_shape_value(0) > 0.99,
		"the wrist absorbs a landed cut while the other hand keeps hold of the mission item")
	for frame in 28:
		hands._update_pose(0.016)
	player.set_carrying_lens(false)
	for frame in 24:
		hands._update_pose(0.016)
	_check(not lens.visible and glove.get_blend_shape_value(0) < 0.20,
		"installing the lens releases the fingers and clears the carried model")
	var left_before := left.position
	player.react()
	hands._update_pose(0.14)
	_check(left.position.z < left_before.z - 0.08, "the free hand reaches during a contextual interaction")
	stage.queue_free()
	await create_timer(0.28).timeout
	quit(_failures)


func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	return body


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
