extends "res://tests/site_rules.gd"
## Walk the same gangway as the crew, then check the occupied route,
## every handhold during a stumble, set-down and cast-off.
const Gang := preload("res://world/scenery/gangway.gd")
const Litter := preload("res://world/scenery/litter.gd")
const WEST := Vector2(-1,0)

func run() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	app = Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	game=app._village
	menu=app._menu
	await enter(["river","ridge","harbour","pass","pine","cove","flats"],5)
	var night=game._night
	check(night.district=="wharf","The wharf receives the final winter delivery")
	night._started=false
	var field=night.field
	var team=field.carriers
	var gang=field.crossing
	gang.secure(field)
	var keeper=game._player
	keeper.set_view(0.,0.,true)
	keeper.position=Gang.HINGE+Vector3(1.34,.073,0)
	keeper.touch_input=WEST
	for i in 34: await physics_frame
	check(keeper.position.x>Gang.HINGE.x,"The raised gangway blocks the drop")
	gang.open(1.)
	var bottom := INF
	var far := 0.
	for i in 79:
		gang.open(1.)
		await physics_frame
		bottom = minf(bottom,keeper.position.y)
		far = minf(far,keeper.position.x)
	check(far < -33.2 and far > -36.85 and bottom>-.553,
		"The lowered gangway reaches the moving deck, x %.2f and y %.2f" % [far,bottom])
	keeper.touch_input=-WEST
	for i in 80:
		gang.open(1.)
		await physics_frame
		if keeper.position.x>-28.9: break
	check(keeper.position.x>-29.5,"A keeper can walk back ashore from the ship at %.2f" % keeper.position.x)
	# Coming back from the rail, the straight line to the bollard
	# passes through the crane support.
	var passed := 0
	var gap := INF
	var upright := Vector3(-29.11,.092,5.17)
	for j in 15:
		var side: float = [-.11,-.05,0.,.04,.17][j%5]
		keeper.position = upright+Vector3(side,.042,1.278)
		keeper.velocity = Vector3.ZERO
		for i in 115:
			var delta: Vector3 = Gang.POST+Vector3(.89,0,.03)-keeper.position
			delta.y = 0.
			keeper.touch_input = Vector2(delta.x,delta.z).normalized()*[.55,.78,1.][j/5]
			if delta.length()<.24:
				passed+=1
				break
			await physics_frame
			gap = minf(gap,keeper.position.distance_to(upright))
	check(passed==15 and gap>.34,"Reach the mooring from %d/15 approaches without clipping the crane, nearest %.3fm" % [passed,gap])
	keeper.touch_input=Vector2.ZERO
	keeper.position=Vector3(-26.,.172,6.41)
	keeper.velocity=Vector3.ZERO
	field.stage=3
	field._state=night.round
	team.bring(gang.boat)
	field.defend(team.position_on_pier(),"stretcher")
	field.step(field.cargo,"Cover the stretcher")
	var block := Vector3(-29.1,.09,Gang.HINGE.z)
	var slip := .0
	var count := 0
	var blocked := 0
	var measured := false
	var y := 0.
	var min_hold := INF
	for i in 1250:
		if i==121:
			var before: int = field.strength
			field.strike(22)
			check(team._jolt>.6 and field.strength==before-22,"A hit staggers both porters and damages the stretcher")
		var at: Vector3 = block if blocked<58 else keeper.position
		field.tick(1./60.,night.round,at,false)
		if team.blocked:
			blocked+=1
			min_hold=minf(min_hold,team.pair[0].position.x-block.x)
		await physics_frame
		if team._aboard and not measured:
			check(field.stage==4 and field.verb.is_empty(), "Cast-off waits until the litter is safely down")
			y = team.cot.position.y
			measured = true
		for person in team.pair:
			if not person.rail_load or person.rail_weight<.999: continue
			for i_arm in 2:
				var hand: Vector3 = person._elbows[i_arm].to_global(person.Duties.PALM)
				var rail: Vector3 = person.rail_load.to_global(person.rail_grips[i_arm])
				slip=maxf(slip,hand.distance_to(rail))
				count+=1
		if team.tending>2.65: break
	check(blocked==58 and min_hold>.22,"The lead porter stops short of an occupied ramp by %.3fm" % min_hold)
	check(count>2250 and slip<.014,"The four grips survive a stumble and slope, %d samples, %.1fmm worst" % [count,slip*1000])
	check(measured and team._aboard and field.stage==5 and y-team.cot.position.y>.316,
		"The crew sets the patient down only on the ship")
	check(team.pair[1]._kneel>.93 and team.pair[0].recovery!=null,"The rear porter tends the patient and the first signals from the rail")
	var threat: StaticBody3D = field.world._solid(field,Gang.HINGE+Vector3(-1.,.51,0.),Vector3.ONE*.61)
	threat.collision_layer = 8
	await physics_frame
	field.tick(2.,night.round,Gang.POST,true)
	check(field.stage==5 and field.verb.is_empty() and not gang._departing,"The ferryman waits while an attacker occupies the ramp")
	threat.free()
	await physics_frame
	field.tick(.04,night.round,Gang.POST,false)
	check(field.objective.is_equal_approx(Gang.POST) and not field.verb.is_empty(),"A clear ramp gives the rope back to the keeper")
	var offset: Vector3 = gang.boat.to_local(team.cot.global_position)
	var deck_gap := .0
	for person in team.pair:
		var shoe: Vector3 = person._boots[0].to_global(Vector3(0,-.05,-.049))
		deck_gap = maxf(deck_gap,absf(gang.boat.to_local(shoe).y-1.869))
	check(deck_gap<.032,"The porters set down on the planks within %.3fm of deck height" % deck_gap)
	var swayed := 0.
	field.tick(2.,night.round,field.objective,true)
	for i in 585:
		field.tick(1./60.,night.round,keeper.position,false)
		await physics_frame
		swayed=maxf(swayed,gang.boat.to_local(team.cot.global_position).distance_to(offset))
	check(field.complete and gang.boat.voyage>4.72 and not gang._ropes.visible,"The last rope clears before the ferry departs")
	check(swayed<.002,"The crew rides the moving hull, maximum deck drift %.3fm" % swayed)
	var party: WeakRef = weakref(team)
	app._leave()
	for i in 6: await physics_frame
	check(not party.get_ref() and not is_instance_valid(gang),"The next voyage starts with an empty deck")
	await finish()
