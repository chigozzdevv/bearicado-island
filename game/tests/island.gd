extends SceneTree
## End-to-end controller checks with staged checkpoints, no saves or network.
const Island := preload("res://outpost/island.tscn")
const Journey := preload("res://raids/trail/journey.gd")
const Cycle := preload("res://world/island_cycle.gd")
const Watch := preload("res://outpost/winter_watch.gd")
const Round := preload("res://raids/night/round.gd")
const Braces := preload("res://raids/night/braces.gd")
var failures := 0
var app
var game
var menu

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + label)

func contains(title: String) -> bool:
	for item in menu._column.find_children("*","Button",true,false):
		if item.accessibility_name == title: return true
	return false

func hold_at(where: Vector3, frames := 75) -> void:
	game._player.global_position = where
	for frame in 3: await physics_frame
	game._night.interact()
	for frame in frames: await physics_frame
	for frame in 3: await physics_frame

func check_supplies(title: bool) -> void:
	var runner = game._villagers.runner
	var shelf: Vector3 = game._night.storehouse.shelf.global_position
	var tin: Node3D = game._villagers._spare
	var handle_error := 0.
	var contact := INF
	var settled := 0.
	var clear := true
	var warmed := false
	var reached := false
	var expect: float = 9. if title else 2.92
	for i in 825:
		await physics_frame
		var stock = runner.stocking
		if not stock: continue
		var delta := tin.global_position - shelf
		if stock.age < 1.45:
			var palm: Vector3 = runner._elbows[0].to_global(stock.PALM)
			handle_error = maxf(handle_error,palm.distance_to(tin.to_global(stock.HANDLE)))
			if stock.age < 1.16:
				var half := Vector3(.116,.071,.054)
				var pose := tin.global_basis
				var extent := pose.x.abs()*half.x + pose.y.abs()*half.y + pose.z.abs()*half.z
				clear = clear and (delta.x + extent.x < -.166 or delta.y - extent.y > 0. or delta.y + extent.y < -.058)
		if stock.age > 1.27:
			settled = maxf(settled,delta.distance_to(stock.BASE))
		if stock.age > 1.51 and stock.age < 1.79:
			var right: Vector3 = runner._elbows[1].to_global(stock.PALM)
			contact = minf(contact,right.distance_to(tin.to_global(Vector3(-.083,.042,.062))))
		if stock.warm > .95:
			warmed = true
		if stock.age > expect:
			reached = true
			break
	check(reached and tin.visible and (warmed or not title),"Edda stocks the shelf on the title screen and in the village")
	check(handle_error < .004 and contact < .035 and clear,"Her mittens hold the handle and close the clasp above the boards")
	check(settled < .002,"The case stays on the shelf once released")


func run() -> void:
	app = Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading":
		OS.delay_msec(3)
		await process_frame
	game = app._village
	menu = app._menu
	await physics_frame
	var runner = game._villagers.runner
	var start: Vector3 = runner.position
	var knee: float = runner._knees[0].rotation.x
	var flex := 0.0
	for frame in 44:
		await physics_frame
		flex = maxf(flex,absf(runner._knees[0].rotation.x-knee))
	check(start.distance_to(runner.position)>.35 and flex>.25,"Edda takes animated steps on the title screen")
	await check_supplies(true)
	var sweep_clear := true
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = SphereShape3D.new()
	clearance.shape.radius = 0.42
	clearance.collision_mask = 1 | 4
	var start_pan: float = app._pan
	for second in range(75, -1, -1):
		app._pan = float(second)
		app._pan_camera()
		clearance.transform = app._overlook.global_transform
		if not game.get_world_3d().direct_space_state.intersect_shape(clearance,1).is_empty():
			sweep_clear = false
			break
	app._pan = start_pan
	app._pan_camera()
	check(sweep_clear, "Menu camera clears the village through its entire sweep")
	menu._continue_story()
	app._pause()
	check(not runner.can_process() and not game._crew.can_process(),"Pause stops all village movement")
	check(contains("Island map") and contains("Resume") and not contains("Crew") and contains("Trading Post"),"Trading Post is available from pause during preparation")
	app._resume()
	await check_supplies(false)
	for station in ["timber","stock"]:
		var at := Vector3(-5.7,0.06,5.44) if station=="timber" else Vector3(4.6,0.04,-0.21)
		await hold_at(at)
		check(game.preparation.stores.has(station),"Collected "+station)
		var toward: Vector3 = game.preparation.STATIONS[station] - game._player.global_position
		var yaw := atan2(-toward.x,-toward.z)
		game._player.set_view(yaw+PI)
		for frame in 3: await physics_frame
		game._player.set_view(yaw)
		for frame in 3: await physics_frame
		game._interact()
		for frame in 5: await physics_frame
		check(menu.page==("shop" if station=="timber" else "crew") and menu.visible,"Work station "+station+" opens in the village")
		if station=="timber" and OS.has_feature("macos"):
			check(contains("DeFi rewards"),"Trading Post shows DeFi rewards")
			menu.show_page("market")
			check(contains("Marinade") and contains("Jupiter") and contains("Link wallet"),"Both receipt providers and wallet control are accessible")
			menu._back()
			check(menu.page=="shop","Back returns to the post")
		var left: float = game.preparation.remaining
		for i in 15: await physics_frame
		check(game.preparation.remaining==left,"Yard timer frozen")
		menu._back()
		check(not menu.visible and game._player.active,"Return to the same spot")
	app._leave()
	for condition in ["calm","thaw","frost","red","storm"]:
		var state := Round.new()
		state.configure({"island":true,"conditions":condition,"wave_sizes":[3,4,4]}, 6)
		check(state._sides[0]==("river" if condition in ["red","storm"] else "gate"),"Opening approach for "+condition)
		if condition=="storm": check("gate" in state._sides, "Heavy freeze opens both sides at once")
	var fakes := Round.new()
	fakes.configure({"island":true,"mode":"winter","winter_night":7,"wave_sizes":[4,4,4]},6)
	check(fakes._sides.count("gate")==4 and fakes._kinds[0]=="cub","Night seven opens with scouts at the gate")
	fakes._next_wave()
	check(fakes._sides.count("river")==4,"Scouts switch to the river")
	var siege := Round.new()
	siege.configure({"island":true,"mode":"winter","winter_night":12,"wave_sizes":[4,4,4]},6)
	check(siege._sides.has("gate") and siege._sides.has("river") and siege._kinds.slice(0,2)==["grizzly","grizzly"],"Night twelve opens on both fronts with heavy bears")
	for size in [6,12]:
		Journey.remember("river",{"leg":2,"cargo":size,"rescued":true,"stores":{"timber":true},"conditions":"red"})
		menu._continue_story()
		var night=game._night
		var gate: int = night.round.max_health.gate
		check(night.braces.left == size/6, "One build per six logs")
		check(night.braces.supplies._stack.size()==size/6 and not night.braces.supplies.loaded(), "Salvaged bundles start at the lodge")
		await hold_at(Vector3(-1.6,.02,.23),112)
		check(night.braces.supplies.loaded() and game._hud._radar.goal.x>10, "A loaded keeper sees the frozen bridge first")
		await hold_at(Vector3(10.6,0.03,2.0),104)
		check(night.round.health.river==100+Braces.STRENGTH and night.round.health.gate==gate,"River only strengthens when chosen")
		check(night.braces._posts.has("river") and night.braces._posts.river[0].is_visible_in_tree(),"Timber appears on the chosen barricade")
		app._leave()
		menu._continue_story()
		night=game._night
		check(night.round.health.river==100+Braces.STRENGTH and night.braces.left==size/6-1,"Reopening a checkpoint never spends the logs twice")
		if size==6:
			app._leave()
			continue
		check(night.braces.supplies._stack.size()==1,"Only unspent timber returns after reloading")
		await hold_at(Vector3(-1.6,.02,.23),112)
		await hold_at(Vector3(0,0.03,7.4),104)
		check(night.round.health.gate==gate+Braces.STRENGTH and not night.braces.active,"Second lot can reinforce the other approach")
		app._pause()
		menu.show_page("village")
		menu._village_map.chosen.emit("ridge")
		app._resume()
		night.round._end(true,"")
		for i in 110: await physics_frame
		check(menu.page=="village" and game._expansion.selected=="river" and menu._village_map.selected=="river","Victory overrides the previously browsed parcel")
		check(not contains("Continue") and not contains("Replay crossing"),"No way around a pending claim")
		menu._continue_story()
		check(menu.page=="village" and not game.preparation.active,"Play returns to the pending deed")
		preload("res://tests/deeds.gd").confirm(game._expansion)
	# Isolate each reward from external claims.
	preload("res://tests/deeds.gd").confirm(game._expansion,"ridge")
	game._winter_watch.state.night = 3
	for id in ["river","ridge","harbour","pass"]:
		var spec: Dictionary = Cycle.build(game._expansion,game._winter_watch)
		spec.roster.Mara = 1
		Cycle.equip(spec,{"delivery":id,"timber":true},"calm")
		match id:
			"river": check(spec.lots==2, "Sawmill delivery adds a brace")
			"ridge": check(spec.roster.Mara==0,"Ridge aid heals an injured villager")
			"harbour": check(spec.extra_stock>=12,"Harbour restocks supplies")
			"pass": check(spec.gate_brace>=30,"Ironwork strengthens gate")
	for n in range(3,15):
		menu._continue_story()
		check(game.preparation.active and game.current_raid().winter_night==n,"Starts night "+str(n))
		game.preparation.remaining=0.001
		for i in 107: await physics_frame
		var night=game._night
		if n==4: check(night.district=="harbour" and not night.round.objective_done,"The boat still needs mooring after a loss")
		if n==5: check(night.round.timber>=9, "Harbour delivers repair timber")
		if n==6: check(night._spec.gate_brace>=25, "Ironworks strengthens the gate")
		if night.district and n!=3: night.round.objective_done=true
		night.round._end(n!=3,"player" if n==3 else "")
		for frame in 106: await physics_frame
		if n in [4,5]:
			check(menu.visible and menu.page=="village" and menu._village_map.selected==("harbour" if n==4 else "pass"),"Secured the right route on night "+str(n))
			preload("res://tests/deeds.gd").confirm(game._expansion,"harbour" if n==4 else "pass")
			menu.update_event(game.live_event())
		else:
			check(game.session_finished(),"Reached dawn")
			app._leave()
		if n==3: check("harbour" not in game._expansion.secured_plots(),"Losing the ferry postpones the harbour")
	check(contains("Next season") and not contains("Continue"),"End of winter has honest next action")
	check(menu._live.secured_area==621 and game._expansion.owned_plots(false).size()==4,"Four verified deeds")
	menu._continue_story()
	check(game.preparation.active and game._night.journey=="" and game._winter_watch.season()==2,"A new season keeps the settlements without replaying the crossing")
	app.queue_free()
	for i in 3: await process_frame
	quit(1 if failures else 0)
