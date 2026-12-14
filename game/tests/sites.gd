extends "res://tests/journey.gd"
## Runs the actual play action and frame loop on each parcel. Only the
## incoming proof is a fixture. Movement, reach and attacks use game input.
const Works := preload("res://world/workshops.gd")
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
		if "--bell" in OS.get_cmdline_user_args(): winter.state.closed = ["river","gate"]
		game._expansion.quote={}
		if "--storm" in OS.get_cmdline_user_args():
			game._expansion.quote={"price":46,"high":51,"low":45,"at":int(Time.get_unix_time_from_system())}
		app._watch("play")
		if not game.preparation.active:
			check(false,"Play enters the yard for "+id)
			break
		if "--bell" in OS.get_cmdline_user_args():
			await gather("timber",Vector3(-5.70,0,5.4))
			await gather("stock",Vector3(4.55,0,-0.25))
			await gather("bell",Vector3(7.1,0,3.45))
			for frame in 114: await physics_frame
		else:
			check(game.preparation.stores.size()==2 and not game.preparation._pickups.stock.visible and not game.preparation._pickups.timber.visible, "The crew has already supplied "+id)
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
		check(night.pack.worksite.capacity>100 and not night.braces.active,"Delivered timber protects the work site")
		if id!="harbour":
			check(game.get_node("Winter/Settlements/"+id).visible,"Work site present before the deed")
		var field = night.field
		if id=="flats":
			check(field.vent(Works.PANS[0]).is_zero_approx(),"Cold pans leave the crossing open")
		await play(night)
		if id=="pass" and night.round.held:
			var mill = field.press
			var rack: Vector3 = field.Foundry.WALL+Vector3.UP*mill.DECK
			check(mill.stamped and field._struck.visible and not field._bars.visible,"The press strikes the casting into gate plates")
			check(is_equal_approx(mill.cooled,1.) and not mill._spray.emitting and not mill._mist.emitting,"Water and steam clear after the quench")
			check(field._struck.get_parent()==mill.tray and mill.tray.global_position.distance_to(rack)<.001,
				"The same tray delivers the plates to the village side")
		if id=="flats" and night.round.held:
			field.clock += 8.0
			check(field.vent(Works.KILN).is_zero_approx(),"Dry ground does not vent")
			check(field.vent(Works.PANS[0]).x < 0 and field.vent(Works.PANS[0]).is_zero_approx(),"Steam only forces one retreat before cooling")
			check(field.vent(Works.PANS[1]).x > 0,"The second pan stays hot")
		for frame in 110: await physics_frame
		check(menu.page=="village" and land.pending_plot()==id and not land.practice_owned(id),"Only a wallet can claim "+id)
		app._leave()
		for frame in 5: await physics_frame
	print("PLAYED SITES ",total,"s")
	await finish()
