extends SceneTree

const Profile := preload("res://outpost/profile.gd")
const Round := preload("res://raids/night/round.gd")
const Night := preload("res://raids/night/night.gd")
const Village := preload("res://outpost/outpost.tscn")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
	print(("PASS " if value else "FAIL ") + label)


func _run() -> void:
	var island = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(island)
	while island._menu.page == "loading":
		await process_frame
	if island._menu.page != "home":
		check(false, "Island loads")
		quit(1)
		return
	var outpost = island._village
	var menu = island._menu
	check(menu.page == "home", "Offline title is ready")
	island._open_orders()
	check(menu.page == "crew" and menu._live.remaining == 0, "Crew screen loads from the normal menu")
	island._adjust_crew("runners", -1)
	island._adjust_crew("gateCrew", 1)
	check(outpost._expansion.plan.gateCrew == 3 and outpost._expansion.crew_left() == 0, "Crew transfers keep exactly six assignments")
	island._watch("practice")
	check(not menu.visible and outpost._night.round.health.gate == 175 and outpost._night.round.river_crew == 2, "Practice uses the chosen assignments")
	var round := Round.new()
	var economy := {"mode": "daily", "landing": true, "plan": outpost._expansion.plan, "wave_sizes": [3], "fronts": "gate", "old_red": false}
	round.configure(economy, 0)
	round.advance(10.0)
	round.hit_post("gate", 30)
	round.crew_repair(5.0)
	check(round.health.gate > 145 and round.health.gate <= 175, "Gate crew repair damaged timbers up to the reinforced maximum")
	for kind in round._kinds:
		round.bear_down(kind)
	round.advance(10.0)
	check(round.held and round.supplies_delivered == 10 and round.landing_yield == 12, "River route and surviving runners pay at dawn")
	round.configure(economy, 0)
	round.advance(10.0)
	round.hit_post("river", 100)
	for kind in round._kinds:
		round.bear_down(kind)
	round.advance(10.0)
	check(round.held and round.landing_yield == 0, "A river breach shuts down landing income even when the village holds")

	island._open_orders()
	island._watch("hunt_local")
	var expedition: Night = outpost._night
	await physics_frame
	check(expedition.round.hunting and outpost._player.global_position.distance_to(Night.LANDING_START) < 0.5, "Hunt starts across the river in the 3D world")
	check(outpost.get_node("Winter/FrozenRiver/Channel").position.y < 0.0 and outpost.get_node("Winter/EastLanding/Den").visible,
		"Thaw exposes water and the den appears at the landing")
	var ray := PhysicsRayQueryParameters3D.create(Night.LANDING_START + Vector3.UP, Night.LANDING_START - Vector3.UP, 1)
	check(not outpost.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "Landing is grounded on the physical island")
	await _play(outpost, expedition, false)
	check(expedition.round.escort_name == "Mara" and expedition.round.escort_health < 100,
		"The pack reaches Mara when the keeper stays on the bank")
	check(not expedition.round.held and expedition.round.loss_reason == "sled" and expedition.round.sled_health == 0
		and not outpost._expansion.practice_can_claim(), "A second bear destroys the unattended cargo before a claim")
	outpost._next_session()
	expedition = outpost._night
	await _play(outpost, expedition, true)
	check(expedition.round.held and expedition.round.delivered and expedition.round.bears_stopped == 14 and expedition.convoy.lowered,
		"Moving with the sled and lowering the ramp clears all five rushes")
	check(not Profile.data().has_section("landing"), "Practice creates no claim or market payout")
	outpost._next_session()
	check(not menu.visible and outpost._night.journey=="winch" and not outpost._expansion.practice_can_claim(), "The crossing unlocks a rescue before a claim")
	# The full three-part playthrough is exercised in journey.gd. Isolate the trading economy here.
	outpost._expansion.practice_clear("river", int(outpost.Journey.record("river").cargo))
	island._open_village()
	check(menu.page == "village" and outpost._expansion.practice_can_claim(), "Earned claims open on the village map")
	if OS.has_feature("macos"):
		check(menu._column.find_child("Linkwallet", true, false) != null, "Mac can take a cleared parcel to the wallet")
	preload("res://tests/deeds.gd").confirm(outpost._expansion)
	preload("res://tests/deeds.gd").confirm(outpost._expansion)
	check(outpost._expansion.practice_owned() and outpost._expansion.practice_timber() == 12, "A verified deed opens the trade post with recovered timber")
	island._watch("river_brace")
	island._watch("river_brace")
	check(outpost._expansion.practice_timber() == 0, "Trading post installs the brace and charges once")
	island._watch("visit_landing")
	await physics_frame
	check(outpost._night.visiting and outpost.get_node("Winter/EastLanding/TradeStation").visible, "The claimed post can be visited in the 3D world")
	outpost._interact()
	await process_frame
	check(menu.page == "village" and menu.visible, "Interacting at the physical counter opens the shop")
	island._watch("practice")
	check(outpost._night.round.max_health.river == 130, "The purchased brace strengthens the river in the next practice defense")
	outpost._player.global_position = Vector3(-6.7, 0.07, 4.3)
	var breach_at := -1.0
	for step in 3300:
		await physics_frame
		if breach_at < 0 and not outpost._night.round.broken_posts.is_empty():
			breach_at = outpost._night.round.elapsed
		if outpost.session_finished():
			break
	check(breach_at > 0.0 and breach_at < 24.0, "A neglected gate breaches early in the opening assault")
	var defense = outpost._night.round
	check(defense.storehouse_health == 0 and defense.timber == 0,
		"The pack destroys the stockpile and interrupts repairs")
	check(outpost._night.storehouse.debris_count == 15 and outpost._night.storehouse._walls.collision_layer == 0,
		"Destroyed walls and roof become debris and release their collision")
	check(defense.loss_reason != "storehouse", "The defense has no failure condition tied to the storehouse")
	island.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)

func _play(outpost, expedition, escort: bool) -> void:
	var player = outpost._player
	for frame in 4800:
		await physics_frame
		if outpost.session_finished():
			return
		var eye: Vector3 = player.view_camera().global_position
		var nearest: Node3D
		var best := INF
		for bear: Node3D in expedition.pack.bears:
			if bear.hp <= 0:
				continue
			var at: Vector3 = bear.global_position + Vector3.UP * bear.size * 0.98
			var ray := PhysicsRayQueryParameters3D.create(eye, at, 1 | 4)
			if eye.distance_squared_to(at) < best and outpost.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				nearest = bear
				best = eye.distance_squared_to(at)
		if nearest:
			var aim: Vector3 = nearest.global_position + Vector3.UP * nearest.size * 0.98 - eye
			player.set_view(atan2(-aim.x, -aim.z), atan2(aim.y, Vector2(aim.x, aim.z).length()))
			if expedition.mag > 0:
				expedition.fire()
			else:
				expedition.reload()
		if escort and not expedition.round.delivered:
			var goal: Vector3 = expedition.convoy.sled.position + Vector3(-0.65, 0, 1.7)
			if expedition.convoy.needs_ramp():
				goal = expedition.convoy.LATCH + Vector3(0.4,0,0.91)
			var offset: Vector3 = player._head.global_basis.inverse() * (goal - player.global_position)
			player.touch_input = Vector2(offset.x, offset.z).limit_length()
			if not expedition.round.sled_freed or expedition.convoy.needs_ramp():
				outpost._interact()
			else:
				expedition.repair_held = false
		else:
			player.touch_input = Vector2.ZERO
