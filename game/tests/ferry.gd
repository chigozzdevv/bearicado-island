extends SceneTree
## Physically walk the ferry chapter with the normal controller and context button.
const Harbor := preload("res://story/harbor.gd")
var game
var player
var mission
var raid
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAILED ", what)
	else:
		print("PASS ", what)

func walk(to: Vector3, reach: float, routed := false) -> bool:
	for i in 480:
		var offset: Vector3 = to - player.global_position
		if Vector2(offset.x, offset.z).length() < reach:
			player.touch_input = Vector2.ZERO
			return true
		if routed:
			var guide: Vector2 = game._navigation.next_point
			var turn := guide - Vector2(player.global_position.x, player.global_position.z)
			if turn.length() > 0.4:
				offset = Vector3(turn.x, 0, turn.y)
		player.set_view(atan2(-offset.x, -offset.z), -0.1)
		player.touch_input = Vector2(0,-0.87)
		await physics_frame
	player.touch_input = Vector2.ZERO
	printerr("Walk stopped at ",player.global_position," en route to ", to)
	return false

func use() -> void:
	game._hud._action.button_down.emit()

func run() -> void:
	game = load("res://outpost/outpost.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.open_raid({"mode":"training","encounter":"gate_and_river","mission":"night_ferry"})
	game.begin_session()
	player = game._player
	raid = game._director
	mission = game._mission
	check(raid.night_ferry and mission.stage == "salvage", "Start opens the authored chapter")
	game._interact()
	check(mission.stage == "salvage", "Lens cannot be taken remotely")
	var time: float = mission.tide
	game.set_map_open(true)
	for i in 8: await physics_frame
	check(mission.tide == time, "Pause freezes the tide")
	game.set_map_open(false)
	check(await walk(Harbor.SLED, 1.85), "Walk from spawn to wrecked sled")
	use()
	check(mission.stage == "carry" and not mission.harbor._sled_lens.visible, "Take the glass from the sled")
	check(await walk(Harbor.BEACON, 1.65), "Carry the lens over the southern snow path")
	use()
	check(mission.stage == "inbound" and mission.harbor._lamp.visible, "Light the physical beacon")
	var offshore: Vector3 = mission.harbor._ship.position
	for i in 360:
		await physics_frame
	check(mission.harbor._ship.position.distance_to(offshore) > 4.0, "Kestrel sails in under the working light")
	# Scout from the fixture, keeping an actual path between bell and bear.
	for i in 3900:
		if raid.target_post == "pier" and (raid.phase == "charge" or game._bear.windup > 0): break
		await physics_frame
	check(raid.target_post == "pier" and (raid.phase == "charge" or game._bear.windup > 0), "Second bear threatens the harbor")
	use()
	check(raid.phase == "stagger" and mission.cargo == 3, "A timed bell saves all three cases")
	for i in 720:
		if mission.stage == "moor": break
		await physics_frame
	check(mission.stage == "moor" and not game._finished, "Ferry waits for the defender to take the line")
	check(await walk(Harbor.MOOR,1.38,true), "Follow the radar around the fog bell and down the gangway")
	use()
	check(mission.stage == "secured" and mission.harbor._towline.visible, "Fasten the bow line at the dock")
	for i in 190: await physics_frame
	check(game._finished and game._hud._outcome.text == "The ferry made it" and int(game._save.get_value("story","night_ferry",0)) == 3, "Deliver the medicine and record the best cargo")
	game.begin_session()
	mission = game._mission
	raid = game._director
	check(mission.stage == "salvage" and mission.harbor._sled_lens.visible and not mission.harbor._lamp.visible and not mission.harbor._towline.visible, "Replay restores cargo, lens, light and line")
	game.set_physics_process(false)
	game._player.set_physics_process(false)
	player.global_position = Harbor.BEACON + Vector3.LEFT * 1.9
	for i in 2900:
		game._physics_process(1.0/60)
	check(raid.phase == "dark_pier" and not game._finished, "Surviving the first raid alone cannot complete the story")
	mission.tide = 0.1
	game._physics_process(0.2)
	check(game._finished and mission.expired and game._hud._outcome.text == "The tide ran out", "Missing the tide turns the ferry back")
	game.begin_session()
	raid = game._director
	mission = game._mission
	player.global_position = Harbor.SLED + Vector3.RIGHT * 1.85
	game._interact()
	player.global_position = Harbor.BEACON + Vector3.FORWARD * 1.6
	game._interact()
	player.global_position = Vector3(-10.0,0.05,-3.5)
	for i in 3400:
		game._physics_process(1.0/60)
		if mission.stage == "moor": break
	check(mission.stage == "moor" and mission.cargo == 2 and not mission.harbor._cases[2].visible, "An undefended pier loses one physical case and the remaining cargo can still land")
	game.leave_session()
	game.open_raid({"mode":"historical","encounter":"gate","mission":"night_ferry"})
	check(game._mission == null and game._director.waves.size() == 3, "Recorded raids keep their existing rules and physical map")
	game.queue_free()
	await create_timer(0.35).timeout
	quit(1 if failures else 0)
