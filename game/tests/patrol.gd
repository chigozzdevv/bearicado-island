extends SceneTree
## Exercise both priority routes with the normal walking, helm and cargo controls in the winter island.
const Shift:=preload("res://story/patrol/patrol.gd")
const Winter:=preload("res://outpost/winter.gd")
const Defender:=preload("res://characters/defender/defender.tscn")
var world:=Node3D.new()
var player=Defender.instantiate()
var run:Shift
var tested:=0
var failures:=0
var frames:=0
var summary:Dictionary
func _initialize(): exercise.call_deferred()

func tick() -> void:
	await physics_frame
	run.advance(1./60,player)
	frames+=1

func check(ok:bool,label:String) -> bool:
	tested+=1
	if ok:print("PASS ",label)
	else:
		failures+=1
		printerr("FAILED ",label," stage=",run.stage," boat=",run.inlet.boat.position," netter=",run.aid.netter.position," player=",player.position," action=",run.action(player.position))
	return ok

func wait_for(expect:String,max_ticks:int) -> bool:
	for i in max_ticks:
		if run.stage==expect:return true
		await tick()
	return run.stage==expect

func step(goal:Vector3,range_m:float) -> bool:
	for i in 500:
		var d:=Vector2(goal.x-player.position.x,goal.z-player.position.z)
		if d.length()<range_m:
			player.touch_input=Vector2.ZERO
			return true
		player.set_view(atan2(-d.x,-d.y),-.06)
		player.touch_input=Vector2(0,-.66)
		await tick()
	return false

func use() -> bool:return run.interact(player.position)

func steer(to:Vector2,close:bool,speed_cap:float=5.65) -> float:
	var vessel:CharacterBody3D=run.inlet.boat
	var here:=Vector2(vessel.position.x,vessel.position.z)
	var diff:=to-here
	var yaw:=vessel.rotation.y
	var err:=angle_difference(yaw,atan2(-diff.x,-diff.y))
	var pace:=clampf(diff.length()*.22,1.1,speed_cap) if close else speed_cap
	pace=lerpf(pace,2.2,smoothstep(.35,1.8,absf(err)))
	var speed:=run._velocity.dot(Vector2(-sin(yaw),-cos(yaw)))
	player.touch_input=Vector2(clampf(-2.65*err,-1,1),-clampf((pace-speed)*.46+.103*pace,-.87,1))
	return diff.length()

func leg(to:Vector2,accept:bool=false,max_ticks:int=2500) -> bool:
	for i in max_ticks:
		var d:=steer(to,accept,4.4 if run.stage=="tow" else 5.65)
		if (d<3.4 and not accept) or (accept and not run.action(player.position).is_empty()):
			player.touch_input=Vector2.ZERO
			return true
		await tick()
	return false

func reverse(seconds:float) -> void:
	player.touch_input=Vector2(0,1)
	for i in roundi(seconds*60):await tick()
	player.touch_input=Vector2.ZERO

func kelp() -> bool:
	if run.served.is_empty():
		for w in [Vector2(-51,51),Vector2(-70,59)]:
			if not await leg(w):return false
	else:
		for w in [Vector2(-133,143),Vector2(-113,128),Vector2(-91,104),Vector2(-75,79)]:
			if not await leg(w):return false
	var dst:=run.coast_target()
	if not await leg(Vector2(dst.x+3.4,dst.z+3.2),true) or not use():return false
	if not check(run.stage=="sling","Medicine case hanging on the actual working rail"):return false
	player.touch_input=Vector2(1,0)
	for i in 90:await tick()
	check(run.hook.x<.2 and run._mistakes>0,"Low-running trolley hits the gunwale and preserves the chest")
	player.touch_input=Vector2(0,-1)
	for i in 115:await tick()
	player.touch_input=Vector2(1,0)
	for i in 190:await tick()
	player.touch_input=Vector2(0,1)
	for i in 170:await tick()
	player.touch_input=Vector2.ZERO
	if not check(use() and run.aid._landed.visible,"Raise, trolley, lower and release Edda's case onto rollers"):return false
	await reverse(1.75)
	return true

func watch() -> bool:
	if run.served.is_empty():
		for w in [Vector2(-40,73),Vector2(-67,100),Vector2(-87,117),Vector2(-110,131),Vector2(-131,139)]:
			if not await leg(w):return false
	else:
		for w in [Vector2(-77,78),Vector2(-88,106),Vector2(-110,127),Vector2(-130,131)]:
			if not await leg(w):return false
	var spot:=run.aid.netter.position
	if not await leg(Vector2(spot.x+5.1,spot.z+2.2),true) or not use():return false
	if not check(run.stage=="tow" and run.aid.tether.visible,"A physical tow joins two independent hulls"):return false
	var start:=run.aid.netter.position
	if not await leg(Vector2(-140.5,148.8)): return false
	if not await leg(Vector2(-130,158),true):return false
	if not check(start.distance_to(run.aid.netter.position)>9 and use(),"Netter follows the player into Outer Watch"):return false
	player.touch_input=Vector2.ZERO
	for i in 20:await tick()
	check(run.stage=="transfer" and run._arrival<.01,"Patient waits when no one hauls the line")
	player.touch_input=Vector2(0,1)
	for i in 205:await tick()
	player.touch_input=Vector2.ZERO
	check(run.patients==1 and run.aid.person_nils.get_parent()==run.inlet.deck,"Nils crosses the moving gangway and boards the relief boat")
	await reverse(2.2)
	return true

func trip(which:int) -> bool:
	run=Shift.new()
	world.add_child(run)
	run.completed.connect(func(v):summary=v)
	run.configure({"serial":which,"dispatch":which+1})
	run.begin()
	summary={}
	player.position=run.entry_position()
	player.active=true
	await tick()
	var start_adrift:=run.aid.netter.position
	if not check(use() and run.choices().size()==2,"Both named dispatches available on the physical west jetty"):return false
	run.choose(which)
	await tick()
	if not check(run.stage=="carry" and run.aid.carried.visible,"Carry the selected relief chest"):return false
	if not check(await step(run.PIER,1.47) and use() and run.aid.deck_crate.visible,"Walk the chest down the actual graded pier and secure it aboard"):return false
	if not check(use() and await wait_for("outbound",360),"Cast off into the relief route"):return false
	if which==0:
		if not await kelp():return check(false,"Complete Kelp House first")
		for i in 126:await tick()
		check(start_adrift.distance_to(run.aid.netter.position)>.6,"The ebb physically carries the delayed netter off its earlier bearing")
		if not await watch():return check(false,"Complete the delayed drifting ship rescue")
	else:
		if not await watch():return check(false,"Complete the netter first")
		check(run.coast_target()==run.DEEP and run.aid._low_lamp.visible,"Second call redirects to the alternate low-tide quay")
		if not await kelp():return check(false,"Reach the lower Kelp House steps")
	var back:Array=[Vector2(-107,140),Vector2(-85,139),Vector2(-73,114),Vector2(-52,93),Vector2(-39,78),Vector2(-35,46)] if which==0 else [Vector2(-67,60),Vector2(-52,53),Vector2(-35,46)]
	for i in back.size():
		if not await leg(back[i],i==back.size()-1):return check(false,"Navigate loaded launch back to village")
	if not check(use() and await wait_for("handover",460) and not run.at_helm(),"Walk ashore with the patient"):return false
	if not check(use() and summary.get("patients")==1 and summary.get("deliveries")==2 and summary.get("serial")==which and summary.get("tide_cost")==which+1,"Dispatch ends on the jetty with patient and both deliveries recorded"):return false
	return true

func exercise() -> void:
	root.add_child(world)
	world.add_child(Winter.new())
	world.add_child(player)
	for variant in 2:
		var before:=frames
		check(await trip(variant),"Default controls complete the whole relief shift")
		print("Dispatch ",variant+1," ",run.first," ",snappedf(run._room,.1),"m · ",snappedf((frames-before)/60.0,.1),"s")
		world.remove_child(run)
		run.free()
		await tick_cleanup()
	world.queue_free()
	await process_frame
	await create_timer(.25).timeout
	print("Relief patrol checks ",tested," failures ",failures)
	quit(1 if failures else 0)

func tick_cleanup() -> void:
	await physics_frame
