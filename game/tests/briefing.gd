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
	while app._menu.page=="loading": await process_frame
	var game=app._village
	var paper=app._brief
	app._menu._continue_story()
	var first: Dictionary = app.current_raid()
	for frame in 70: await physics_frame
	check(paper.visible and game._map_open and not game._player.active and not game.preparation.active,"First Play pauses the island until Proceed")
	check(paper._body.visible_characters>0 and paper._body.visible_characters<paper.message.length() and "SOL" in paper.message and "Mara" in paper.message,"The scroll writes the market rule and first rescue")
	check(not Profile.data().has_section_key("briefing","route_river"),"Reading alone never consumes a briefing")
	paper._go.pressed.emit()
	check(not paper.visible and game._player.active and game.preparation.remaining==60 and game.preparation.active,"Proceed starts with a full minute")
	check(not paper.present(first),"Returning does not repeat the introduction")
	var ridge := {"island":true,"gather":true,"territory":"ridge","journey":"lamps"}
	check(paper.present(ridge) and "Tova" in paper.message,"A newly unlocked route explains the next rescue")
	paper.hide()
	check(not paper.present({"island":true,"gather":false,"territory":"ridge","journey":"last"}),"No interruption between connected sections")
	for site in ["pass","harbour","pine","cove","flats","wharf"]:
		check(paper.present({"island":true,"gather":true,"route":site,"relief":site}) and not paper._title.text.is_empty(),site+" has a mission briefing")
		paper.hide()
	check(not paper.present({"island":true,"gather":true}),"Routine nights go straight to the yard")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
