extends SceneTree
## Follow a changed assignment into a real winter defense, including a breach.
const Island := preload("res://outpost/island.tscn")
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
	var deadline := Time.get_ticks_msec()+45000
	while app._menu.page == "loading" and Time.get_ticks_msec() < deadline:
		OS.delay_msec(2)
		await process_frame
	if app._menu.page != "home":
		quit(1)
		return
	var game = app._village
	for parcel in ["river","ridge","harbour"]: preload("res://tests/deeds.gd").confirm(game._expansion,parcel)
	game._winter_watch.state.night = 4
	app._menu._continue_story()
	check(game.preparation.active and game._villagers.bell_position().x > 6.5,"The watch bell is clear of the storehouse")
	check(game._villagers.scout.position.x > 6.3, "The lookout starts outside the storehouse")
	game.adjust_crew("gateCrew",-1)
	game.adjust_crew("runners",1)
	game.preparation.remaining = 0.01
	for i in 120:
		await physics_frame
		if not game.preparation.active and game._passage <= 0: break
	check(not game.preparation.active and game._passage <= 0,"The watch starts after the yard clears")
	for i in 5: await physics_frame
	var night = game._night
	var crew = game._villagers.defense
	if not crew:
		check(false, "Defense opens with visible crew")
		quit(1)
		return
	var assigned: Dictionary = night.round._crew_members
	check(assigned.gate.size()==1 and assigned.river.size()==2 and assigned.supply.size()==3, "Yard assignments take effect that night")
	var all_visible: bool = crew.members.size()==6
	for role in assigned:
		for id in assigned[role]:
			var w = crew.members.get(id)
			all_visible = all_visible and w and w.actor.is_visible_in_tree() and w.actor.identity==id and w.role==role
	check(all_visible,"All staffed positions have their named villagers on site")
	var builder = crew.members[assigned.gate[0]]
	var runner = crew.members[assigned.supply[0]]
	check(builder.cargo != null and builder.cargo.get_parent()==builder.actor.cargo_socket(),"The worker carries a board in both hands")
	var start: Vector3 = builder.actor.position
	app._pause()
	for i in 18: await physics_frame
	check(builder.actor.position==start and builder.cargo != null,"Pause stops deliveries and movement")
	app._resume()
	for i in 148: await physics_frame
	check(builder.actor.position.distance_to(start)>0.95 and not builder.cargo and builder.actor._pose=="brace","A builder fits the board and works at the post")
	check(runner.delivery==1 and crew._tracks.steps>0,"Runners deliver physical crates and leave boot prints")
	check(night.pack._crew.gate.is_equal_approx(builder.actor.global_position),"The pack tracks the visible worker")
	var bear = night.pack.bears.front()
	bear.post = "gate"
	bear.hp = 100
	bear.position = builder.site + Vector3.BACK*8
	crew._hold(builder,1./60)
	check(builder.actor._pose == "alarm" and not builder.taking_cover, "The lead worker signals an approach before falling back")
	bear.position = builder.site + Vector3.BACK*3.2
	for tick in 75: crew._hold(builder,1./60)
	check(builder.taking_cover and builder.actor.position.z < 8, "An approaching bear drives the worker back")
	bear.reset()
	for tick in 100: crew._hold(builder,1./60)
	check(not builder.taking_cover and builder.actor.position.z > 9, "The worker returns when the bear leaves")
	night.round.remaining = 0.01
	for i in 12: await physics_frame
	night.round.hit_post("gate",1000)
	for i in 12: await physics_frame
	check(runner.retreat and builder.actor.visible and not builder.hurt,"Runners flee when the gate breaks without an arbitrary injury")
	var previous: Vector3 = runner.actor.position
	runner.actor.position = builder.actor.position + Vector3.RIGHT*0.95
	var exposed = crew.exposed("gate",builder.actor.global_position,{})
	var next = crew.exposed("gate",builder.actor.global_position,{builder.actor.get_instance_id():true})
	check(exposed==builder.actor and next!=null and next!=exposed,"The next bear can threaten a different worker at the breach")
	runner.actor.position = previous
	night.round.crew_breached("gate")
	for i in 3: await physics_frame
	check(builder.hurt and builder.actor._pose=="injured" and night.pack._absent.has("gate"),"The struck worker staggers and leaves the front rank")
	for i in 100: await physics_frame
	check(builder.actor._pose=="limp" and builder.actor.position.z<8.7,"The injured worker leaves the breach under their own power")
	check(crew.vulnerable(builder.actor,"gate"), "The retreating builder still needs protection")
	night.round.hurt_worker(builder.actor.identity)
	check(builder.lost and builder.actor.identity in night.round.lost and not crew.vulnerable(builder.actor,"gate"),"A second hit loses the named worker, never a replacement")
	runner.actor.position=runner.shelter
	check(not crew.vulnerable(runner.actor,"gate"), "The runner is safe inside shelter")
	var roster: Dictionary = night.round.roster.duplicate()
	night.round.hurt(999)
	check(night.round.roster==roster,"Player defeat does not take an unrelated villager")
	app._leave()
	await process_frame
	check(not is_instance_valid(crew) and not game._villagers.defense, "No worker bodies or props outlive the defense")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
