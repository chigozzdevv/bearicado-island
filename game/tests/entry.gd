extends SceneTree
## End-to-end entry, menu routing, and shared game/shop profile.

const Profile := preload("res://outpost/profile.gd")
var failures := 0


class TestHost extends Node:
	signal callout_updated(payload: String)
	signal defense_sealed(payload: String)
	var submitted: Dictionary = {}

	func refreshCallout() -> void:
		pass

	func sealDefense(raw: String) -> void:
		submitted = JSON.parse_string(raw)
		defense_sealed.emit(JSON.stringify({"success":true,"seal":submitted}))


func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		printerr("FAILED: ", description)


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)


func choose(menu: CanvasLayer, label: String) -> void:
	for node in menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and not button.disabled and (button.accessibility_name == label or button.text == label):
			button.pressed.emit()
			return
	check(false, "Menu button available: " + label)


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	var host := TestHost.new()
	root.add_child(host)
	Engine.register_singleton("Bearricade", host)
	var entry = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(entry)
	var menu = entry._menu
	check(menu.visible and menu.page == "loading" and entry._village == null, "Native loading opens before the world is ready")
	var deadline := Time.get_ticks_msec() + 45000
	while menu.page == "loading" and Time.get_ticks_msec() < deadline:
		await process_frame
	if menu.page != "home":
		check(false, "Village assets load into the main menu")
		quit(1)
		return
	var game = entry._village
	check(game._map_open and not game._player.active, "The loaded arena stays frozen under Start game")
	choose(menu, "Settings")
	var sensitivity: Slider = menu._column.find_child("Sensitivity", true, false)
	sensitivity.value = 1.25
	var volume: Slider = menu._column.find_child("Volume", true, false)
	volume.value = 0.0
	check(is_equal_approx(Profile.sensitivity(), 1.25) and AudioServer.is_bus_mute(0), "Settings update actual sensitivity and master mute")
	volume.value = 0.75
	check(not AudioServer.is_bus_mute(0), "Moving the volume slider restores audio")
	press(KEY_ESCAPE)
	choose(menu, "Shop")
	check(is_instance_valid(menu._preview) and Profile.finish() == "steel", "Shop previews the same model used by the defender")
	choose(menu, "Frost blade")
	check(Profile.equip("frost") == ERR_UNAVAILABLE and Profile.timber() == 0 and Profile.finish() == "steel", "Unfunded purchases preserve timber and equipment")
	Profile.data().set_value("outpost","timber",20)
	menu.show_page("shop")
	choose(menu, "Buy and equip")
	check(Profile.owned("frost") and Profile.finish() == "frost" and Profile.timber() == 12, "Earned timber buys and equips the selected finish")
	choose(menu, "Steel blade")
	choose(menu, "Equip")
	choose(menu, "Frost blade")
	choose(menu, "Equip")
	check(Profile.finish() == "frost" and Profile.timber() == 12, "Owned finishes can be re-equipped without another debit")
	choose(menu, "Gate brace")
	choose(menu, "Reinforce gate")
	check(Profile.timber() == 6 and Profile.data().get_value("outpost", "gate_reinforced", false), "Gate improvement spends the existing shared timber balance")
	press(KEY_ESCAPE)
	choose(menu, "Credits")
	check(menu.page == "credits","Asset credits remain accessible")
	press(KEY_ESCAPE)
	await process_frame
	var start_button: Button = menu._column.find_child("Startgame", true, false)
	var where := start_button.get_global_rect().get_center()
	for down in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.position = where
		pointer.pressed = down
		root.push_input(pointer, true)
	await physics_frame
	check(not menu.visible and game._player.active and game._night.round.phase=="build", "Start game opens the first-person night")
	press(KEY_ESCAPE)
	check(menu.page == "pause" and menu.visible and game._map_open and not game._player.active, "Escape opens the playable pause menu")
	var elapsed: float = game._night.round.elapsed
	for frame in 6:
		await physics_frame
	check(is_equal_approx(game._night.round.elapsed, elapsed), "A paused watch does not spend raid time")
	choose(menu, "Settings")
	press(KEY_ESCAPE)
	choose(menu, "Resume")
	check(not menu.visible and game._player.active, "Settings returns to the paused watch, then Resume restores control")
	press(KEY_ESCAPE)
	choose(menu, "Restart")
	choose(menu, "Restart")
	check(not menu.visible and game._night.round.phase=="build" and game._night.round.wave_number==1, "Restart opens a fresh first wave")
	press(KEY_ESCAPE)
	choose(menu, "Main menu")
	choose(menu, "Main menu")
	check(menu.visible and menu.page == "home" and game._map_open, "Leaving through the pause menu returns to the title screen")
	check(game._director.phase == "prep" and game.visible and entry._overlook.current and not game._player.visible, "Leaving restores an idle village behind the menu")
	check(not entry.open_raid({"encounter":"missing"}), "Invalid host raids are rejected")
	var seal_deadline := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 300) + "Z"
	host.callout_updated.emit(JSON.stringify({"feed":"fresh","callout":{"id":"menu-test","state":"warning","sealDeadline":seal_deadline,"thresholdUsd":55.0}}))
	await process_frame
	await process_frame
	entry._process(1.0)
	choose(menu, "Live event")
	choose(menu, "Frozen river")
	choose(menu, "Seal crew order")
	await process_frame
	await process_frame
	check(host.submitted.get("plan",{}).get("riverCrew") == 1, "The live submenu sends a deliberately selected river order through the native bridge")
	press(KEY_ESCAPE)
	var incoming := {"encounter":"gate", "mode":"historical", "id":"test_replay", "label":"Recorded watch"}
	check(entry.open_raid(incoming) and entry.current_raid().get("id") == "test_replay" and not menu.visible, "An approved host replay starts from the home menu after abandoning practice")
	game._director._end(true)
	check(game._hud._results.visible, "A completed watch opens results")
	game._hud.retry_pressed.emit()
	check(not game._hud._results.visible and game._director.phase == "waiting" and not game.session_finished(), "Play again starts a fresh replay from the result screen")
	game._director._end(true)
	game._hud.menu_pressed.emit()
	check(menu.visible and menu.page == "home" and game._director.phase == "prep", "Returning from results opens the main menu ready for another watch")
	Engine.unregister_singleton("Bearricade")
	host.queue_free()
	entry.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
