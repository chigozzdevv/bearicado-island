extends SceneTree

const Convoy := preload("res://raids/night/convoy.gd")
const Winter := preload("res://outpost/winter.gd")
const Round := preload("res://raids/night/round.gd")

class Escort extends CharacterBody3D:
	func react() -> void:
		pass

class Route extends "res://outpost/navigation.gd":
	var probes := 0
	func _clear(space: PhysicsDirectSpaceState3D, a: Vector2, b: Vector2) -> bool:
		probes += 1
		return super._clear(space,a,b)

var failures := 0
var winter := Winter.new()
var guard := Escort.new()

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func run() -> void:
	pacing()
	root.add_child(winter)
	winter.set_thaw(true)
	root.add_child(guard)
	await physics_frame
	routing()
	for rate in [30, 60, 120]:
		exercise(rate)
		interruptions(rate)
	winter._mobile = true
	winter._mode = 0
	mobile_rig()
	# The headless rendering driver cannot read instance transforms back.
	if DisplayServer.get_name() != "headless":
		exercise(60)
	winter.queue_free()
	guard.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)

func mobile_rig() -> void:
	var cart := Convoy.new()
	root.add_child(cart)
	cart.story = true
	cart.build(winter)
	cart.launch(guard)
	var state := Round.new()
	guard.position = Convoy.START + Vector3.BACK * 1.7
	var grip := cart.hand_position(guard.position,false)
	var loop := cart._loops[cart._pulling]
	var meshes := loop.find_children("*","MeshInstance3D",true,false)
	check(meshes.size() == 1 and meshes[0].is_visible_in_tree() and meshes[0].mesh.get_surface_count() == 1, "The selected handle highlights as one surface")
	for i in 36: cart.advance(1.0/60,state,guard,true)
	check(grip.distance_to(cart.hand_position(guard.position,false)) > 0.05, "The compact handle still lifts under the hand")
	var initial := cart._pulling
	var far_side := Convoy.START + Vector3.FORWARD * 1.7
	var other := cart.hand_position(far_side,false)
	check(cart._pulling!=initial and other.distance_to(far_side)<grip.distance_to(far_side),
		"An interrupted pull can resume on the other side of the sled")
	cart.hand_position(guard.position,false)
	for i in 36: cart.advance(1.0/60,state,guard,true)
	check(state.sled_freed and not loop.visible and cart.cargo.visible, "Releasing the handles leaves the timber on the sled")
	guard.position = Convoy.LATCH + Vector3.BACK
	var cable := cart._landing._lift
	var length := cable.scale.y
	for i in 140: cart.advance(1.0/60,state,guard,true)
	check(cart.lowered and cable.is_visible_in_tree() and not is_equal_approx(length,cable.scale.y), "The landing cable follows the moving ramp")
	cart.hit(0)
	check(cart.sled.visible and not cart.cargo.visible and not cart._tow.visible, "The damaged load detaches without hiding the runners")
	cart.retire(guard)
	cart.free()

func routing() -> void:
	var route := Route.new()
	var space := winter.get_world_3d().direct_space_state
	var bridge := Vector3(12.6,0.12,2.03)
	route.advance(0.5,space,Convoy.DEPARTURE,Convoy.START)
	check(route.path().size() == 2 and route.probes == 1, "Open ice needs a single clearance check")
	route.probes = 0
	route.advance(0.5,space,Convoy.LATCH,bridge)
	check(route.next_point.is_equal_approx(Vector2(12.52,-2.6)) and route.probes < 20, "The first bridge detour avoids the rail without surveying the whole island")
	route.reset()
	route.advance(0.5,space,Vector3(-1.5,0,14),Convoy.DEPARTURE)
	var path := route.path()
	var open := true
	for i in range(1,path.size()):
		open = open and route._clear(space,path[i-1],path[i])
	check(open and path.size() > 3 and path[-1] == Vector2(Convoy.DEPARTURE.x,Convoy.DEPARTURE.z), "Every segment from the yard to the crossing clears the palisade")

func pacing() -> void:
	var state := Round.new()
	state.configure({"journey":"crossing","territory":"river","hunt":true,"island":true,"wave_sizes":[2,3,3,3,3]},0)
	for step in range(1,5):
		state.advance(15.0)
		for kind in state._kinds: state.bear_down(kind)
		state.advance(24.0)
		check(state.phase == "build" and state.wave_number == step + 1 and state._arrived == 0, "Group %d waits for the sled" % (step + 1))
		state.sled_freed = true
		state.delivered = step == 4
		state.work_changed(step, state.delivered)
		state.advance(1.6)
		check(state.phase == "rush" and state._arrived > 0, "Progress brings group %d into play" % (step + 1))

func interruptions(rate: int) -> void:
	var state := Round.new()
	state.sled_freed = true
	var cart := Convoy.new()
	root.add_child(cart)
	cart.build(winter)
	cart.launch(guard)
	var runner := cart.runner
	var settled := true
	var widest := 0.0
	# Interrupt both lead legs at different points of the swing. The next
	# pull must start balanced even when a bear stops the sled repeatedly.
	for duration: float in [.97,1.34,1.20,1.65,1.51,1.11,1.75,1.25,1.42]:
		var moving := roundi(duration*rate)
		for tick in moving + rate*2:
			guard.position = cart.sled.position + Vector3.BACK*1.75
			cart.endangered = tick >= moving
			cart.advance(1.0/rate, state, guard, false)
		var rear := maxf(runner.planted[0],runner.planted[1]) - runner.position.x
		widest = maxf(widest, absf(runner.planted[0]-runner.planted[1]))
		settled = settled and runner.swing == -1 and rear < .20 and rear > -.06
	check(settled and widest < .39, "Repeated interruptions leave a balanced stance for the next pull")
	cart.retire(guard)
	cart.free()

func exercise(rate: int) -> void:
	print("Physics ticks per second ", rate)
	var dt := 1.0 / rate
	var state := Round.new()
	state.journey = "crossing"
	var cart := Convoy.new()
	root.add_child(cart)
	cart.story = true
	cart.build(winter)
	cart.launch(guard)
	var person = cart.runner
	guard.position = Convoy.DEPARTURE
	for i in rate*2:
		cart.advance(dt,state,guard,true)
	var distance := guard.position.distance_to(cart.sled.position)
	check(not state.sled_freed and distance > 10.0 and distance < 11.0, "The escort starts on the near ice, within sight of Mara and out of reach of the jam")
	guard.position = cart.START + Vector3.BACK * 1.75
	check(person.get_parent() != cart.sled, "Mara moves independently of the load")
	for i in ceili(Convoy.RELEASE_SECONDS * rate) + 1:
		cart.advance(dt, state, guard, true)
	check(state.sled_freed, "Free the ice")
	for i in int(0.41 * rate):
		cart.advance(dt, state, guard, false)
	check(cart.sled.position.x == Convoy.START.x and cart._runner_speed > 0.0, "Mara braces and takes the slack before the load moves")
	for i in rate * 3:
		cart.advance(dt, state, guard, false)
	check(cart._speed > 0.19 and cart._tension > 0.6, "Loaded tow line draws the timber")
	var at_stop := cart.sled.position.x
	guard.position = person.position + Vector3.LEFT * 0.7
	for i in rate * 2:
		cart.advance(dt, state, guard, false)
	var coast := at_stop - cart.sled.position.x
	check(cart.blocked and coast > 0.015 and coast < 0.24 and cart._speed == 0.0, "A player in the path stops both after a short glide")
	check(cart._tension < 0.02 and person.swing == -1, "Ropes slacken and both boots settle")
	var held_at := cart.sled.position
	guard.position = held_at + Vector3.BACK * 9.0
	for i in rate:
		cart.advance(dt, state, guard, false)
	check(not cart.blocked and cart.sled.position.distance_to(held_at) < 0.001, "An abandoned sled waits for the escort")
	guard.position = held_at + Vector3.BACK * (Convoy.ESCORT_RANGE + 0.02)
	for i in rate:
		cart.advance(dt,state,guard,false)
	check(cart.sled.position.distance_to(held_at)<0.001, "Same-bank camping cannot advance the escort")
	var worst_slip := 0.0
	var worst_rope_gap := 0.0
	var min_bend := [PI, PI]
	var max_bend := [0.0, 0.0]
	var max_lift := 0.0
	var sole_depth := 0.0
	var worst_gap := 0.0
	var sync := true
	for leg in person._legs:
		var cut: AABB = leg.get_node("Mesh").mesh.get_aabb()
		check(cut.position.y < -person.THIGH - .21 and cut.end.y > 0.0, "The same trouser leg runs from under the coat into the boot")
	var max_reach := 0.0
	var steps := 0
	var milestones := [state._work_step]
	var previous: Array[Vector3] = [person._boots[0].global_position, person._boots[1].global_position]
	for i in rate * 54:
		var latch := cart.needs_ramp()
		if cart.on_approach():
			guard.position = Vector3(12.6,0.12,2.03)
		else:
			guard.position = cart.LATCH + Vector3.BACK * 0.8 if latch else cart.sled.position + Vector3.BACK * 1.75
		var swing: int = person.swing
		var prior := cart.sled.position.x
		cart.advance(dt, state, guard, latch)
		if state._work_step != milestones.back(): milestones.append(state._work_step)
		if person.swing != -1 and swing == -1: steps += 1
		for side in 2:
			var boot: Vector3 = person._boots[side].global_position
			if side != person.swing and side != swing:
				worst_slip = maxf(worst_slip, previous[side].distance_to(boot))
			previous[side] = boot
			var angle: float = person._knees[side].rotation.x
			var fabric: ShaderMaterial = person._thigh_fabric[side]
			sync = sync and is_equal_approx(angle, fabric.get_shader_parameter("knee_angle"))
			var clearance := INF
			for z: float in [-person.TOE, 0.0, person.HEEL]:
				var point: Vector3 = person._boots[side].to_global(Vector3(0,-person.SOLE_HEIGHT,z))
				clearance = minf(clearance, point.y - cart._surface(point.x))
			sole_depth = maxf(sole_depth, -clearance)
			if side != person.swing:
				worst_gap = maxf(worst_gap, clearance)
			# Measure a steady pull on flat ice, away from the landing and restart.
			if person.position.x > 16.5 and person.position.x < 23.9 and cart._runner_speed > .24:
				min_bend[side] = minf(min_bend[side], -angle)
				max_bend[side] = maxf(max_bend[side], -angle)
				max_lift = maxf(max_lift, boot.y - person.SOLE_HEIGHT - cart._surface(boot.x))
			var index := (side + 1) * cart.LINE_SECTIONS - 1
			var line: Transform3D
			if cart._lines:
				line = cart._tow.global_transform * cart._lines.get_instance_transform(index)
			else:
				line = cart._rigging[index].global_transform
			worst_rope_gap = maxf(worst_rope_gap, (line * (Vector3.UP * 0.5)).distance_to(person.grip(side)))
		max_reach = maxf(max_reach, cart.sled.position.x - person.position.x)
		if cart.sled.position.x > prior + 0.0001:
			check(false, "A slack rope never pushes the sled backwards")
			break
		if state.delivered:
			break
	print("Steps ", steps, "  planted drift ", worst_slip, "  rope error ", worst_rope_gap, "  draw length ", max_reach)
	print("Knees ", min_bend, " to ", max_bend, " lift ", max_lift, " sink ", sole_depth, " gap ", worst_gap)
	check(sync, "Each trouser cuff follows the moving shin through stops and strides")
	for side in 2:
		check(min_bend[side] > .15 and min_bend[side] < .48 and max_bend[side] > .58 and max_bend[side] < .96,
			"The supporting knee extends without locking, then flexes to clear the ice")
	check(max_lift > .025 and max_lift < .061, "Short loaded steps stay low over the ice")
	check(sole_depth < .004 and worst_gap < .004, "The sole stays on the crossing as the surface changes")
	check(steps > 22 and worst_slip < 0.001, "Weight shifts leave planted feet stationary")
	check(worst_rope_gap < 0.002 and max_reach < cart.HITCH_DISTANCE + 0.15, "Both rope ends follow the mittens and tension limits stretch")
	check(cart.START.x-cart.sled.position.x > 13.0 and cart._tracks.steps > 24, "Skids and separate boot tracks reach the receiving bay")
	check(cart.runner.position.x > 12.14 and cart.sled.position.x < 15.0, "Mara stops on the dock clear of the palisade")
	check(cart.lowered and state.delivered and is_zero_approx(cart.ramp.rotation.z), "The lever lowers the ramp and both reach the bank")
	check(milestones == [1,2,3,4], "Sled release, mid-ice, ramp and delivery advance the remaining groups in order")
	check(state.delivered and not cart.beside(guard.position), "Mara finishes the pull while the keeper covers the bridge")
	cart.threat = cart.sled.position
	var reacts := false
	var clear := true
	var body := PhysicsShapeQueryParameters3D.new()
	body.collision_mask = 1
	body.shape = person.get_node("VillagerBody").get_child(0).shape
	var signaled := false
	for i in rate * 2:
		cart.advance(dt, state, guard, false)
		person._process(dt)
		var recovery = person.recovery
		if recovery and recovery.reply>.5:
			var hand: Vector3 = person._elbows[recovery.hand].to_global(person._duty.PALM)
			signaled = signaled or person.to_local(hand).y>1.63
		if person.alarm.close and person._pose == "flee": reacts = true
		body.transform.origin = person.global_position + Vector3.UP*1.04
		if not winter.get_world_3d().direct_space_state.intersect_shape(body,1).is_empty(): clear = false
	check(is_zero_approx(cart._speed) and person.swing == -1 and cart._tension < 0.01, "Load and gait settle at delivery")
	var released := true
	for handle in cart._handles:
		released = released and handle.get_parent() == cart._tow and absf(handle.global_position.y - 0.127) < 0.012
	check(signaled,"Mara acknowledges the keeper after dropping the tow handles")
	check(released and person.is_processing(), "Both tow handles drop to the planks and Mara can move freely")
	var parked := cart.sled.position
	guard.position = Vector3(4.,0.,-11.36)
	var clearance := INF
	for i in rate*10:
		cart.advance(dt, state, guard, false)
		body.transform.origin = person.global_position + Vector3.UP*1.04
		if not winter.get_world_3d().direct_space_state.intersect_shape(body,1).is_empty(): clear = false
		clearance = minf(clearance,person.position.distance_to(guard.position))
	check(clearance>.65 and clearance<1.4, "Mara steps around a stationary keeper on the way home (%.2f m)" % clearance)
	check(reacts and clear, "Mara reacts to danger and clears the booth, wall and north opening")
	check(cart.sled.position == parked and person.position.distance_to(Convoy.HAVEN) < 0.02 and person._pose == "idle", "Mara gets behind the lodge without dragging the parked sled")
	cart.retire(guard)
	cart.free()
