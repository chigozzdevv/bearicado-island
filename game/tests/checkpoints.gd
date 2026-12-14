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
	check_wood(game._night.field)
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)


func check_wood(field) -> void:
	var wood = field.wood
	var delivered := true
	var distinct := true
	var centres := PackedVector3Array()
	var last: Vector3 = field.FIRE+Vector3.UP*wood.HEIGHT
	for side in [1,0]:
		var station: Vector3 = field.PILES[side]
		for log_index in wood.SIZE:
			wood.choose(station)
			var point: Vector3 = wood.handle()
			distinct = distinct and not point in centres and point.distance_to(station)<1.5
			centres.append(point)
			wood.lift(field.haul)
			var prop: Node3D = field.haul.item
			delivered = delivered and prop.to_global(wood.HANDLE).is_equal_approx(point)
			delivered = delivered and wood.remaining(side)==wood.SIZE-log_index-1
			field.haul.lower(last,1.,.22)
			wood.drop()
			delivered = delivered and prop.global_position.is_equal_approx(last)
			wood.burn(6.6,field.FIRE)
			delivered = delivered and not prop.visible
	check(distinct,"Each rack allows all six handles to be collected in place")
	check(delivered,"Bundles leave the stack, reach the hearth and burn away")
	check(wood.empty() and not wood.handle().is_finite(),"Exhausted stock cannot be gathered again")
