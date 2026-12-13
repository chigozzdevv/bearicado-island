extends SceneTree
## Run the rescue with the defender's ordinary movement controller on the live winter collision mesh.
const Chapter := preload("res://story/crossing/crossing.gd")
const Winter := preload("res://outpost/winter.gd")
const DefenderScene := preload("res://characters/defender/defender.tscn")
var world := Node3D.new()
var cut := Chapter.new()
var player = DefenderScene.instantiate()
var fails := 0
var result := {}
var ticks := 0

func _initialize() -> void:
	go.call_deferred()

func check(ok: bool, text: String) -> void:
	if ok:
		print("PASS ", text)
	else:
		printerr("FAILED ",text," · ", cut.stage," · ",player.position)
		fails += 1

func tick() -> void:
	await physics_frame
	cut.advance(1.0/60,player)
	ticks+=1

func walk(goal: Vector3, reach: float = 0.34, frames: int=500) -> bool:
	for i in frames:
		var delta := Vector2(goal.x-player.position.x,goal.z-player.position.z)
		if delta.length()<reach:
			player.touch_input = Vector2.ZERO
			return true
		player.set_view(atan2(-delta.x,-delta.y),-0.08)
		player.touch_input = Vector2(0,-0.72)
		await tick()
	player.touch_input=Vector2.ZERO
	return false

func use() -> bool:
	return cut.interact(player.global_position)

func wait_for(phase: String, timeout: int) -> bool:
	for i in timeout:
		if cut.stage==phase: return true
		await tick()
	return cut.stage==phase

func push_wheel(next: String, yield_to_load: bool, limit: int) -> bool:
	for i in limit:
		if cut.stage == next:
			player.touch_input=Vector2.ZERO
			return true
		if cut.stage != "winding": return false
		var radial := Vector2(player.position.x-cut.DRUM.x,player.position.z-cut.DRUM.z)
		var theta := radial.angle() + 0.42
		var next_spot := cut.DRUM + Vector3(cos(theta),0,sin(theta))*1.50
		var diff := Vector2(next_spot.x-player.position.x,next_spot.z-player.position.z)
		player.set_view(atan2(-diff.x,-diff.y),-0.08)
		if yield_to_load and cut.tension>80:
			player.touch_input=Vector2.ZERO
		else:
			player.touch_input=Vector2(0,-0.84 if yield_to_load else -1.0)
		await tick()
	player.touch_input=Vector2.ZERO
	return false

func go() -> void:
	root.add_child(world)
	world.add_child(Winter.new())
	world.add_child(cut)
	world.add_child(player)
	player.position = Vector3(-4.3,0.08,-11.4)
	player.active = true
	cut.completed.connect(func(v): result=v)
	cut.configure({"signal":{"disclosure":"private"}})
	cut.begin()
	await tick()
	check(not use(),"Cannot answer the bell remotely")
	check(await walk(Vector3(-3.65,0,-12.2)) and await walk(Vector3(8.75,0,-11.7),0.5),"Walk from the north gate to Runa's signal")
	check(use() and cut.stage=="rig_choice","Runa answers from the severed bridge")
	cut.choose(0)
	check(await walk(Vector3(7.65,0,-16.5),0.38) and await walk(cut.destination(),0.38),"Reach the counterbalance from the north lane")
	check(use() and cut.stage=="pushing","Take physical ballast handle")
	check(use() and cut.stage=="pushing","Brake cannot seat outside the brass marks")
	check(await walk(Vector3(9.77,0,-19.53),0.18) and use() and cut.stage=="release","Push on the actual rail and chock the weight")
	check(await walk(Vector3(9.2,0,-17.98),0.34) and use(),"Release the empty carrier from the drum")
	check(await wait_for("winding",1200) and cut._boarding==1,"Empty cradle reaches Runa and she climbs aboard")
	check(use() and cut._gripping,"Take the capstan bar with the passenger aboard")
	# Force one gale at the beginning of the private crossing, then let the player choose their pace.
	cut._wind_clock = 4.12
	check(await push_wheel("slip",false,1200) and cut.slips==1,"Overwinding during a gust trips the mechanical catch")
	await wait_for("unused",42)
	check(use() and cut.stage=="winding","Dropped load can be recovered without resetting the chapter")
	check(await push_wheel("snag",true,1900),"Actual clockwise footsteps haul the passenger to the drowned spar")
	check(await walk(cut.GUIDE+Vector3(0,0,0.72),0.4) and use(),"Reach the snag's blue guide line")
	check(await walk(cut.CLEAT+Vector3(0.12,0,-0.04),0.33) and use() and cut._snag_cleared,"Walking up the bank clears the spar and belays the guy")
	check(await walk(Vector3(12.55,0,-20.75),0.36) and await walk(Vector3(10.50,0,-17.1),0.38) and use(),"Return to the drum past the ballast works")
	check(await push_wheel("landed",true,2200),"Land the cradle with the survivor")
	check(await walk(cut.NEAR+Vector3(-1.12,0,0.26),0.65) and use(),"Open the physical latch")
	for target: Vector3 in cut.ESCORT_ROUTE:
		check(await walk(target,0.72),"Escort path segment clears the scenery")
	check(await wait_for("done",0)==false,"Rescue waits for the survivor's testimony")
	for i in 1500:
		if cut._escort_index==cut.ESCORT_ROUTE.size(): break
		await tick()
	check(use() and result.get("token")=="brass_shoe_tag" and result.get("slips",0)>=1 and result.get("survivor")=="Runa","Runa hands over the signed shoe tag at the shelter")
	cut.retire()
	cut.configure({"signal":{"disclosure":"broadcast"}})
	cut.begin()
	check(cut.works._helper.visible and cut.slips==0 and cut.weight<0.1,"Public disclosure brings a brake tender and retry restores the works")
	player.position=cut.SIGNAL+Vector3.BACK*1.2
	use()
	cut.choose(1)
	check(cut.stage=="upper","Winter bypass sends the player to a separate working anchor")
	check(await walk(Vector3(10.7,0,-11.55),0.35) and await walk(Vector3(10.9,0,-14.7),0.32) and await walk(Vector3(6.3,0,-15.3),0.35) and await walk(cut.Sites.RAMP-Vector3.FORWARD*0.10,0.32),"Foot of the high approach is reachable")
	check(await walk(Vector3(5.75,2.19,-24.68),0.34) and await walk(cut.Sites.OVERLOOK,0.30),"Walk the real inclined catwalk onto the elevated shoe")
	check(player.position.y>1.9 and use() and cut._snag_cleared and cut.stage=="weight","High wire clears the wreck after physically setting its bypass")
	world.queue_free()
	await physics_frame
	print("Simulated rescue time ", snappedf(ticks/60.0,0.1)," seconds")
	quit(1 if fails else 0)
