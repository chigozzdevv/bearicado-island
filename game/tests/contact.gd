extends SceneTree
## Exercise the same taps used by touch and keyboard, with the live camera.
const Island := preload("res://outpost/island.tscn")
const Walker := preload("res://characters/visuals/crew.gd")
var app
var game
var player
var prep
var failures := 0
var prints: Array[Vector3] = []

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(result: bool, label: String) -> void:
	if not result: failures += 1
	print(("PASS " if result else "FAIL ")+label)

func run() -> void:
	app = Island.instantiate()
	root.add_child(app)
	while app._menu.page == "loading": await process_frame
	game = app._village
	app._menu._continue_story()
	player = game._player
	prep = game.preparation
	player.footstep.connect(func(at: Vector3): prints.append(at))
	await walk()
	await turn_wheel()
	await collect("timber",Vector3(-5.7,0.03,5.44),0.1)
	await collect("stock",Vector3(4.6,0.03,-0.21),-0.4)
	await collect("bell",Vector3(5.8,0.03,3.15),PI)
	await bridge_contact()
	await break_contact()
	await portage()
	await sled_contact()
	plant()
	for rate in [30,60,120]:
		gait(rate)
		running(rate)
	app.queue_free()
	for frame in 4: await process_frame
	OS.delay_msec(90)
	quit(1 if failures else 0)

func walk() -> void:
	player.position = Vector3(-1,0.03,7.05)
	player.set_view(0)
	for _i in 12: await physics_frame
	player.touch_input = Vector2(0,-0.80)
	var y_min := 10.0
	var y_max := 0.0
	var tilt := 0.0
	for tick in 70:
		await physics_frame
		if tick < 12: continue
		var y: float = player.view_camera().global_position.y-player.global_position.y
		y_min = minf(y_min,y)
		y_max = maxf(y_max,y)
		tilt = maxf(tilt,absf(player.view_camera().rotation.z))
	check(y_max-y_min>0.014 and y_max-y_min<0.060 and tilt<0.015,"Eye follows each weight shift without pitching the horizon")
	check(prints.size()>=2 and absf(prints[0].x-prints[1].x)>0.17,"Footfalls alternate across the line of travel")
	player.touch_input = Vector2.ZERO
	for i in 45: await physics_frame
	check(player.gait.offset.length()<0.002,"Weight settles back to centre when stopped")

func turn_wheel() -> void:
	var standing := Vector3(-1,0.01,6.42)
	var pivot := standing+Vector3(0,.92,-.722)
	var acquired := 0
	var drift := 0.0
	for stop in 8:
		player.reach.reset()
		player.position = standing
		player.velocity = Vector3.ZERO
		player.set_view(1.48 if stop%2 else -1.48)
		var handle := pivot + Vector3.RIGHT.rotated(Vector3.BACK,stop*TAU/8.)*.34
		for tick in 50:
			player.reach.pivot = pivot
			player.reach.stance = standing
			player.hold_point(handle,"grip")
			await physics_frame
		if player.reach.contact and player.view_camera().is_position_in_frustum(handle):
			acquired += 1
			var arm: Node3D = player._hands._arms[0]
			drift=maxf(drift,arm.to_global(player.reach.palm()).distance_to(handle))
	check(acquired==8 and drift<.015, "The hand can regain the stopped lift at %d/8 angles with %.4f m drift" % [acquired,drift])
	player.reach.reset()
	# A switch stopped at the far end of its arc can be outside the
	# view as the keeper turns back from defending the machine.
	player.set_view(-.54,-.1)
	var trip := standing+Vector3(.08,.98,-.77)
	for tick in 78:
		player.reach.pivot=standing+Vector3(-.69,.784,-1.067)
		player.reach.stance=standing
		player.hold_point(trip,"grip")
		await physics_frame
	check(player.reach.contact and player.view_camera().is_position_in_frustum(trip),"A distant trip lever returns to view after an interrupted pull")
	player.reach.reset()

func collect(key: String, start: Vector3, yaw: float) -> void:
	var item: Node3D = game._villagers._bell.cord if key=="bell" else prep._pickups[key]
	player.position = start
	player.set_view(yaw,-0.08)
	for frame in 12: await physics_frame
	var origin := item.global_transform
	check(prep._near==key,"Station ready "+key)
	if key=="timber":
		var blocker := StaticBody3D.new()
		var box := BoxShape3D.new()
		box.size=Vector3(2,2.1,0.08)
		var shape := CollisionShape3D.new()
		shape.shape = box
		blocker.add_child(shape)
		game.add_child(blocker)
		blocker.position=Vector3(-5.75,1,4.80)
		game._night.repair_held=true
		for i in 88: await physics_frame
		check(not prep.stores.has(key) and not player.reach.contact and item.global_transform.is_equal_approx(origin),"A wall prevents both contact and pickup")
		game._night.repair_held=false
		blocker.queue_free()
		for i in 14: await physics_frame
		game._night.repair_held=true
		for i in 46: await physics_frame
		check(prep._lift>0.1 and not prep.stores.has(key),"Bundle lifts only after grasp")
		game._night.repair_held=false
		for i in 18: await physics_frame
		check(item.visible and item.global_transform.is_equal_approx(origin) and not prep.stores.has(key),"Interrupted pickup returns the load with no credit")
		# A straight walk from spawn reaches a corner, not the face of the bench.
		player.position = Vector3(-4.70,0.02,4.615)
		player.set_view(1.12,-0.16)
		for i in 5: await physics_frame
	var anchors := 0
	var gap := 0.0
	var moved := 0.0
	var wrist_distance := 0.0
	var mesh_gap := INF
	var planted := false
	var action = game._night.action
	check(action.key==key and action.visible and not action._lit.is_empty(),key+" highlights the reachable prop")
	if key=="stock":
		var tap := InputEventScreenTouch.new()
		tap.position = player.view_camera().unproject_position(action.point)
		tap.index = 4
		tap.pressed = true
		root.push_input(tap,true)
		tap.pressed = false
		root.push_input(tap,true)
	else:
		var use := InputEventKey.new()
		use.physical_keycode=KEY_E
		use.pressed=true
		root.push_input(use,true)
		use.pressed=false
		root.push_input(use,true)
	check(action.busy and not action.visible, "Tap and release starts one "+key+" interaction")
	for frame in 130:
		await physics_frame
		if not prep.active or game._passage>0 or prep.stores.has(key): break
		if prep._lift<0.02 or prep._lift>0.85: continue
		if key=="timber" and not planted:
			check(player.global_position.z>4.73,"Walk around the bench corner without entering the collider")
			planted = true
		var grip: Vector3 = game._villagers._bell.KNOT if key=="bell" else prep._grip
		var pivot := item.to_global(grip)
		var arm: Node3D = player._hands._arms[0]
		var glove: MeshInstance3D = player._hands._left_glove
		# Sample the world anchors together following a complete rendered pose.
		if player.reach.weight<0.99 or glove.get_blend_shape_value(0)<0.85: continue
		gap = maxf(gap,arm.to_global(player.reach.palm()).distance_to(pivot))
		moved = maxf(moved,pivot.distance_to(origin*grip))
		var shoulder: Vector3 = player.view_camera().global_position - player.view_camera().global_basis.x*0.21 - Vector3.UP*0.265
		wrist_distance = maxf(wrist_distance,shoulder.distance_to(arm.global_position))
		if anchors==0:
			var vertices: PackedVector3Array = glove.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
			for vertex in vertices: mesh_gap = minf(mesh_gap,glove.to_global(vertex).distance_to(pivot))
		anchors+=1
	print(key," frames=",anchors," max palm error=",gap," glove distance=",mesh_gap," shoulder to wrist=",wrist_distance)
	check(anchors>12 and gap<0.009 and mesh_gap<0.028 and wrist_distance<0.91,"Glove follows the physical "+key+" grip")
	check(moved>0.06,"Visible load or rope moves with "+key)
	check((not prep.active and game._night.on_foot if key=="bell" else prep.stores.has(key) and not item.visible),"Completed "+key)
	game._night.repair_held=false

func bridge_contact() -> void:
	while prep.active or game._passage>0: await physics_frame
	var night=game._night
	# Isolate contact from the first incoming pack for both banks.
	night.round.remaining = 45.
	# Cross the bridge and let the wicket close before damaging it.
	for frame in 690:
		await physics_frame
		if night.departure._shut: break
		var goal: Vector3 = night.departure.goal
		var walk: Vector3 = player._head.global_basis.inverse() * (goal-player.position)
		player.touch_input = Vector2(walk.x,walk.z).limit_length()
	player.touch_input = Vector2.ZERO
	check(night.departure._shut and player.position.x>25.,"The keeper can cross the swinging bridge gate")
	for side in [-1,1]:
		player.global_position = Vector3(14.51,0.012,2.03+side*2.37)
		player.velocity = Vector3.ZERO
		player.reach.reset()
		player.set_view(0.0)
		night.round.health.river=46
		night.posts.sync(night.round.health)
		night.round.timber=2
		var touched:=false
		var first:=0
		var samples:=0
		var gap:=0.0
		for frame in 110:
			await physics_frame
			if night.round.health.river>46: break
			if night.posts.closest(player.global_position)=="river":
				night.repair_held=true
			if player.reach.contact:
				if not touched: first=frame
				touched=true
				if frame>first+1:
					var arm: Node3D=player._hands._arms[0]
					gap=maxf(gap,arm.to_global(player.reach.palm()).distance_to(night.posts.hand_position("river",player.global_position)))
					samples+=1
		night.repair_held=false
		print("Bank ",side," feet ",player.global_position," touched ",first," health ",night.round.health.river," palm error ",gap)
		check(samples>15 and gap<0.01,"The glove stays on the damaged board during repair")
		check(touched and night.round.timber==1 and night.round.health.river==66 and player.global_position.x>12.94,"A hold from bank %d steps onto the deck and repairs one board after hand contact" % side)
		for frame in 5: await physics_frame

	# The gap to reach the boards must not open up the remaining rope rail.
	player.global_position=Vector3(16.51,0.24,2.03)
	player.velocity=Vector3.ZERO
	player.set_view(0)
	player.touch_input=Vector2(0,-1)
	for frame in 26: await physics_frame
	player.touch_input=Vector2.ZERO
	check(player.global_position.z>1.18 and player.global_position.z<1.30,"The rope still stops a sprint off the bridge")

func break_contact() -> void:
	var night = game._night
	var cart = night.convoy
	for interruption in ["attack","reload","switch","turn"]:
		night.round.remaining = 45
		player.position = cart.sled.position + Vector3(-1.86,0,0.53)
		player.velocity = Vector3.ZERO
		player.set_view(-1.26)
		player.reach.reset()
		night.round.sled_freed = false
		cart._hold = 0
		cart._pulling = -1
		for loop in cart._loops: loop.show()
		for i in 6: await physics_frame
		night.interact()
		for i in 90:
			await physics_frame
			if player.reach.contact: break
		check(player.reach.contact and night.action.busy, "The grip is engaged before " + interruption)
		var count: int = night.mag
		match interruption:
			"attack":
				game._attack()
				check(night.mag == count-1, "The first press is accepted on the same frame")
			"reload": night.reload()
			"switch": night.switch_weapon()
			"turn":
				for i in 5: player.look_delta(Vector2(24,0),true)
				await physics_frame
		var goal := Vector2(player._yaw_goal,player._pitch_goal)
		check(not night.repair_held and not night.action.busy and not player.reach.requested and not player.reach.contact, "Release the rope on " + interruption)
		check(player.reach.weight>0, "The glove blends out on " + interruption)
		for frame in 112: await physics_frame
		var final_view := Vector2(player._yaw_goal,player._pitch_goal)
		check(player.reach.weight == 0 and not night.round.sled_freed and final_view.is_equal_approx(goal), "No re-grab or camera pull after " + interruption)
	night.switch_weapon()
	for frame in 20: await physics_frame

func portage() -> void:
	var hands = player._hands
	var load = preload("res://characters/defender/portage.gd").new()
	var tin := preload("res://outpost/watch_bell.gd").supply_tin()
	game.add_child(tin)
	var eye: Camera3D = player.view_camera()
	tin.global_position = eye.to_global(Vector3(-.2,-.44,-.58))
	var local := Vector3.UP*.117
	hands.haul = load
	load.take(tin,local,Vector3(-.26,-.125,-.57))
	var initial := 0.
	for i in 45:
		if i<14: player.set_view(1.93*i/13.,-.14)
		await physics_frame
		initial = maxf(initial,tin.to_global(local).distance_to(hands._arms[0].to_global(load.PALM)))
	check(initial<.008,"Turning away on the pickup frame keeps the grip (%.1f mm)" % (initial*1000.))
	var error := 0.0
	for i in 48:
		player.look_delta(Vector2(5,-1),true)
		await physics_frame
		var point: Vector3 = tin.to_global(local)
		error = maxf(error, point.distance_to(hands._arms[0].to_global(load.PALM)))
	check(error < .008, "A loaded hand follows the handle through a turn (%.1f mm)" % (error*1000.))
	var up: Vector3 = eye.to_local(tin.global_position)
	game._attack()
	for i in 10: await physics_frame
	check(load.ready() and eye.to_local(tin.global_position).y < up.y - .38, "Combat puts the load on its strap")
	for i in 70: await physics_frame
	check(tin.to_global(local).distance_to(hands._arms[0].to_global(load.PALM))<.008, "The same case returns to hand after combat")
	var at := Vector3(19,1,1)
	load.lower(at,1.0,.13)
	check(not load.ready() and tin.global_position.is_equal_approx(at), "Setting down the case leaves it in the world")
	hands.haul = null
	tin.queue_free()

func sled_contact() -> void:
	var night = game._night
	var cart = night.convoy
	check(cart.story, "The first crossing follows Mara")
	night.round.remaining = 45
	var approaches := {"still":Vector3(-1.86,0,0.53), "look":Vector3(1.92,0,0), "move":Vector3(-1.05,0,1.94), "drag":Vector3(0.12,0,-2)}
	for approach in approaches:
		var offset: Vector3 = approaches[approach]
		player.position = cart.sled.position + offset
		player.velocity = Vector3.ZERO
		player.reach.reset()
		night.round.sled_freed = false
		cart._hold = 0
		cart._pulling = -1
		for loop in cart._loops: loop.show()
		for i in 6: await physics_frame
		night.interact()
		for i in 202:
			await physics_frame
			if night.round.sled_freed: break
			if cart._hold > cart.RELEASE_SECONDS - 0.07:
				if approach == "look": player.look_delta(Vector2(5,0),true)
				elif approach == "move": player.touch_input = Vector2(0,-0.38)
		if approach in ["look","move"]:
			check(not player._turning, "Moving or looking during release keeps camera control")
		elif approach == "drag":
			var started: bool = player._turning
			player.look_delta(Vector2(6,0),true)
			check(started and not player._turning, "A drag immediately cancels the turn toward Mara")
		else:
			check(player._turning, "A stationary release begins a smooth turn")
			for i in 40: await physics_frame
			var eye: Camera3D = player.view_camera()
			var toward := eye.global_position.direction_to(cart.runner.global_position + Vector3.UP*1.35)
			check((-eye.global_basis.z).dot(toward) > 0.90, "The camera lifts off the logs to follow Mara")
		player.touch_input = Vector2.ZERO
		for i in 8: await physics_frame
		check(night.round.sled_freed and not cart.blocked and not night.action.busy and not cart._loops[0].visible,
			"One tap from %s releases the load and leaves Mara room to move" % offset)

# Walk each leg through support and swing using actual root displacement.
func gait(rate: int) -> void:
	var dt := 1.0 / rate
	var worker := Walker.new()
	root.add_child(worker)
	worker.set_process(false)
	for move in [["walk",.67],["walk",1.76],["carry",1.25],["flee",4.25],["limp",.91]]:
		var speed: float = move[1]
		worker.set_pose(move[0])
		worker.set_motion(speed)
		var least := [PI,PI]
		var greatest := [0.,0.]
		var peak := [0.,0.]
		var slip := 0.
		var planted := [0,0]
		var prior: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
		for tick in 4*rate:
			worker.position.z -= speed*dt
			worker._process(dt)
			for side in 2:
				var boot := worker._boots[side]
				if tick > rate:
					var angle := -worker._knees[side].rotation.x
					least[side] = minf(least[side],angle)
					greatest[side] = maxf(greatest[side],angle)
					var floor_y := minf(boot.to_global(Vector3(0,-.05,.096)).y,boot.to_global(Vector3(0,-.05,-.203)).y)
					peak[side] = maxf(peak[side],floor_y)
					var phase := fposmod(worker._cycle+.5*side,1.)
					if phase > .14 and phase < (.22 if move[0]=="flee" else .37):
						planted[side] += 1
						slip = maxf(slip,boot.global_position.distance_to(prior[side]))
				prior[side] = boot.global_position
		var label := "%s at %.2f m/s, %d Hz" % [move[0],speed,rate]
		check(planted.min()>0 and slip<.003, label+" keeps both support feet planted")
		check(least.min()>.12 and least.max()<.52 and greatest.min()>.55, label+" extends without locking")
		check(peak.min()>.009 and peak.max() < (.21 if move[0]=="flee" else .07), label+" clears the ground without high stepping")
	worker.set_motion(0)
	for pose in ["injured","stranded"]:
		worker.set_pose(pose)
		for tick in rate*2: worker._process(dt)
		var toe := worker._boots[1].to_global(Vector3(0,-.05,-.203))
		var knee := worker._knees[1].global_position.y
		check(absf(toe.y)<.003 and absf(knee-.08)<.012, "%s keeps the rear toe and knee down at %d Hz" % [pose,rate])
	worker.free()

# Supply deliveries use the walk pose at running speed. A retreat and a
# sprint must use the same footwork, even when they start on the other leg.
func running(rate: int) -> void:
	var dt := 1.0 / rate
	var worker := Walker.new()
	worker.role = "runner"
	worker.identity = "Edda"
	root.add_child(worker)
	worker.set_process(false)
	var tin := preload("res://outpost/watch_bell.gd").supply_tin()
	worker.carry_tin(tin)
	for move in [["walk",3.50], ["flee",3.87], ["walk",6.65]]:
		var speed: float = move[1]
		worker.set_pose(move[0])
		tin.visible = speed == 3.5
		var steady := true
		var cycles := 0.0
		var flight := 0
		var planted := [0,0]
		var recovered := [false,false]
		var cleared := [false,false]
		var slip := 0.0
		var prior: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
		for tick in 4*rate:
			worker.set_motion(move_toward(worker._speed, speed, 8.3*dt))
			worker.position.z -= worker._speed*dt
			var old := worker._cycle
			worker._process(dt)
			if tin.visible:
				var handle := tin.to_global(Vector3.UP*.117)
				var hand := worker.left_mitten().to_global(worker.Duties.PALM)
				steady = steady and handle.distance_to(hand)<.002 and tin.global_basis.y.normalized().y>.95
			if tick < rate: continue
			cycles += fposmod(worker._cycle-old,1.0)
			var airborne := true
			for side in 2:
				var boot := worker._boots[side]
				var toe := boot.to_global(Vector3(0,-.05,-.203))
				var heel := boot.to_global(Vector3(0,-.05,.096))
				if minf(toe.y,heel.y) < .002: airborne = false
				var phase := fposmod(worker._cycle+.5*side,1.0)
				if tick > rate and phase > .135 and phase < .20:
					planted[side] += 1
					slip = maxf(slip,toe.distance_to(prior[side]))
				prior[side] = toe
				var ankle := worker.to_local(boot.global_position)
				if ankle.z > .24 and ankle.y > .31 and toe.y < heel.y:
					recovered[side] = true
				var leg := worker._legs[side]
				var fold: Vector2 = worker._body_fabric.get_shader_parameter("hem_drive")
				if leg.basis.y.z > .73 and fold[side] > .32 and fold[side] > fold[1-side]:
					var fabric := worker._thigh_fabric[side]
					if fabric.get_shader_parameter("hem_drive") == fold:
						cleared[side] = true
			if airborne: flight += 1
		var label := "Run at %.2f m/s, %d Hz" % [speed, rate]
		var cadence := cycles * 120.0 / 3.0
		if tin.visible:
			check(steady, label+" keeps the supply tin upright by its handle")
		check(cadence > 170 and cadence < (224 if speed>5.0 else 195), label+" lengthens steps with speed")
		check(planted.min()>0 and slip<.003, label+" rolls off both planted toes without sliding")
		check(flight>rate*.5 and flight<rate*1.9 and recovered.all(func(ok): return ok), label+" folds each heel behind the hips and leaves the snow")
		check(cleared.all(func(ok): return ok), label+" lifts the coat and lining together over each thigh")
		worker.set_motion(0.0)
		worker.set_pose("idle")
		for tick in rate: worker._process(dt)
		check(worker._body_fabric.get_shader_parameter("hem_drive") == Vector2.ZERO, label+" releases the hem after stopping")
	worker.free()

func plant() -> void:
	var walker := Walker.new()
	root.add_child(walker)
	walker.set_process(false)
	walker.set_motion(1.76)
	var drift := 0.0
	var height := 0.0
	var samples := 0
	for n in 165:
		var last := walker._boots[0].global_position
		walker.rotation.y += 0.004
		walker.position -= walker.basis.z * 1.76/60.0
		walker._process(1.0/60.0)
		if n>36 and walker._cycle>0.14 and walker._cycle<0.37:
			var at := walker._boots[0].global_position
			drift=maxf(drift,at.distance_to(last))
			height=maxf(height,absf(at.y-walker.SOLE_HEIGHT))
			samples+=1
	print("Plant samples=",samples," lateral drift=",drift," rise=",height," scale=",walker.scale)
	check(samples>=14 and drift<0.003 and height<0.003,"Worker plants a boot through curved strides")
	walker.queue_free()
