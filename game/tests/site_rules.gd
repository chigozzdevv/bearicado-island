extends "res://tests/journey.gd"
## Isolate loss, interruption and timer edge cases from the winning walkthrough.
const Deeds := preload("res://tests/deeds.gd")
const Profile := preload("res://outpost/profile.gd")

func enter(keys: Array, season: int) -> void:
	var winter=game._winter_watch
	check(game._expansion.restore(Deeds.profile(keys)),"Loaded previous season")
	winter.state.season=season
	winter.state.night=4
	winter.state.closed = ["river"] if season==2 else []
	game._expansion.quote={"price":46,"high":51,"low":45,"at":int(Time.get_unix_time_from_system())}
	app._watch("play")
	game.preparation.remaining=0.001
	for frame in 114: await physics_frame

func fishing(prior: Array) -> void:
	await enter(prior,3)
	var round=game._night.round
	var cove=game._night.field
	check(cove.task=="cove", "Cove patrol takes the two nets first")
	var bear=game._night.pack.Bear.new()
	cove.add_child(bear)
	bear.deploy(777,"grizzly","gate",2,Vector3(24.68,0,-8.),Vector3.RIGHT,0)
	var catchment=cove.forage
	check(not cove.steal(bear),"A bear cannot take an empty basket")
	var prize: Node3D = catchment._catch[1]
	catchment.store(1)
	check(cove.steal(bear) and catchment._fish==prize,"The first full net is at risk on either side")
	var hp: int = cove.strength
	cove.defend(cove.CELLAR,"catch")
	catchment.advance(.52,cove)
	bear.pelt.tick_pose(.033,game._player.position,true,true)
	catchment._process(0.)
	check(prize.global_position.distance_to(bear.pelt.mouth().origin)<.002,"The salmon follows the jaw")
	bear.hp -= 1
	catchment.advance(.016,cove)
	check(catchment.saved==1 and catchment.thief==null and cove.strength==hp,"An interrupted theft saves the catch")
	for i in 145: catchment.advance(1./60.,cove)
	check(catchment._falling.is_empty() and prize.position.y<.16,"Released fish falls onto the ice")
	catchment.store(0)
	check(cove.steal(bear),"A second full basket can be raided")
	bear.position=Vector3(18.9,0,-9)
	catchment.advance(.1,cove)
	check(bear.state=="feed" and cove.strength==hp,"The keeper can still interrupt the feeding bear")
	bear.left=.23
	catchment.advance(.1,cove)
	check(catchment.stolen==1 and cove.strength==hp-27 and not bear.pelt.fishing,"Only a finished meal costs fish")
	bear.position=cove.Curing.SLOT-Vector3.UP*1.12
	await physics_frame
	check(not cove.smoker.passage(),"The shutter stops for a bear")
	bear.position.x-=3.
	await physics_frame
	check(cove.smoker.passage(),"The door is clear after the bear leaves")
	var interior := Vector3(27.114,.188,-7.344)
	var chamber := PhysicsRayQueryParameters3D.create(interior+Vector3.UP,interior,1)
	var solid: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(chamber)
	check(not solid.is_empty() and solid.position.y>.54,"No hidden space behind the drying racks")
	check(not round.objective_done,"Food theft cannot complete a mission")
	cove.complete = true
	catchment.advance(2.4,cove)
	catchment._spent=1
	check(not cove.steal(bear),"A closed smokehouse protects the remaining fish")
	app._leave()
	for q in 6: await physics_frame


func shelter() -> void:
	var rescue = preload("res://raids/trail/relief.gd").new()
	game.add_child(rescue)
	rescue.configure("harbour",game.get_node("Winter"),func(_a,_b,_c): pass,{"Edda":1})
	var worker = rescue._worker
	worker.position = rescue._resting_place
	rescue.stage = 2
	rescue.objective = rescue.REFUGE
	for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var here: Vector3 = rescue.REFUGE + side*1.94
		for i in 156:
			rescue._make_room(here,1.0/60)
			if i%13==0: await physics_frame
		var probe := PhysicsRayQueryParameters3D.create(here+Vector3.UP*1.18,rescue.hand_position(here),4)
		check(game.get_world_3d().direct_space_state.intersect_ray(probe).is_empty() and worker.position.distance_to(rescue.REFUGE)>.88, "The rescued fisher leaves the brazier accessible from "+str(side))
	rescue.queue_free()
	await process_frame

func run():
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	app=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	game=app._village
	menu=app._menu
	await shelter()
	var prior := ["river","ridge","harbour","pass"]
	await enter(prior,2)
	var land=game._expansion
	var night=game._night
	var logs=night.field
	check(night.district=="pine" and logs.capacity==100,"No timber leaves the load unreinforced")
	logs.cart.position = logs.Works.MILL
	check(logs._logs.size()==5 and absf(logs._logs[2].position.z)<.01,"Stacker starts with five logs")
	var clearance := INF
	for frame in 300:
		logs._stack(1./60.)
		for i in range(1,logs._logs.size()):
			var spacing: float = logs._logs[i-1].position.distance_to(logs._logs[i].position)
			clearance = minf(clearance,spacing)
	check(clearance>.387,"Separate logs throughout the transfer (%.3f m)" % clearance)
	check(logs._logs.back().position.z < -1.2 and logs.cargo.z < logs.cart.position.z-1.6,"Loaded rollers become the defence point")
	check(absf(logs._deck.rotation.x)<.001 and logs._load.position.y<.34,"The empty trolley lowers")
	var balance := Profile.timber()
	logs.strike(99)
	check(logs.strength==1 and night.round.phase!="complete","The last point of cargo strength still matters")
	logs.strike(1)
	for frame in 110: await physics_frame
	check(not night.round.held and night.round.loss_reason=="cargo","Losing the load ends the watch")
	check(not land.practice_can_claim("pine") and land.pending_plot().is_empty() and Profile.timber()==balance,"A lost load earns no deed or income")
	check(game._winter_watch.state.night==5,"A loss consumes only one night")
	app._leave()
	for frame in 5: await physics_frame
	prior.append("pine")
	await fishing(prior)
	prior.append("cove")
	await enter(prior,4)
	var field=game._night.field
	check(game._night.district=="flats" and field.freeze_time==10.0,"Storm shortens the sluice window")
	var state=game._night.round
	var far: Vector3=game._player.position
	field.advance(3.0,state,game._player,true)
	check(field.stage==0 and field.work==0 and far.distance_to(field.objective)>field.RANGE,"Holding the action from afar does nothing")
	# Focus the second wheel, then exercise the latch and timeout directly.
	var valve: Vector3=field.Works.VALVES[1]
	var axle: Node3D = field._drums[0]
	var approach: Vector3 = (field.START - field.objective).normalized()
	check(axle.global_basis.z.dot(approach) > 0.9, "The first handle faces the approach from the village")
	var back: Vector3 = field.objective + Vector3.BACK*0.68
	var side: Vector3 = field.stance(back)
	check(side.x > field.objective.x + 0.6 and side.z > field.objective.z,
		"A rear approach steps into the aisle before rounding the support")
	var rim: Vector3 = axle.get_parent().to_global(Vector3(-.4,.001,.293))
	var clear: Vector3 = axle.get_parent().to_local(field.stance(rim))
	check(clear.z>.8 and absf(clear.x+.4)<.02,"A keeper knocked against the wheel first steps clear of the support")
	var front: Vector3 = field.stance(side)
	check(front.x > field.objective.x + 0.6 and front.z < field.objective.z,
		"The second step clears the axle on the working side")
	field.tick(0.05,state,valve,false)
	field.tick(2.8,state,valve,true)
	check(field.stage==1 and field.active==0,"Either sluice can open first")
	var left: float=field.window
	app._pause()
	for frame in 25: await physics_frame
	check(field.window==left,"A paused watch cannot freeze a sluice")
	app._resume()
	field.tick(left+0.1,state,far,false)
	check(field.stage==0 and field.work==0 and not state.objective_done,"Missed window refreezes the sluice without granting progress")
	field.tick(2.8,state,field.objective,true)
	var spindle: Vector3 = field.focus()
	var grip: String = field.grip_key()
	var before: Vector3 = field.hand_position(field.objective)
	field.tick(0.7,state,field.objective,true)
	field.tick(0.01,state,field.objective,true)
	check(before.distance_to(field.hand_position(field.objective))>.3 and spindle.is_equal_approx(field.focus()), "The handle rotates around a steady point of view")
	field.window = .015
	field.tick(.05,state,field.objective,true)
	check(field.stage==0 and field.grip_key()==grip and field.work>.25,"Ice at the other pan does not interrupt the active turn")
	field.tick(2.8,state,field.objective,true)
	check(field.grip_key()!=grip,"The second valve requires its own tap")
	field.tick(2.8,state,field.objective,true)
	check(field.stage==2 and not state.objective_done and not land.practice_can_claim("flats"),"Reopening both feeds still requires the kiln")
	field.tick(2.6,state,field.objective,true)
	field.strike(11)
	var damaged: int = field.strength
	field.tick(8.35,state,field.objective,false)
	var gate: Vector3 = field.GATE
	var shore := Vector3(15.96,0,17.46)
	var river := Vector3(19.01,0,17.46)
	check(field.stage==4 and field.cargo==gate and field.strength==damaged and not state.objective_done,
		"The spillway inherits damage to the salt works")
	var ray := PhysicsRayQueryParameters3D.create(gate+Vector3(-1.45,1.52,0),river+Vector3.UP*.78,1)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	check(not space.intersect_ray(ray).is_empty() and field.tide.depth(shore)==0., "Before release the shutter is solid and the stream is frozen")
	var grip_at: Vector3 = field.tide.grip()
	field.tick(1.05,state,gate,true)
	field.tick(.11,state,gate,true)
	check(field.stage==4 and field.tide.grip().distance_to(grip_at)>.20 and field.tide.opened==0.,
		"The lever swings before the spillway opens")
	field.tick(.94,state,gate,true)
	field.tick(field.melt_time*.472,state,gate,false)
	await physics_frame
	check(space.intersect_ray(ray).is_empty() and field.tide.depth(shore)>.73 and field.tide.depth(river)==0.,
		"The shutter clears the view as the thaw moves from west to east")
	var raider=game._night.pack.Bear.new()
	field.add_child(raider)
	raider.deploy(782,"grizzly","gate",2,river,Vector3.LEFT,0)
	field.wade(raider)
	check(raider.pelt.position.y==0. and not state.objective_done,"The far bank is still frozen during the rush")
	field.tick(field.melt_time*.56,state,gate,false)
	field.wade(raider)
	check(raider.pelt.position.y<-.4 and field.stage==6 and field.tide.depth(gate)==0.,
		"A bear at the far bank begins to wade but the gate stays dry")
	raider.position=gate
	field.wade(raider)
	check(raider.pelt.position.y==0. and raider.pelt.wading==0.,"Stepping ashore restores dry footing")
	await finish()
