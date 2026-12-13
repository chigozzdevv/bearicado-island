extends SceneTree
## End-to-end check of the authored level, HUD, controls, and encounter rules.
## Run with Godot headless using: --script res://tests/smoke.gd -- --touch

var failures := 0


class FixtureBridge extends Node:
	signal callout_updated(payload: String)
	signal defense_sealed(payload: String)

	var snapshot: Dictionary = {}
	var last_seal: Dictionary = {}

	func refreshCallout() -> void:
		callout_updated.emit(JSON.stringify(snapshot))

	func sealDefense(raw: String) -> void:
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			last_seal = parsed
			defense_sealed.emit(JSON.stringify({"success": true, "seal": parsed}))


func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	run.call_deferred()

func check(value: bool, what: String) -> void:
	if not value:
		printerr("FAILED: ", what)
		failures += 1
	else:
		print("PASS: ", what)

func run() -> void:
	var native := FixtureBridge.new()
	var deadline := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 300) + "Z"
	native.snapshot = {
		"feed": "fresh",
		"price": {"usd": 58.2, "source": "CoinGecko"},
		"callout": {"id": "sol-1796083200000", "state": "warning", "sealDeadline": deadline, "thresholdUsd": 55.95},
	}
	root.add_child(native)
	Engine.register_singleton("Bearricade", native)
	var arena: Node3D = load("res://outpost/outpost.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	await physics_frame
	var raid = arena._director
	check(arena.live_event().action == "Seal crew order", "Fresh live warning exposes the wallet action in the menu")
	arena.choose_live_post("river")
	arena.activate_live_event()
	await process_frame
	await process_frame
	check(native.last_seal.get("plan",{}).get("riverCrew") == 1, "Wallet request includes the chosen river crew")
	native.snapshot.callout.state = "raid"
	native.snapshot.callout.raid = {"mode":"live","encounter":"gate"}
	native.refreshCallout()
	await process_frame
	await process_frame
	check(arena.activate_live_event() and arena._director.crew_post == "river", "Resolved live event opens with its sealed crew plan")
	arena.begin_session()
	check(not arena.open_raid({"encounter":"gate"}) and not arena._director.assign("gate"), "An active signed raid can't be overwritten or shuffled")
	arena.leave_session()
	arena.open_raid({"mode":"training","encounter":"gate_and_river","mission":"night_ferry"})
	arena.begin_session()
	var player = arena._player
	player.global_position.y = -8.0
	await physics_frame
	await physics_frame
	check(player.global_position.y > -1, "Falling below the island returns the defender to the watch")
	var hud = arena._hud
	var pad = hud._touch_pad
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = pad._home() + Vector2(31,0)
	touch.pressed = true
	pad._input(touch)
	check(player.touch_input.x > 0.4,"Left thumb starts movement immediately")
	var look := InputEventScreenTouch.new()
	look.index = 3
	look.position = Vector2(pad.size.x*0.68,pad.size.y*0.50)
	look.pressed = true
	pad._input(look)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = look.position + Vector2(42,-3)
	drag.relative = Vector2(42,-3)
	pad._input(drag)
	check(pad._look_index == 3 and player.touch_input.x > 0.4,"Right-thumb look works while movement is held")
	var attack := InputEventScreenTouch.new()
	attack.index = 4
	attack.position = hud._sword.get_global_rect().get_center()
	attack.pressed = true
	pad._input(attack)
	check(arena._recovery > 0 and pad._look_index == 3 and pad._move_index == 2,"Third touch strikes without stealing move or look")
	touch.pressed = false
	pad._input(touch)
	check(player.touch_input == Vector2.ZERO,"Movement stick resets on release")
	arena.set_map_open(true)
	check(not player.active and pad._look_index == -1,"Menu releases touch ownership")
	arena.set_map_open(false)
	arena._save.set_value("outpost","gate_reinforced",true)
	arena.begin_session()
	check(arena._director.gate_reinforced,"Purchased gate upgrade applies in practice")
	arena.leave_session()
	arena.open_raid({"mode":"historical","encounter":"gate","plan":{"gateCrew":1}})
	arena.begin_session()
	check(not arena._director.gate_reinforced, "Practice upgrade stays out of recorded events")
	arena.queue_free()
	Engine.unregister_singleton("Bearricade")
	native.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
