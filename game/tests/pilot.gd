extends SceneTree
## Traverse the live winter world in the real launch, using only the normal left-stick and interaction after boarding.
const Pilot := preload("res://story/pilot/pilot.gd")
const Winter := preload("res://outpost/winter.gd")
const Defender := preload("res://characters/defender/defender.tscn")
const SEA := -2.06
var sea := Node3D.new()
var chapter := Pilot.new()
var player=Defender.instantiate()
var result:Dictionary
var frames := 0
var outward_frames := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func tick() -> void:
	await physics_frame
	chapter.advance(1.0/60,player)
	frames+=1

func check(value:bool,label:String) -> void:
	if value: print("PASS ",label)
	else:
		failures+=1
		printerr("FAILED ",label," stage=",chapter.stage," boat=",chapter.inlet.boat.position," velocity=",chapter._velocity)

func use() -> bool: return chapter.interact(player.position)

func wait_stage(wanted:String,limit:int=600) -> bool:
	for frame in limit:
		if chapter.stage==wanted: return true
		await tick()
	return chapter.stage==wanted

## Course-keeping uses the actual yaw, water-relative speed and bearing. Rock contact physically limits the hull's travel.
func steer_toward(target:Vector2, careful:bool) -> float:
	var hull:CharacterBody3D=chapter.inlet.boat
	var here:=Vector2(hull.position.x,hull.position.z)
	var to:=target-here
	var error:=angle_difference(hull.rotation.y,atan2(-to.x,-to.y))
	var helm:=clampf(-error*2.6,-1.0,1.0)
	var pace:=clampf(to.length()*.22,1.1,6.1) if careful else 6.4
	pace=lerpf(pace,2.3,smoothstep(.35,1.8,absf(error)))
	var ahead:=Vector2(-sin(hull.rotation.y),-cos(hull.rotation.y))
	var speed:=chapter._velocity.dot(ahead)
	var throttle:=clampf((pace-speed)*.44+pace*.10,-.88,1.0)
	player.touch_input=Vector2(helm,-throttle)
	return to.length()

func leg(to:Vector2, task:bool=false, max_ticks:int=2600) -> bool:
	for frame in max_ticks:
		var distance:=steer_toward(to,task)
		var reached:bool=(not chapter.action(player.position).is_empty()) if task else distance<3.3
		if reached:
			player.touch_input=Vector2.ZERO
			return true
		await tick()
	player.touch_input=Vector2.ZERO
	return false

func light() -> bool:
	if not use() or chapter.stage not in ["align_first","align_second"]: return false
	if not use() or not chapter._bent_guide: return false
	for i in 400:
		if chapter._green: return use()
		await tick()
	return false

func back_away(frames_to_reverse:int) -> void:
	player.touch_input=Vector2(0,1)
	for i in frames_to_reverse: await tick()
	player.touch_input=Vector2.ZERO

func voyage(recover:bool, inspect_wreck:bool) -> bool:
	if recover:
		# Strike the charted inner rock, reverse and rejoin the navigable eastern shoulder.
		for i in 1600:
			steer_toward(Vector2(-48,74),false)
			await tick()
			if chapter._groundings>0: break
		check(chapter._groundings==1,"Native hull grounds on the charted granite")
		var impact:Vector3=chapter.inlet.boat.position
		await back_away(225)
		check(impact.distance_to(chapter.inlet.boat.position)>3.5,"Reverse thrust frees the hull")
	for waypoint in [Vector2(-34,67),Vector2(-37,83),Vector2(-51,99),Vector2(-61,110.5)]:
		if not await leg(waypoint,waypoint.y>100):
			check(false,"Reach the inner can via the reef passage")
			return false
	check(light_contact_available() and await light(),"Wait out a mistimed contact and light the inner can")
	if chapter.stage!="second": return false
	await back_away(105)
	for waypoint in [Vector2(-54,120),Vector2(-76,134),Vector2(-99,141),Vector2(-125.5,150)]:
		if not await leg(waypoint,waypoint.x < -120):
			check(false,"Reach the outer cone around the centre shoal")
			return false
	check(light_contact_available() and await light(),"Light the outer conical mark")
	if chapter.stage!="decision": return false
	check(chapter.choices().size()==2,"Both passages offered at the outer mark")
	chapter.choose(0 if inspect_wreck else 1)
	var course:Array[Vector2]=[]
	if inspect_wreck:
		for waypoint in [Vector2(-137,145),Vector2(-142,122),Vector2(-156.5,100.5)]:
			if not await leg(waypoint,waypoint.y<105):
				check(false,"Reach and slow alongside the wreck")
				return false
		check(use() and chapter.stage=="home" and not chapter.inlet._book.visible,"Retrieve the watch roll from its open locker")
		await back_away(148)
		course.assign([Vector2(-139,82),Vector2(-111,71),Vector2(-87,68),Vector2(-57,51.5),Vector2(-36,45)])
	else:
		check(chapter.stage=="home" and chapter.inlet._book.visible,"Early-return passage leaves the wreck's roll aboard")
		await back_away(148)
		course.assign([Vector2(-108,140),Vector2(-86,138),Vector2(-73,115),Vector2(-53,94),Vector2(-39,78),Vector2(-36,45)])
	for waypoint in course:
		if not await leg(waypoint,waypoint==course.back()):
			check(false,"Pilot the narrows and return to the landing")
			return false
	check(use() and await wait_stage("done"),"Moor and step ashore after the docking approach")
	return chapter.stage=="done"

func light_contact_available() -> bool: return chapter.action(player.position)=="SERVICE LIGHT"

func run() -> void:
	root.add_child(sea)
	sea.add_child(Winter.new())
	sea.add_child(chapter)
	sea.add_child(player)
	player.position=chapter.PIER
	player.active=true
	chapter.completed.connect(func(v): result=v)
	chapter.transmission.connect(func(_speaker,line):
		if line.begins_with("That"): print("Rock contact ",chapter.inlet.boat.position," · ",chapter.stage))
	chapter.begin()
	await tick()
	check(not chapter.interact(Vector3.ZERO),"Cannot board remotely")
	check(use() and chapter.at_helm(),"Board from the real pier")
	check(await wait_stage("first") and chapter.inlet.boat.position.distance_to(chapter.DEPART)<.25,"Cast off into navigable water")
	var finished:=await voyage(true,true)
	check(finished and not chapter.at_helm() and result.get("lights")==2 and result.get("watch_roll")==true and result.get("early_return")==false,"Normal control voyage publishes both lights and the recovered roll")
	check(player.position.distance_to(chapter.entry_position())<1.0,"Player returned to the dock")
	check(chapter._groundings==1,"All other actual chart corridors have free hull clearance")
	print("Piloted ",snappedf(chapter._room,0.1)," metres in ",snappedf(frames/60.0,0.1)," simulated seconds; groundings ",chapter._groundings)
	outward_frames=frames
	sea.remove_child(chapter)
	chapter.free()
	result.clear()
	chapter=Pilot.new()
	sea.add_child(chapter)
	chapter.completed.connect(func(v): result=v)
	player.position=chapter.PIER
	chapter.begin()
	await tick()
	if use() and await wait_stage("first") and await voyage(false,false):
		check(result.get("early_return")==true and result.get("watch_roll")==false and chapter._groundings==0,"Direct return carries both lights home on an entirely clear course")
	else:
		check(false,"Finish the direct return by ordinary helm control")
	print("Direct passage ",snappedf(chapter._room,.1)," metres in ",snappedf((frames-outward_frames)/60.,.1)," seconds; groundings ",chapter._groundings)
	sea.queue_free()
	await process_frame
	await create_timer(.25).timeout
	quit(1 if failures else 0)
