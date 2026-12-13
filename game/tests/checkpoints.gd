extends SceneTree
## Stage existing profile checkpoints and exercise loss, retry, pause and claim navigation.
const Intro := preload("res://outpost/island.tscn")
const Journey := preload("res://raids/trail/journey.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func run() -> void:
	Journey.remember("river", {"leg":1, "cargo":6, "kills":18})
	var app = Intro.instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 45000
	while app._menu.page == "loading" and Time.get_ticks_msec() < deadline:
		await process_frame
	if app._menu.page != "home":
		quit(1)
		return
	var game = app._village
	var menu = app._menu
	menu._continue_story()
	check(game._night.journey=="winch" and not game.preparation.active,"A saved checkpoint opens the rescue")
	await physics_frame
	var field = game._night.field
	field._elapsed = 95.97
	app._pause()
	for i in 10: await physics_frame
	check(field._elapsed < 96.0 and not game.session_finished(),"Pause protects the rescue line")
	app._resume()
	for i in 5: await physics_frame
	check(game.session_finished() and game._night.round.loss_reason == "rescue", "Letting the rope break ends the rescue")
	check(Journey.index("river") == 1 and not game._expansion.practice_can_claim("river"),"Failure keeps progress and withholds the claim")
	game._hud._replay.pressed.emit()
	await physics_frame
	check(game._night.journey == "winch" and game._night.field._elapsed < 1.0 and game.current_raid().cargo == 6, "Retry restores the same cargo and resets the rope")
	app._leave()
	Journey.remember("river", {"leg":2, "cargo":6, "rescued":true})
	app._watch("hunt_local")
	check(game._night.round.max_health.gate >= 30 and game.current_raid().gate_brace == 30, "A breach leaves half the reinforcement")
	app._leave()
	Journey.remember("river", {})
	game._expansion.practice_clear("river", 6)
	app._open_village()
	check(menu.page == "village" and game._expansion.practice_can_claim("river"),"A pending claim opens directly on the map")
	check(not menu._column.find_child("Claimlocally",true,false), "Local claiming is absent")
	preload("res://tests/deeds.gd").confirm(game._expansion)
	var balance: int = game._expansion.practice_timber()
	preload("res://tests/deeds.gd").confirm(game._expansion)
	check(game._expansion.practice_timber() == balance and balance == 6,"Claiming twice cannot duplicate timber")
	Journey.remember("river", {"leg":1})
	check(game.Cycle.next_land(game._expansion) == "ridge", "An unfinished replay cannot block progress")
	Journey.remember("ridge", {"leg":2})
	app._watch("parcel/ridge")
	app._watch("hunt_local")
	await physics_frame
	game._night.field.lamps[0].fuel = 0.0001
	for i in 4: await physics_frame
	check(game._night.round.loss_reason == "fire" and not game._expansion.practice_can_claim("ridge"), "Losing the fire blocks the ridge claim")
	game._hud._replay.pressed.emit()
	await physics_frame
	check(game._night.journey == "last" and game._night.field.lamps[0].fuel > 0.90, "Retry rekindles the fire")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)

