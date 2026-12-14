extends "res://tests/site_rules.gd"
## Walk through the pans with the actual keeper capsule, including the
## narrow escape from the pump to the kiln after a sidestep.
const Works := preload("res://world/workshops.gd")
const Ursid := preload("res://raids/night/pack/ursid.gd")

func traverse(keeper, site, start: Vector3, finish_at: Vector3) -> void:
	var direction := start.direction_to(finish_at)
	keeper.position=start+Vector3.UP*.36
	keeper.velocity=Vector3.ZERO
	keeper.set_view(atan2(-direction.x,-direction.z),0.,true)
	for i in 20: await physics_frame
	var entered := 0.
	var left := 0.
	var wet := 0.
	var where := 0.
	var edge := 0.
	keeper.touch_input=Vector2.UP
	var span := start.distance_to(finish_at)
	for frame in 135:
		var step: Vector3 = keeper.position
		site.advance(1./60.,game._night.round,keeper,false)
		await physics_frame
		where = (keeper.position-start).dot(direction)
		edge=maxf(edge,absf(keeper.position.y-step.y))
		if where < span*.5: entered=maxf(entered,keeper.position.y)
		else: left=maxf(left,keeper.position.y)
		wet=maxf(wet,keeper.wading)
		if where>span-.24: break
	keeper.touch_input=Vector2.ZERO
	check(where>span-.24 and entered>.226 and left>.226 and edge<.168 and wet>.08 and keeper.wading<.045,
		"Cross both lips, splash and emerge from %s (%.2f/%.2fm, %.2f/%.2fm, depth %.2f, step %.2f)" % [str(start),where,span,entered,left,wet,edge])

func pursuit(field) -> void:
	var bear := Ursid.new()
	game.add_child(bear)
	bear.deploy(54,"grizzly","gate",2,Vector3(9.81,0,23.64),Vector3.LEFT,0)
	var goal := Vector3(5.1,0,23.64)
	var crests := Vector2.ZERO
	var depth := 0.
	var wet_feet := 0.
	var probe:=PhysicsRayQueryParameters3D.new()
	probe.collision_mask=preload("res://world/footing.gd").STEP
	var contacts:=0
	var error:=0.
	var spray := false
	var stride := 0.
	for frame in 155:
		var old := bear.position
		bear.travel_to(goal,4.,1./60.,false)
		field.wade(bear)
		var fur:=bear.pelt
		fur.tick_pose(1./60.,game._player.position,true,true)
		for index in 4:
			if fur._foot_load[index]<.99: continue
			var foot := fur._skeleton.global_transform * fur._skeleton.get_bone_global_pose(fur._legs[index].paw)
			var sole := foot*Vector3(0,-fur._legs[index].anchor.y,-.10)
			probe.from=Vector3(sole.x,.42,sole.z)
			probe.to=Vector3(sole.x,-.14,sole.z)
			var hit: Dictionary=game.get_world_3d().direct_space_state.intersect_ray(probe)
			if not hit.is_empty():
				contacts+=1
				error=maxf(error,absf(sole.y-hit.position.y-.018))
		field.tide.advance(1./60.,field.world._channel,0.,4.)
		stride=maxf(stride,absf(old.y-bear.position.y))
		if bear.position.x>7.8: crests.x=maxf(crests.x,bear.position.y)
		else: crests.y=maxf(crests.y,bear.position.y)
		depth=maxf(depth,bear.pelt.wading)
		if bear.pelt.wading>.04: wet_feet=maxf(wet_feet,absf(bear.pelt.position.y))
		spray = spray or field.tide.spray.multimesh.visible_instance_count>0
		if bear.position.x<5.38: break
		await physics_frame
	check(bear.position.x<5.38 and crests.x>.265 and crests.y>.265 and depth>.11 and spray and wet_feet<.001 and stride<.06,
		"A pursuing bear climbs both rims without sinking through the pan (%s, %.2f wet, %.2fm step)" % [str(crests),depth,stride])
	check(contacts>60 and error<.06, "%d planted paws stay within %.3fm of the pan surface" % [contacts,error])
	bear.queue_free()

func run() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	app=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	game=app._village
	menu=app._menu
	await enter(["river","ridge","harbour","pass","pine","cove"],4)
	var night=game._night
	check(night.district=="flats","The salt works are open")
	night._started=false
	var field=night.field
	var keeper=game._player
	field.stage=2
	for pool in field._water: pool.position.y=.198
	for side in [1.,-1.]:
		var pump := Vector3(4.8+4.5*side,0,24.2)
		var kiln := Vector3(4.8,0,25.23)
		await traverse(keeper,field,pump,kiln)
		await traverse(keeper,field,kiln,pump)
		var pan: Vector3=Works.PANS[1 if side>0. else 0]
		await traverse(keeper,field,pan+Vector3.BACK*3.47,pan+Vector3.FORWARD*3.32)
	keeper.position=Vector3(4.81,0.,18.26)
	for i in 60:
		field.tide.advance(1./60.,field.world._channel,0.,4.)
		await physics_frame
	check(field.tide.wakes.multimesh.visible_instance_count==0,"Footprints in brine fade away")
	await pursuit(field)
	await finish()
