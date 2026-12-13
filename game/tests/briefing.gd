extends SceneTree
const Profile := preload("res://outpost/profile.gd")
const Island := preload("res://outpost/island.tscn")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1

func run() -> void:
	var app := Island.instantiate()
	app.briefings = true
	root.add_child(app)
	check(not is_quit_on_go_back(),"Back leaves navigation to the island")
	while app._menu.page=="loading": await process_frame
	var game=app._village
	var paper=app._brief
	app._menu._continue_story()
	var first: Dictionary = app.current_raid()
	for frame in 70: await physics_frame
	check(paper.visible and game._map_open and not game._player.active and not game.preparation.active,"First Play pauses the island until Proceed")
	check(paper._body.visible_characters>0 and paper._body.visible_characters<paper.message.length() and "SOL" in paper.message and "Mara" in paper.message,"The scroll writes the market rule and first rescue")
	check(not Profile.data().has_section_key("briefing","route_river"),"Reading alone never consumes a briefing")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(app._menu.visible and app._menu.page=="home" and not paper.visible,"Android Back closes the scroll without losing progress")
	app._menu._continue_story()
	check(paper.visible,"The scroll returns after leaving without starting")
	paper._go.pressed.emit()
	check(not paper.visible and game._player.active and game.preparation.remaining==60 and game.preparation.active,"Proceed starts with a full minute")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game._map_open and app._menu.page=="pause","Android Back pauses the active watch")
	app._menu.show_page("settings")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(app._menu.page=="pause","Settings returns to the paused game menu")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not game._map_open and game._player.active,"Back resumes the paused watch")
	check(not paper.present(first),"Returning does not repeat the introduction")
	var ridge := {"island":true,"gather":true,"territory":"ridge","journey":"lamps","landing":true}
	check(paper.present(ridge) and "Tova" in paper.message,"A newly unlocked route explains the next rescue")
	check("Timber delivered" in paper._task.text, "The second briefing accounts for the previous rescue")
	paper.hide()
	check(not paper.present({"island":true,"gather":false,"territory":"ridge","journey":"last"}),"No interruption between connected sections")
	for site in ["pass","harbour","pine","cove","flats","wharf"]:
		check(paper.present({"island":true,"gather":true,"route":site,"relief":site,"landing":true,"ridge":true}) and not paper._title.text.is_empty(),site+" has a mission briefing")
		check("Supplies delivered" in paper._task.text, "Both routes remove the two pickups")
		paper.hide()
	check(not paper.present({"island":true,"gather":true}),"Routine nights go straight to the yard")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
