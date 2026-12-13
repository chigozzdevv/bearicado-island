extends SceneTree

const Village := preload("res://outpost/outpost.tscn")
const Round := preload("res://raids/night/round.gd")
const Territories := preload("res://world/territories.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	failures += int(not value)
	print(("PASS " if value else "FAIL ") + label)

func run() -> void:
	var outpost = Village.instantiate()
	root.add_child(outpost)
	outpost._winter_watch.state.held = 1
	outpost.choose_watch("parcel/ridge")
	check(not outpost.choose_watch("hunt_local"), "Pine Ridge opens after the river route has been claimed")
	outpost.choose_watch("parcel/river")
	outpost._expansion.practice_clear("river")
	preload("res://tests/deeds.gd").confirm(outpost._expansion)
	check(outpost.live_event().area == 120, "The river outpost contributes exactly 120 m²")
	outpost.choose_watch("parcel/ridge")
	check(outpost.choose_watch("hunt_local"), "A second hunt starts through the territory selector")
	outpost.begin_session()
	var defense = outpost._night
	await physics_frame
	check(outpost.get_node("Winter/PineRidge/Den").visible, "Pine Ridge has its own den and location")
	check(outpost._player.global_position.distance_to(Territories.position_of("ridge", "entry")) < 0.55, "Player arrives at the Pine Ridge trail")
	var ground := PhysicsRayQueryParameters3D.create(outpost._player.global_position + Vector3.UP, outpost._player.global_position - Vector3.UP * 1.5, 1)
	check(not outpost.get_world_3d().direct_space_state.intersect_ray(ground).is_empty(), "Trail has ground collision")
	for frame in 4400:
		await physics_frame
		if outpost.session_finished():
			break
		var player = outpost._player
		var eye: Vector3 = player.view_camera().global_position
		var target: Node3D
		var best := INF
		for bear: Node3D in defense.pack.bears:
			if bear.hp <= 0:
				continue
			var at: Vector3 = bear.global_position + Vector3.UP * 0.94 * bear.size
			var ray := PhysicsRayQueryParameters3D.create(eye, at, 1 | 4)
			var visible: bool = outpost.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if visible and eye.distance_squared_to(at) < best:
				best = eye.distance_squared_to(at)
				target = bear
		if defense.round.phase == "objective": break
		if target:
			var aim: Vector3 = target.global_position + Vector3.UP * 0.94 * target.size - eye
			player.set_view(atan2(-aim.x, -aim.z), atan2(aim.y, Vector2(aim.x, aim.z).length()), true)
			if defense.mag > 0: defense.fire()
			else: defense.reload()
	check(not defense.round.held and not outpost._expansion.practice_can_claim("ridge"),
		"Combat without lighting the trail cannot claim Pine Ridge")
	outpost._expansion.practice_clear("ridge")
	check(preload("res://tests/deeds.gd").confirm(outpost._expansion,"ridge") == OK, "Fixture records the second territory")
	check(outpost.live_event().area == 316, "Two held plots contribute their combined mapped area")
	var round := Round.new()
	round.configure(outpost._expansion.defense(outpost._expansion.plan, false), 6)
	check(round.bears_left == 5, "Owning both parcels adds two animals to a three-bear wave")
	outpost.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
