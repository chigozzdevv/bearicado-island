extends SceneTree
## Walk, steer, interact and choose continuously from Start Game to the hearing.
const Navigation := preload("res://outpost/navigation.gd")
var nav := Navigation.new()
var island
var village
var player
var campaign
var chapter
var started_at := 0
var last_mark := 0
var ticks := 0
var failed := false
var previous_position := Vector3.ZERO
var previous_helm := false
var monitoring := false

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	physics_frame.connect(count_frame)
	voyage.call_deferred()

func count_frame() -> void:
	ticks += 1
	if not monitoring or failed or not is_instance_valid(player): return
	# The game aligns the player with the helm on boarding and with the pier
	# on disembarking. Every other frame must follow continuous movement.
	if player.at_helm==previous_helm:
		ensure(player.position.distance_to(previous_position) < 1.25,"unexpected position jump")
	previous_position=player.position
	previous_helm=player.at_helm

func ensure(condition: bool, description: String) -> bool:
	if not condition and not failed:
		failed = true
		printerr("FAIL ", description, " · ", campaign.id, " · ", player.position)
		quit(1)
	return condition

func mark(label: String) -> void:
	print("VOYAGE ",label,"  +",snappedf((ticks-last_mark)/60.0,0.01)," s   total ",snappedf((ticks-started_at)/60.0,0.01)," s")
	last_mark=ticks

func pause_frames(count: int) -> void:
	for i in count: await physics_frame

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func face(at: Vector3) -> void:
	var offset: Vector3=at-player.position
	player.set_view(atan2(-offset.x,-offset.z),-0.11)

func walk(at: Vector3, tolerance := 0.45, routed := true, pace := 0.78) -> bool:
	nav.reset()
	# The eastern entrance is the way in from the pier. Its detour is
	# longer than the direct distance to the hall or the harbour.
	# Keep a separate stall detector so distance cannot conceal a blocked lane.
	var start: Vector3 = player.position
	var timeout := 1800 if routed else 1200
	for frame in timeout:
		if frame > 0 and frame % 180 == 0:
			if not ensure(start.distance_to(player.position)>0.2,"blocked en route to "+str(at)): return false
			start = player.position
		var feet := Vector2(player.position.x,player.position.z)
		if feet.distance_to(Vector2(at.x,at.z)) < tolerance:
			player.touch_input=Vector2.ZERO
			await physics_frame
			return true
		var next := at
		if routed:
			nav.advance(1.0/60,village.get_world_3d().direct_space_state,player.position,at)
			next=Vector3(nav.next_point.x,0,nav.next_point.y)
		face(next)
		player.touch_input=Vector2(0,-pace)
		await physics_frame
	player.touch_input=Vector2.ZERO
	return ensure(false,"walking to "+str(at)+" via "+str(nav.next_point))

func follow(points: Array, tolerance := 0.37) -> bool:
	for point: Vector3 in points:
		if not await walk(point,tolerance,false): return false
	return true

func use(stage: String) -> bool:
	key(KEY_E)
	return ensure(chapter.stage==stage,"expected "+stage+" after interacting; found "+chapter.stage)

func await_chapter(expected: String) -> bool:
	for i in 440:
		if campaign.id==expected:
			chapter=campaign.active_chapter
			mark(expected)
			return true
		await physics_frame
	return ensure(false,"chapter did not advance to "+expected)

func investigate() -> bool:
	if not await walk(chapter.destination(),0.66) or not use("talk"): return false
	key(KEY_1)
	await pause_frames(95)
	key(KEY_3)
	if not await walk(chapter.destination(),0.65) or not use("rake"): return false
	if not await walk(chapter.destination(),0.34) or not use("chart"): return false
	if not await follow([Vector3(-14.2,0,-3.75),Vector3(-10.6,0,-3.75),Vector3(-9.15,0,-3.15),Vector3(-8.94,0,0.2),Vector3(-9.06,0,5.4),Vector3(-7.65,0,6.48),Vector3(-4.1,0,6.52)]): return false
	if not await walk(chapter.destination(),0.52) or not use("identify"): return false
	key(KEY_2)
	if not await walk(chapter.destination(),0.38) or not use("tune"): return false
	for i in 6:
		key(KEY_3)
		await pause_frames(5)
	await pause_frames(25)
	key(KEY_2)
	if not ensure(chapter.stage=="decide","Runa answered"): return false
	key(KEY_1)
	return await await_chapter("crossing")

func turn_wheel(until: String) -> bool:
	for i in 2500:
		if chapter.stage==until:
			player.touch_input=Vector2.ZERO
			return true
		if chapter.stage=="slip":
			player.touch_input=Vector2.ZERO
			await pause_frames(60)
			key(KEY_E)
		if not ensure(chapter.stage=="winding","turning capstan"): return false
		var radial:=Vector2(player.position.x-chapter.DRUM.x,player.position.z-chapter.DRUM.z)
		var ahead:=radial.angle()+0.42
		face(chapter.DRUM+Vector3(cos(ahead),0,sin(ahead))*1.50)
		player.touch_input=Vector2(0,-0.84) if chapter.tension<79.0 else Vector2.ZERO
		await physics_frame
	return ensure(false,"capstan did not reach "+until)

func rescue() -> bool:
	if not await walk(chapter.SIGNAL+Vector3(-0.44,0,0.73),0.45) or not use("rig_choice"): return false
	key(KEY_1)
	if not await follow([Vector3(10.7,0,-11.55),Vector3(10.9,0,-14.7),Vector3(7.65,0,-16.5)]): return false
	if not await walk(chapter.destination(),0.37,false) or not use("pushing"): return false
	if not await walk(Vector3(9.77,0,-19.53),0.18,false) or not use("release"): return false
	if not await walk(Vector3(9.2,0,-17.98),0.33,false) or not use("outbound"): return false
	for i in 1500:
		if chapter.stage=="winding": break
		await physics_frame
	if not use("winding") or not await turn_wheel("snag"): return false
	if not await walk(chapter.GUIDE+Vector3.BACK*0.72,0.37,false) or not use("guide"): return false
	if not await walk(chapter.CLEAT+Vector3(0.12,0,-0.04),0.32,false) or not use("winding"): return false
	if not await follow([Vector3(12.55,0,-20.75),Vector3(10.50,0,-17.1)]): return false
	if not use("winding") or not await turn_wheel("landed"): return false
	if not await walk(chapter.NEAR+Vector3(-1.12,0,0.26),0.65,false) or not use("escort"): return false
	if not await follow(chapter.ESCORT_ROUTE,0.68): return false
	for i in 1500:
		if chapter._escort_index==chapter.ESCORT_ROUTE.size():break
		await physics_frame
	if not use("done"): return false
	return await await_chapter("provisions")

func haul() -> bool:
	if not await walk(chapter.destination(),1.65) or not use("quotes"): return false
	key(KEY_3)
	key(KEY_1)
	if not await walk(chapter.destination(),1.75) or not use("haul"): return false
	if not await walk(Vector3(-20.9,0,25.25),0.27,false,0.65):return false
	for i in 180:
		if chapter.action(player.position)=="SET DOWN": break
		await physics_frame
	if not use("receipt") or not use("done"): return false
	return await await_chapter("pilot")

func sail_course(points: Array) -> bool:
	for i in points.size():
		var target: Vector2=points[i]
		var docking := i==points.size()-1
		var reached := false
		for frame in 2700:
			var hull: CharacterBody3D=chapter.inlet.boat
			var offset := target-Vector2(hull.position.x,hull.position.z)
			if (docking and not chapter.action(player.position).is_empty()) or (not docking and offset.length()<3.3):
				reached=true
				break
			var error := angle_difference(hull.rotation.y,atan2(-offset.x,-offset.y))
			var ahead := Vector2(-sin(hull.rotation.y),-cos(hull.rotation.y))
			var pace := clampf(offset.length()*0.22,1.1,6.1) if docking else 6.4
			pace=lerpf(pace,2.3,smoothstep(0.35,1.8,absf(error)))
			var throttle:=clampf((pace-chapter._velocity.dot(ahead))*0.44+pace*0.10,-0.88,1.0)
			player.touch_input=Vector2(clampf(-error*2.6,-1,1),-throttle)
			await physics_frame
		if not ensure(reached,"launch at "+str(chapter.inlet.boat.position)+" seeking "+str(target)):return false
	player.touch_input=Vector2.ZERO
	return true

func pilotage() -> bool:
	if not await walk(chapter.PIER,2.25) or not use("castoff"): return false
	await pause_frames(190)
	var courses: Array = [
		[Vector2(-37,72),Vector2(-53,93),Vector2(-62,104.5)],
		[Vector2(-55,117),Vector2(-76,134),Vector2(-99,141),Vector2(-125.5,150)]]
	for n in 2:
		if not await sail_course(courses[n]) or not use("align_first" if n==0 else "align_second"):return false
		for i in 250:
			if chapter._green: break
			await physics_frame
		if not use("second" if n==0 else "decision"):return false
		if n==0:
			player.touch_input=Vector2(0,1)
			await pause_frames(105)
			player.touch_input=Vector2.ZERO
	key(KEY_1)
	if not await sail_course([Vector2(-137,145),Vector2(-142,122),Vector2(-156.5,100.5)]) or not use("home"):return false
	player.touch_input=Vector2(0,1)
	await pause_frames(148)
	player.touch_input=Vector2.ZERO
	if not await sail_course([Vector2(-139,82),Vector2(-111,71),Vector2(-87,68),Vector2(-57,51.5),Vector2(-36,45)]) or not use("docking"):return false
	return await await_chapter("ferry")

func land_ferry() -> bool:
	var mission=village._mission
	var raid=village._director
	if not await walk(mission.approach_point(raid),0.60):return false
	key(KEY_E)
	if not ensure(mission.stage=="carry","recover ferry lens"):return false
	if not await walk(mission.approach_point(raid),0.55):return false
	key(KEY_E)
	if not ensure(mission.stage=="inbound","light Kestrel's approach"):return false
	for i in 4500:
		if raid.target_post=="pier" and (raid.phase=="charge" or village._bear.windup>0):break
		await physics_frame
	key(KEY_E)
	for i in 950:
		if mission.stage=="moor":break
		await physics_frame
	if not ensure(mission.stage=="moor","Kestrel came alongside"):return false
	if not await walk(mission.approach_point(raid),0.60):return false
	key(KEY_E)
	if not ensure(mission.stage=="secured","tie the bow line"):return false
	return await await_chapter("hearing")

func hearing() -> bool:
	if not await walk(chapter.destination(),1.85) or not use("clinic"):return false
	if not await walk(chapter.destination(),1.85) or not use("meet"):return false
	if not await walk(chapter.destination(),1.85) or not use("listen"):return false
	if not use("record"):return false
	key(KEY_2)
	if not await await_chapter("complete"):return false
	return ensure(village._finished and village._hud._outcome.text=="Two names on the watch","public hearing ending")

func voyage() -> void:
	island=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(island)
	var boot_deadline := Time.get_ticks_msec()+45000
	while island._booting:
		if Time.get_ticks_msec()>boot_deadline:
			printerr("FAIL island did not boot")
			quit(1)
			return
		await process_frame
	village=island._village
	island.open_raid({"encounter":"gate_and_river","mode":"training","mission":"second_light"})
	await physics_frame
	player=village._player
	campaign=village._campaign
	chapter=campaign.active_chapter
	previous_position=player.position
	monitoring=true
	started_at=ticks
	last_mark=ticks
	if not await investigate(): return
	if not await rescue(): return
	if not await haul(): return
	if not await pilotage(): return
	if not await land_ferry(): return
	if not await hearing(): return
	monitoring=false
	var records: Dictionary = campaign.history
	if not ensure(records.crossing.token=="brass_shoe_tag" and records.provisions.supplies==3,"the rescue evidence and freight arrived"): return
	if not ensure(records.pilot.watch_roll and records.pilot.lights==2 and records.pilot.groundings==0,"both lights and the recovered roll survived the passage"): return
	if not ensure(records.ferry.cargo==3 and records.hearing.public and records.hearing.register_recovered,"all cases and testimony reached the public hearing"): return
	print("PASS ",records)
	island.queue_free()
	await pause_frames(8)
	quit()
