extends SceneTree
const Island := preload("res://outpost/island.tscn")
const Cycle := preload("res://world/island_cycle.gd")
const Motion := preload("res://characters/visuals/motion.gd")
const Profile := preload("res://outpost/profile.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + label)

func run() -> void:
	var app := Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading":
		OS.delay_msec(3)
		await process_frame
	var game = app._village
	var land = game._expansion
	var now := int(Time.get_unix_time_from_system())
	var motion := Motion.new()
	for speed: float in [1.32,2.85,4.52]:
		motion.step(0.,speed,0.)
		var left := motion.arm(0)
		var right := motion.arm(1)
		var start := motion.transfer
		motion.step(.5,speed,0.)
		check(left.x<right.x and motion.arm(0).x>motion.arm(1).x,"Arms counter the planted foot at %.2f m/s"%speed)
		motion.step(1.,speed,0.)
		check(motion.transfer.is_equal_approx(start) and motion.arm(0).is_equal_approx(left),"Continuous loop at %.2f m/s"%speed)
		check((motion.rotation.x < -.08)==(speed>2.),"Forward lean follows pace at %.2f m/s"%speed)
	motion.settle(.38,0,1.0)
	check(motion.brake_offset.y<-.02,"Weight settles over the last step")
	motion.settle(1.0,0,1.0)
	check(motion.brake_offset.is_zero_approx(),"Stride settles at rest")
	for frame in 48: motion.lower(true,1./60)
	check(is_equal_approx(motion.kneel,1.),"Fall settles into a supported kneel")
	for frame in 65: motion.lower(false,1./60)
	check(is_zero_approx(motion.kneel),"Exit the kneel without a snapped pose")
	var first := {"price":99,"high":100,"low":94,"at":now}
	game._receive_island({"arrival":now-901,"destination":"thaw","quote":first})
	check(game.arrival=="","Expired note cannot switch screens")
	game._receive_island({"arrival":now,"destination":"storm","quote":first})
	check(game.arrival=="","A recovered price cancels the attack")
	for kind: String in ["thaw","red","storm"]:
		var quote := {"price":{"thaw":99,"red":95,"storm":92}[kind],"high":100,"low":91,"at":now}
		game._receive_island({"arrival":now,"destination":kind,"quote":quote})
		for frame in 12: await physics_frame
		var trip: Dictionary = game.current_raid()
		check(not app._menu.visible and trip.get("sortie",{}).get("kind")==kind,"Tap opens "+kind)
		if not trip.has("sortie"): break
		if kind == "thaw":
			check(game._night.district=="river" and game._player.position.x > 22.0,"Expedition starts across the river")
			check(game._player._hands._blade._material.get_shader_parameter("thaw")==true,"Thaw inlay lit")
			check(not game._night.rifle and game._night.field.task=="river","Expedition starts with the blade and medicine run")
		else:
			check(game._night.round.opening_side()=="river" and game._player.position.x > 7.0,"Arrival at the threatened bridge")
			check(("gate" in game._night.round._sides)==(kind=="storm"),"Only severe ice opens both approaches on arrival")
		var balance := Profile.timber()
		var held := kind != "storm"
		game._night.round.held = held
		game._on_night_end(held)
		check(Profile.timber()==balance+(8 if held else 0),"Settle one "+kind+" result")
		if held: check(Cycle.reward(trip.sortie)==0,"Replay cannot duplicate the delivery")
		game._next_session()
		if held:
			check(game.preparation.active,"Continue returns to the yard")
		else:
			check(not game.session_finished() and game.current_raid().has("sortie"),"Retry reopens a fresh defense")
		app._leave()
		for frame in 3: await process_frame
		check(app._menu.visible and game._winter_watch.state.night==1,"Weather event leaves story intact")
	var claim := {"id":"23456789-1234-4356-8756-235678901234","parcel":"river","area":120}
	var signed := {"success":true,"playerId":"test-owner","requested":"river","seeker":true,"claims":[claim]}
	land.practice_clear("river",12)
	land.selected = "river"
	var balance := Profile.timber()
	game._island_signed(signed)
	check(land.proof().is_empty() and not land.seeker(),"An old off-chain receipt cannot grant land or equipment")
	signed = preload("res://tests/deeds.gd").profile(["river"])
	signed.requested = "river"
	signed.seeker = true
	game._island_signed(signed)
	check(signed.claims[0].mint in land.proof() and land.signable("river")==false,"Proof replaces the claim action")
	check(is_instance_valid(game._standard) and game._standard.visible and land.seeker(),"Verified holder receives a village pennant")
	game._island_signed(signed)
	check(balance+12==Profile.timber(),"Duplicate receipt does not grant timber twice")
	signed.seeker = null
	game._island_signed(signed)
	check(not game._standard.visible and not land.seeker(),"An unavailable token check cannot grant cosmetics")
	land.quote.at = now-902
	check(game.weather_offer().is_empty(),"Expired prices close dispatches")
	app.queue_free()
	for i in 3: await process_frame
	quit(1 if failures else 0)
