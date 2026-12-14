extends SceneTree
## Sprint at the outer shelf, take a push, and turn inland again.
const Winter := preload("res://outpost/winter.gd")
const Keeper := preload("res://characters/defender/defender.gd")
const Land := preload("res://outpost/geography.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hz := 60
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hz="): hz=clampi(arg.substr(5).to_int(),30,120)
	Engine.physics_ticks_per_second = hz
	var scale := hz/60.
	var island := Winter.new()
	var person := Keeper.new()
	root.add_child(island)
	root.add_child(person)
	var failures := 0
	var returned := 0
	var count := 0
	var lowest := 0.
	var longest := 0.
	var fastest := 0.
	var samples := 336 if "--sweep" in OS.get_cmdline_user_args() else 16
	await physics_frame
	for i in samples:
		var angle := TAU*i/samples
		var forward := Vector3(cos(angle),0,sin(angle))
		var edge := Land.shore_point(angle,0,-.37)
		var start := edge-forward*2.33
		# Start in the open. Several coast sectors run right through the
		# quarry and the ridge, where a capsule would start inside bedrock.
		for scan in 15:
			var ray := PhysicsRayQueryParameters3D.create(start+Vector3.UP*13.,start-Vector3.UP,1)
			var floor_hit := island.get_world_3d().direct_space_state.intersect_ray(ray)
			if not floor_hit.is_empty() and floor_hit.position.y<.03: break
			start -= forward*.65
		person.active = false
		person.velocity = Vector3.ZERO
		person.position = start + Vector3.UP*.43
		person.set_view(atan2(-forward.x,-forward.z))
		for q in ceili(17*scale): await physics_frame
		if person.position.distance_to(start)>.72 or not person.is_on_floor(): continue
		count+=1
		person.active = true
		person.touch_input = Vector2.UP
		var gap := 0.
		var low := 0.
		var dock := false
		for frame in ceili(92*scale):
			if frame==ceili(19*scale): person._impulse=forward*4.8
			var before := person.position
			await physics_frame
			if person.position.y<low: dock=person.footing=="boards"
			low=minf(low,person.position.y)
			gap=maxf(gap,before.distance_to(person.position))
			if low< -1.5: break
		person.touch_input = Vector2.ZERO
		for f in ceili(7*scale): await physics_frame
		if person.position.y<low: dock=person.footing=="boards"
		low = minf(low,person.position.y)
		longest = maxf(longest,gap)
		lowest = minf(lowest,low)
		fastest = maxf(fastest,person.position.distance_to(start))
		if low < (-1.02 if dock else -.6) or gap>.30/scale or not person.is_on_floor():
			print("Drop ",i," ",person.position," step ",gap," low ",low)
			failures+=1
		else:
			var before := person.position
			person.touch_input = Vector2.DOWN
			for frame in ceili(28*scale): await physics_frame
			if (before-person.position).dot(forward)>.65: returned+=1
		person.touch_input = Vector2.ZERO
	var safe := count>samples*.69 and returned>count*.87 and fastest>1.3 and failures==0
	print("PASS" if safe else "FAIL"," Footing at ",hz," Hz, ",count," shoreline approaches, drops ",failures,", returns ",returned,", low ",lowest,", longest step ",longest)
	person.queue_free()
	island.queue_free()
	for i in 3: await process_frame
	quit(0 if safe else 1)
