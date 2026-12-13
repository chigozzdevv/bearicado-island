extends SceneTree
const Intro := preload("res://outpost/island.tscn")
var app
var village
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ")+message)

func run():
	app = Intro.instantiate()
	root.add_child(app)
	while app._menu.page=="loading":
		OS.delay_msec(4)
		await process_frame
	village = app._village
	var land = village._expansion
	for id in ["river","ridge","harbour","pass"]:
		preload("res://tests/deeds.gd").confirm(land,id)
	for n in [3,4,5,10,7,12,9]:
		village._winter_watch.state.night = n
		app._menu._continue_story()
		await physics_frame
		await errand(n)
		app._leave()
		await process_frame
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)

func errand(n: int):
	var prep = village.preparation
	var hero = village._player
	var parcel: String = prep.delivery.parcel
	var goal := Vector2.ZERO
	var elapsed := 0.0
	for frame in 3605:
		await physics_frame
		if village._passage>0: break
		goal = village._hud._radar.goal
		if n==9 and not prep.stores.has("stock"):
			goal = Vector2(4.55,-0.25)
		elif not prep.stores.has("timber"):
			goal = Vector2(-5.70,5.4)
		elif not prep.stores.has("stock"):
			goal = Vector2(4.55,-0.25)
		elif n==7:
			goal = Vector2(7.1,3.45)
		if n==12 and prep.delivery.carried:
			prep.remaining = 0.01
		elapsed = frame / 60.0
		if frame == 2400:
			print(parcel, " ",frame," ",hero.position," > ", goal, " near ",prep._near)
		var step: Vector3 = hero._head.global_basis.inverse() * (Vector3(goal.x,0,goal.y)-hero.global_position)
		hero.touch_input = Vector2(step.x,step.z).limit_length()
		village._night.repair_held = prep._near in ["timber","stock","parcel","bell"]
	hero.touch_input = Vector2.ZERO
	village._night.repair_held = false
	if n<7 or n in [9,10]:
		check(prep.stores.get("delivery")==parcel, parcel+" returned to bell in %.1fs" % elapsed)
	elif n==7:
		check(not prep.stores.has("delivery") and not prep.delivery.carried,"Bell can start early")
	else:
		check(prep.delivery.carried and not prep.stores.has("delivery"),"Running out of time does not pay an undelivered parcel")
	for i in 104: await physics_frame
	if n<7 or n==10:
		var encounter = village.current_raid()
		match parcel:
			"river": check(encounter.lots==2, "Extra Crossing brace arrives at the worksite")
			"ridge": check(encounter.timber==15, "Healthy crew get four more repair timber")
			"harbour": check(encounter.extra_stock>=24, "Harbour supplies arrive at dusk")
			"pass": check(encounter.gate_brace==55, "Iron strengthens the gate")
	if parcel=="river":
		check(village._night.posts._river.visible and village._night.posts._river_body.collision_layer==1,"Bridge closes for night")
