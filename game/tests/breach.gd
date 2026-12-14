extends "res://tests/journey.gd"
## Cross the collapsed gates in both directions and check planted paws
## against the actual collision surface, including the bridge ramp.
const Ursid := preload("res://raids/night/pack/ursid.gd")
const Ground := preload("res://world/footing.gd")
var keeper
var probe := PhysicsRayQueryParameters3D.new()

func run() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	app=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading":
		await process_frame
	game=app._village
	menu=app._menu
	menu._continue_story()
	for i in 12: await physics_frame
	keeper=game._player
	game.set_physics_process(false)
	var barrier=game._night.posts
	barrier.process_mode=Node.PROCESS_MODE_ALWAYS
	keeper.active=true
	keeper.process_mode=Node.PROCESS_MODE_ALWAYS
	probe.collision_mask=Ground.STEP|1
	var watch:= {"gate":45,"river":55}
	barrier.sync(watch)
	for i in 18:await physics_frame
	barrier.sync({"gate":0,"river":0})
	for t in 16: await physics_frame
	var board:Node3D=barrier._slats[3]
	check(board.rotation.x<-.55 and board.position.z<-.06,"The first timber falls toward the village")
	for t in 119: await physics_frame
	for post in ["gate","river"]:
		var marks=barrier._falls[post]
		check(marks._support.collision_layer==Ground.STEP,post+" debris provides footing")
		var parent=marks._pieces[0].get_parent()
		var direction:Vector3=-parent.global_basis.z
		var distance:=3.5 if post=="gate" else 1.68
		for i:float in [-.54,0.,.54]:
			var center:Vector3=parent.to_global(Vector3.RIGHT*i)
			center.y=0.
			var start=center-direction*2.7
			var finish=center+direction*distance
			await walk_lane(post,start,finish)
			await walk_lane(post,finish,start)
			keeper.position=Vector3(0,0,1.88)
			await herd(post,start,Vector3(8.42,0,1.96) if post=="river" else finish)
	barrier.sync({"gate":100,"river":100})
	for t in 4:await physics_frame
	check(barrier._falls.is_empty() and barrier._river_body.collision_layer==1,"Repair clears the debris and closes the lane")
	await finish()

func walk_lane(post:String, start: Vector3, end: Vector3):
	var direction := start.direction_to(end)
	keeper.position=start+Vector3.UP*.36
	keeper.velocity=Vector3.ZERO
	keeper.set_view(atan2(-direction.x,-direction.z),0.,true)
	for i in 20: await physics_frame
	keeper.touch_input=Vector2.UP
	var span := start.distance_to(end)
	var high:=-INF
	var stride:=0.
	var rise:=0.
	var contacts:=0
	var left:=0.
	for frame in 130:
		var step:Vector3=keeper.position
		await physics_frame
		var at:Vector3=keeper.position
		stride=maxf(stride,absf(at.y-step.y))
		probe.from=Vector3(at.x,.8,at.z)
		probe.to=Vector3(at.x,-.1,at.z)
		var hit: Dictionary=game.get_world_3d().direct_space_state.intersect_ray(probe)
		if not hit.is_empty() and hit.collider.collision_layer==Ground.STEP:
			rise=maxf(rise,hit.position.y-at.y)
			contacts+=1
			high=maxf(high,at.y)
		left=(at-start).dot(direction)
		if left>=span-.23: break
	keeper.touch_input=Vector2.ZERO
	check(left>=span-.24 and contacts>7 and high>.105 and stride<.115 and rise<.022,
		"Walk over %s rubble from %s (%.2fm rise, %.3fm largest step)" % [post,str(start),high,stride])

func herd(post:String, start:Vector3, end:Vector3):
	await physics_frame
	var bear := Ursid.new()
	game.add_child(bear)
	bear.deploy(54,"grizzly",post,2,start+Vector3.UP*(.189 if post=="river" else .018),start.direction_to(end),0)
	var stride:=0.
	var high:=0.
	var contacts:=0
	var drift:=0.
	var slip=0.
	for frame in 240:
		var old := bear.position
		bear.travel_to(end,4.,1./60.,true)
		var fur:=bear.pelt
		fur.tick_pose(1./60.,bear.position+Vector3(0,1,1.5),true,true)
		for index in 4:
			if fur._foot_load[index]<.99:continue
			var foot := fur._skeleton.global_transform * fur._skeleton.get_bone_global_pose(fur._legs[index].paw)
			var sole := foot*Vector3(0,-fur._legs[index].anchor.y,-.10)
			probe.from=Vector3(sole.x,.81,sole.z)
			probe.to=Vector3(sole.x,-.04,sole.z)
			var hit: Dictionary=game.get_world_3d().direct_space_state.intersect_ray(probe)
			if not hit.is_empty() and hit.collider.collision_layer==Ground.STEP:
				var error:float=absf(sole.y-hit.position.y-.018)
				drift=maxf(drift,error)
				contacts+=1
				slip+=error
		stride=maxf(stride,absf(bear.position.y-old.y))
		high=maxf(high,bear.position.y)
		if bear.position.distance_to(end)<.28:break
	check(bear.position.distance_to(end)<.29 and high>.12 and stride<.086,
		"Bear crosses %s debris from %s" % [post,str(start)])
	check(contacts>12 and drift<.06 and slip/maxi(1,contacts)<.012,
		"%d planted paws follow the boards with %.3fm peak drift" % [contacts,drift])
	bear.queue_free()
