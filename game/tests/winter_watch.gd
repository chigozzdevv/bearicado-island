extends SceneTree

const Village := preload("res://outpost/outpost.tscn")
const Watch := preload("res://outpost/winter_watch.gd")
const Round := preload("res://raids/night/round.gd")
const Pack := preload("res://raids/night/pack/pack.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	failures += int(not ok)
	print(("PASS " if ok else "FAIL ") + description)

func _button(container: Node, title: String) -> Button:
	for node in container.find_children("*", "Button", true, false):
		if node.accessibility_name == title:
			return node
	return null

func run() -> void:
	var entry = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(entry)
	while entry._menu.page == "loading":
		await process_frame
	if not is_instance_valid(entry._village):
		check(false, "Village loads")
		quit(1)
		return
	var menu = entry._menu
	var outpost = entry._village
	var play := _button(menu._column, "Play")
	check(play != null and _button(menu._column, "Winter defense") == null and _button(menu._column, "Village") == null,
		"The title presents one game")
	for id in ["river","ridge"]: preload("res://tests/deeds.gd").confirm(outpost._expansion,id)
	play.pressed.emit()
	check(outpost.preparation.active and not menu.visible, "Play opens the village")
	outpost.preparation.remaining=0.01
	for frame in 106: await physics_frame
	check(outpost._night.round.wave_number==1 and outpost.current_raid().mode=="winter","The watch starts when time runs out")
	var night = outpost._night
	night.round.advance(10.1)
	night.round.hit_post("storehouse", 120)
	check(night.round.phase == "rush" and not outpost.session_finished() and night.round.timber == 0,
		"An empty storehouse removes repairs and the fight continues")
	check(night.storehouse.debris_count == 15, "All damaged storehouse components fell")
	night.round.crew_breached("gate")
	var injured: String = night.round.wounded[0]
	check(night.round.roster[injured] == 1 and night.round.lost.is_empty(), "A post assault injures an assigned crew member by name")
	night.round.crew_breached("gate")
	check(night.round.wounded.size() == 1, "A post cannot repeatedly injure the crew on the same attack")
	for _beat in 40:
		if outpost.session_finished():
			break
		if night.round.phase in ["rush", "peak"]:
			var active: Dictionary = night.round._alive.duplicate()
			for kind: String in active:
				for _bear in int(active[kind]):
					night.round.bear_down(kind)
		night.round.advance(10.0)
	check(outpost.session_finished() and night.round.held, "Clearing the waves still wins after losing the storehouse")
	var saved := Watch.new()
	check(saved.state.night == 2 and saved.state.held == 1 and saved.state.roster[injured] == 1,
		"Winter progress and named injuries are written to the shared profile")
	outpost._next_session()
	check(outpost.preparation.active and outpost.current_raid().winter_night==2,"Dawn returns to the next day")
	entry._pause()
	_button(menu._column,"Island map").pressed.emit()
	check(menu.page == "village" and menu._village_map != null, "Pause opens the island view")
	check(menu._village_map.feet == outpost._player.global_position, "The overhead map shows the player position")
	menu._village_map.chosen.emit("ridge")
	check(outpost._expansion.selected == "ridge", "Pine Ridge is selectable on the map")
	menu._back()
	_button(menu._column, "Resume").pressed.emit()
	check(outpost._player.view_camera().current and outpost._player.visible, "Returning from the map restores the player view")
	entry._leave()
	check(_button(menu._column, "Continue") != null and menu._live.winter_night == 2, "Continue uses the same night")

	var attacks: Dictionary = Pack.BARRIER_ATTACKS
	check(int(attacks.cub.force) < int(attacks.grizzly.force) and int(attacks.grizzly.force) < int(attacks.old_red.force),
		"Wood impact rises from cub to Grizzly to Old Red")
	check(float(attacks.cub.windup) < float(attacks.grizzly.windup) and float(attacks.grizzly.windup) < float(attacks.old_red.windup),
		"Larger bears have a longer windup before stronger charges")
	var roster := {}
	for member: String in Watch.VILLAGERS:
		roster[member] = 2
	roster.Iven = 1
	saved.state.roster = roster
	var short_crew := saved.assignments({"gateCrew": 6, "riverCrew": 0, "runners": 0})
	check(short_crew.gate == ["Iven"], "Crew assignment handles the last survivor")
	var round := Round.new()
	round.configure({"roster": roster, "crew_members": short_crew, "wave_sizes": [1]}, 2)
	round.advance(10.0)
	round.crew_breached("gate")
	check(round.loss_reason == "village" and round.lost == ["Iven"], "A village falls when its last villager is lost")
	entry.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
