extends SceneTree
## Exercise handoffs, persisted choices, both epilogues and the normal evidence delivery route.
const Profile := preload("res://outpost/profile.gd")
const Campaign := preload("res://story/campaign.gd")
var game
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAILED ",description)
	else:
		print("PASS ",description)

func settle() -> void:
	for frame in 4: await physics_frame

func advance_stage(id: String, result: Dictionary, next: String) -> void:
	check(game._campaign.id == id, "Current chapter " + id)
	game._campaign.active_chapter.completed.emit(result)
	await settle()
	check(game._campaign.id == next and Campaign.saved_chapter() == next, "Save and enter " + next)

func reach(goal: Vector3, tolerance := 1.9) -> bool:
	var player = game._player
	for frame in 1250:
		var feet := Vector2(player.position.x,player.position.z)
		if feet.distance_to(Vector2(goal.x,goal.z)) < tolerance:
			player.touch_input = Vector2.ZERO
			return true
		var aim: Vector2 = game._navigation.next_point - feet
		if aim.length() < 0.28: aim = Vector2(goal.x,goal.z) - feet
		player.set_view(atan2(-aim.x,-aim.y),-0.05)
		player.touch_input = Vector2(0,-0.96)
		await physics_frame
	player.touch_input = Vector2.ZERO
	printerr("Route ended at ",player.position," goal ",goal)
	return false

func act_here() -> void:
	game._hud._action.button_down.emit()
	await settle()

func run_ending(broadcast: bool) -> void:
	var chapter = game._campaign.active_chapter
	check(chapter._public == broadcast and chapter._roll == broadcast, "Earlier witnesses and evidence define the meeting")
	check(await reach(chapter.destination()),"Walk from the moorings to the dispatch")
	await act_here()
	check(chapter.stage == "clinic" and not chapter._box.visible,"Carry the clinic case in first person")
	check(await reach(chapter.destination()), "Take the case through the village to Mara")
	await act_here()
	check(chapter.stage == "meet" and chapter._light.light_energy > 0,"Deliver the case and open the clinic")
	check(await reach(chapter.destination()),"Walk to Runa and Iven")
	await act_here()
	check(chapter.stage == "listen" and (not broadcast or chapter._exhibit.visible),"Witness the testimony and present available records")
	await act_here()
	check(game._hud._options.size() == 2,"Both final choices reach the HUD")
	game._choose_story(1 if broadcast else 0)
	for frame in 335: await physics_frame
	var ending := "Two names on the watch" if broadcast else "The keeper returns"
	check(game._finished and game._hud._results.visible and game._hud._outcome.text == ending,"Ending displayed: "+ending)
	check(Campaign.saved_chapter().is_empty() and Profile.data().get_value("campaign","ending","") == ending,"Completed checkpoint records the ending")

func run() -> void:
	game = load("res://outpost/outpost.tscn").instantiate()
	root.add_child(game)
	await settle()
	game._practice = {"encounter":"gate_and_river","mode":"training","mission":"second_light"}
	game._open(game._practice)
	game.begin_session()
	await settle()
	await advance_stage("signal",{"disclosure":"broadcast"},"crossing")
	check(game._campaign.active_chapter.public_call,"Open transmission recruits a brake tender")
	await advance_stage("crossing",{"token":"brass_shoe_tag","rig":"backstay"},"provisions")
	await advance_stage("provisions",{"tide_bonus":16,"cargo_guard":0,"loadout":"lamp_oil","supplies":2},"pilot")
	game.leave_session()
	game.begin_session()
	await settle()
	check(game._campaign.id == "pilot" and game._campaign.get_child_count() == 4,"Continue restores the three earlier sites and the pilot launch")
	check(not game._player.at_helm and game._campaign.active_chapter.stage=="pier","Reloading at the pier restores the walking controls")
	await advance_stage("pilot",{"lights":2,"watch_roll":true,"early_return":false},"ferry")
	check(game._mission.tide > 125.0 and not game._guarded_case,"Oil extends the ferry tide")
	game._on_impact("pier",25,0)
	check(game._mission.cargo == 2,"Unprotected cargo can be lost")
	game._on_finished(true)
	await settle()
	check(game._campaign.id=="hearing" and not game._finished,"A landed ferry continues to the hearing")
	game.leave_session()
	game.begin_session()
	await settle()
	check(game._campaign.id=="hearing" and game._mission.cargo==2,"Resume restores the moored ferry and surviving cases")
	await run_ending(true)
	check(Profile.timber()==14,"Two landed cases award the ending once")
	var record := {"signal":{"disclosure":"private"},"crossing":{"rig":"freight"},"provisions":{"loadout":"cargo_sling","cargo_guard":1,"supplies":1},"pilot":{"lights":2,"watch_roll":false,"early_return":true}}
	Profile.data().set_value("campaign","chapter","ferry")
	Profile.data().set_value("campaign","history",record)
	game.begin_session()
	await settle()
	check(game._mission.tide > 124 and game._guarded_case,"Early return buys time and the reserved sling arms")
	game._on_impact("pier",25,0)
	check(game._mission.cargo == 3 and not game._guarded_case,"The sling saves a physical case on impact")
	game._on_finished(true)
	await settle()
	await run_ending(false)
	check(Profile.timber()==30,"A separate completed voyage awards its cargo once")
	check(Campaign.patrol_unlocked() and game._hud._replay.text == "Take the relief watch","The first story unlocks the next watch at the results screen")
	game._hud._replay.pressed.emit()
	await settle()
	check(game._campaign.id == "patrol" and game._campaign.active_chapter.serial == 0,"Results launches the first relief order")
	game._campaign.active_chapter.completed.emit({"ending":"Through the low water","patient":"Nils","patients":1,"deliveries":2})
	await settle()
	check(game._hud._outcome.text == "Through the low water" and Profile.timber()==34,"The relief order pays for two deliveries")
	check(Profile.data().get_value("patrol","completed",0)==1 and Profile.data().get_value("campaign","ending","")=="The keeper returns","Patrol progress is separate from the campaign ending")
	game._hud._replay.pressed.emit()
	await settle()
	check(game._campaign.active_chapter.serial==1 and game._campaign.active_chapter.loadout==1,"Next patrol selects a different manifest")
	game.leave_session()
	check(game.open_patrol(),"Relief patrol is accessible again from the main menu")
	game.begin_session()
	await settle()
	check(game._campaign.active_chapter.serial==1,"Leaving unfinished keeps the same order available")
	game.queue_free()
	await create_timer(0.35).timeout
	quit(1 if failures else 0)
