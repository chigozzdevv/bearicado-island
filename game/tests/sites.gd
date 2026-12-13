extends "res://tests/journey.gd"
## Runs the actual play action and frame loop on each parcel. Only the
## incoming proof is a fixture. Movement, reach and attacks use game input.
const Deeds := preload("res://tests/deeds.gd")
const ORDER := ["river","ridge","harbour","pass","pine","cove","flats","wharf"]

func run():
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	app=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	game=app._village
	menu=app._menu
	var returning := "--revisit" in OS.get_cmdline_user_args()
	for i in range(0 if returning else 2,ORDER.size()):
		var id: String = ORDER[i]
		var land=game._expansion
		var winter=game._winter_watch
		check(land.restore(Deeds.profile(ORDER if returning else ORDER.slice(0,i))),"Restored supply routes before "+id)
		winter.state.season = maxi(1,i-2)
		winter.state.night = 3 if i==2 else (5 if i==3 else 4)
		if returning:
			# In years six to nine the third night cycles through every settlement.
			winter.state.season = 6+maxi(0,i-4)
			winter.state.night = [13,11,6,8,3,3,3,3][i]
		if "--only" in OS.get_cmdline_user_args() and not id in OS.get_cmdline_user_args(): continue
		game._expansion.quote={}
		if "--storm" in OS.get_cmdline_user_args():
			game._expansion.quote={"price":46,"high":51,"low":45,"at":int(Time.get_unix_time_from_system())}
		app._watch("play")
		if not game.preparation.active:
			check(false,"Play enters the yard for "+id)
			break
		await gather("timber",Vector3(-5.70,0,5.4))
		await gather("stock",Vector3(4.55,0,-0.25))
		if "--bell" in OS.get_cmdline_user_args():
			await gather("bell",Vector3(7.1,0,3.45))
			for frame in 114: await physics_frame
		else:
			await hike(id)
		var night=game._night
		if night.district!=id or (not returning and not night.pack.worksite):
			check(false,"Expected "+id+" at the bell")
			break
		if returning:
			check(not night._spec.has("route") and land.practice_owned(id),"Revisiting "+id+" without a new deed")
			await play(night)
			for frame in 110: await physics_frame
			check(land.pending_plot().is_empty() and land.view().secured_area==909,"Area stays unchanged on return")
			app._leave()
			for frame in 5: await physics_frame
			continue
		check(not night.round.objective_done and not land.practice_can_claim(id) and not land.practice_owned(id),"Uncleared "+id+" cannot be claimed")
		check(night.pack.worksite.capacity>100 and not night.braces.active,"Gathered timber protects the work site")
		if id!="harbour":
			check(game.get_node("Winter/Settlements/"+id).visible,"Work site present before the deed")
		await play(night)
		for frame in 110: await physics_frame
		check(menu.page=="village" and land.pending_plot()==id and not land.practice_owned(id),"Only a wallet can claim "+id)
		app._leave()
		for frame in 5: await physics_frame
	print("PLAYED SITES ",total,"s")
	await finish()

func hike(id: String) -> void:
	var previous: Vector3 = game._player.position
	var longest := 0.0
	var hiked := 0.0
	var steps := 0
	for i in 2000:
		await physics_frame
		var at: Vector3 = game._player.position
		longest=maxf(longest,at.distance_to(previous))
		hiked += at.distance_to(previous)
		previous = at
		if not game.preparation.active: break
		var guide: Vector2 = game._hud._radar.goal
		var move: Vector3 = game._player._head.global_basis.inverse()*(Vector3(guide.x,0,guide.y)-at)
		game._player.touch_input=Vector2(move.x,move.z).limit_length()
		if steps!=game.preparation.delivery._leg or i%600==599:
			print("WALK ",id," ",at," to ",guide," at ",i)
			steps=game.preparation.delivery._leg
	game._player.touch_input=Vector2.ZERO
	check(game._night.on_foot and not game.preparation.active and longest<0.24 and hiked>11.0,
		"Walked %.1fm to %s without a camera cut or a jump" % [hiked,id])
	if game.preparation.active:
		game.preparation.remaining=0.001
		for frame in 114: await physics_frame
