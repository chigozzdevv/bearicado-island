extends SceneTree
## Exercise the actual articulated models without reading or writing a player profile.
const Crew := preload("res://characters/visuals/crew.gd")
const Field := preload("res://raids/trail/field.gd")
const Watch := preload("res://outpost/winter_watch.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Winter := preload("res://outpost/winter.gd")
const Duties := preload("res://characters/visuals/duties.gd")
const Hauler := preload("res://characters/visuals/hauler.gd")
const Villagers := preload("res://outpost/villagers.gd")

var failed := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ",description)
	else:
		failed += 1
		printerr("FAIL ",description)

func stopping() -> void:
	var runner := Crew.new()
	runner.role = "runner"
	root.add_child(runner)
	var peak := 0.0
	var settled := 0.0
	for speed: float in [1.2,2.6,3.9,5.1]:
		for duration in [42,51,59]:
			runner.set_motion(speed)
			for frame in duration:
				runner.position.z -= speed/60.
				runner._process(1./60.)
			runner.set_motion(0)
			for frame in 25:
				var prior := [runner._boots[0].global_position,runner._boots[1].global_position]
				runner._process(1./60.)
				for i in 2:
					var boot := runner._boots[i].global_position
					peak = maxf(peak,boot.distance_to(prior[i]))
					if frame == 24:
						settled = maxf(settled,absf(boot.y-runner.SOLE_HEIGHT))
	check(peak < .11 and settled < .002,"An abrupt stop settles both boots without snapping, peak %.3f m" % peak)
	runner.free()

func shoulder_check() -> void:
	var keeper := Node3D.new()
	keeper.add_to_group("island_defenders")
	root.add_child(keeper)
	var mara := Hauler.new()
	mara.role = "runner"
	mara.identity = "Mara"
	root.add_child(mara)
	mara.hitch(Vector3.ZERO,func(_x):return 0.0)
	for side: float in [-1,1]:
		keeper.position = mara.to_global(Vector3(side,0,1.5))
		for i in 120: mara.advance_pull(1./60.,0,0,0)
		var yaw := mara._body.rotation.y + mara._head.rotation.y
		check(yaw * side < -.95,"Mara checks the escort on side %.0f while waiting" % side)
	mara.watch_pack(mara.to_global(Vector3(-2,0,-1)),true)
	for i in 60: mara.advance_pull(1./60.,0,0,0)
	check(mara._body.rotation.y + mara._head.rotation.y > .7,"A nearby bear draws her attention away from the escort")
	mara.free()
	keeper.free()

func watch_yard() -> void:
	var yard := Villagers.new()
	root.add_child(yard)
	yard.begin_watch()
	for tick in 540: yard.advance(1./60,true,false,Vector3.ZERO)
	check(yard.runner.position.distance_to(Villagers.HANDOFF)<0.02 and yard._spare.visible, "Edda brings dressing from the storehouse")
	check(yard.scout.position.z > 6, "Liv steps forward to watch the gate")
	yard.spot("river", Vector3(19,0,2))
	for tick in 420: yard.advance(1./60,true,false,Vector3.ZERO)
	check(yard.runner.position.distance_to(Villagers.STORE)<0.02 and yard.scout.position.distance_to(Villagers.LOOKOUT_POST)<0.02, "The alarm brings the lookout and runner back to their posts")
	yard.free()

func return_home(side: float) -> void:
	var field := Field.new()
	root.add_child(field)
	var tova := Crew.new()
	tova.identity = "Tova"
	tova.role = "traps"
	field.tova = tova
	field.add_child(tova)
	field._shelter.x *= side
	tova.position = field._shelter
	tova.set_pose("injured")
	var dt := 1.0/60
	var nearest_head := INF
	var drift := 0.0
	for frame in 345:
		field._treat(dt,true)
		var medic := field.helper
		tova._process(dt)
		medic._process(dt)
		nearest_head = minf(nearest_head,tova._head.global_position.distance_to(medic._head.global_position))
		if frame<295: continue
		var i := 1 if tova.to_local(medic.global_position).x>0 else 0
		var palm: Vector3 = medic._elbows[i].to_global(Duties.PALM)
		var shoulder: Vector3 = tova._arms[i].to_global(Vector3(.07*(i*2-1),.04,-.03))
		drift = maxf(drift,palm.distance_to(shoulder))
	check(field.helper._pose=="tend" and field.helper._kneel>.99,"Edda reaches Tova at the gate")
	check(nearest_head>.33 and drift<.015,"Separate heads and steady shoulder contact %.3f m, %.3f m"%[nearest_head,drift])
	field.free()

func scout(winter) -> void:
	var field := Field.new()
	root.add_child(field)
	field.configure("lamps",winter,Callable())
	var tova := field.tova as Crew
	var lamp := tova.patrol.lamp
	var lift := 0.
	var grip := 0.
	var tilt := 1.
	var low := INF
	var peak_step := 0.
	var previous := Vector3.INF
	var pack := preload("res://raids/night/pack/pack.gd").new()
	root.add_child(pack)
	pack.escort = tova
	var animal := pack._new_bear()
	var close := tova.to_global(Vector3(0,0,-1.84))
	var flashes := 0
	for f in 480:
		if f==60:
			tova.patrol.answer(true)
			animal.deploy(1,"grizzly","gate",0,close,close.direction_to(tova.position),0)
			animal.victim = tova
			pack._attack(animal,"person",tova.position)
			tova.watch_pack(close,true)
		if f==124: tova.watch_pack(Vector3.INF,false)
		if f==216: tova.patrol.found()
		if f==280:
			tova.set_pose("limp")
			tova.set_motion(.71)
		tova._process(1./60.)
		if f<56: continue
		var light := tova.patrol.flash()
		if light.is_finite():
			flashes += 1
			pack.ward_scout(light)
			check(f>92 and f<122 and animal.state=="stagger" and not animal.victim,
				"Tova turns the first bear away as the lamp rises")
		if f==58:
			var front := tova._boots[0].to_global(Vector3(0,-Crew.SOLE_HEIGHT,-.05))
			check(absf(front.y)<.015 and tova._contacts.visible_instance_count==4,
				"Tova plants her boot and knee in the snow at the rescue site (%.3f m)" % front.y)
		lift = maxf(lift,lamp.global_position.y-tova._head.global_position.y)
		low = minf(low,lamp.to_global(Vector3.DOWN*.36).y)
		tilt = minf(tilt,lamp.global_basis.y.y)
		grip = maxf(grip,lamp.global_position.distance_to(tova._elbows[1].to_global(Duties.PALM)))
		if previous.is_finite(): peak_step = maxf(peak_step,previous.distance_to(lamp.global_position))
		previous = lamp.global_position
	check(flashes==1,"Only her first flash stops an attack")
	pack.free()
	check(lift>.16,"Tova raises the lamp above her head by %.3f m" % lift)
	check(grip<.003 and low>.16 and tilt>.89,"The lamp swings from the mitten and clears the snow (%.3f m, %.3f m, %.3f)" % [grip,low,tilt])
	check(peak_step<.083,"The lamp follows her through standing and limping (%.3f m per frame)" % peak_step)
	field.free()


func bank() -> void:
	var site := Node3D.new()
	root.add_child(site)
	var runner := preload("res://raids/sites/runner.gd").new()
	runner.start(site,{"Edda":0})
	var keeper := runner.STOP+Vector3.BACK*3.1
	for tick in 505:
		runner.approach({"stage":5},keeper,1./60.)
		runner.person._process(1./60.)
	var slip := .0
	var samples := 0
	var space := site.get_world_3d().direct_space_state
	for boot in runner.person._boots:
		for z in [-.203,.096]:
			var foot: Vector3 = boot.to_global(Vector3(0,-Crew.SOLE_HEIGHT,z))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.3,foot-Vector3.UP*.3,1))
			if not hit.is_empty():
				slip = maxf(slip,absf(foot.y-hit.position.y))
				samples += 1
	check(runner._reached and samples==4 and slip<.014,
		"Edda plants both soles on the sloping bank before reaching for the case (%.3f m)" % slip)
	site.free()


func run() -> void:
	return_home(-1.)
	return_home(1.)
	stopping()
	shoulder_check()
	watch_yard()
	var colors := {}
	var slip := 0.0
	var finite := true
	var tool := true
	for id: String in Watch.VILLAGERS:
		var worker := Crew.new()
		worker.role = "wall"
		worker.identity = id
		root.add_child(worker)
		colors[worker._look[1]] = true
		for action: String in ["carry","brace","flee","alarm","injured","limp","offer"]:
			worker.set_pose(action)
			worker.set_motion(2.6 if action in ["carry","flee","limp"] else 0.0)
			for frame in 68:
				worker._process(1.0/60.0)
				for side in 2:
					var wrist: Node3D = worker._elbows[side]
					finite = finite and wrist.global_transform.is_finite() and worker._boots[side].global_transform.is_finite()
					if action=="carry" and frame>40:
						var target := Vector3(0.218*(2*side-1),-0.103,-0.020)
						var hand := worker.cargo_socket().to_local(wrist.to_global(Duties.PALM))
						slip = maxf(slip, hand.distance_to(target))
			if action=="brace":
				tool = tool and worker._duty.hammer.get_parent()==worker._elbows[1]
			if action=="flee":
				tool = tool and worker._duty.hammer.get_parent()==worker._duty.peg
		worker.free()
	check(colors.size()==Watch.VILLAGERS.size(),"The twelve villagers keep individual coats across assignments")
	check(slip<0.001,"Palms stay beneath a moving load, max error %.5f m" % slip)
	check(tool,"The carpenter returns the tool to the belt when retreating")
	check(finite,"Each hand and boot follows a stable transform through all duty changes")
	var winter := Winter.new()
	root.add_child(winter)
	scout(winter)
	var rescue := Rescue.new()
	root.add_child(rescue)
	rescue.build(winter)
	await physics_frame
	bank()
	var worst := 0.0
	for frame in 540:
		rescue.advance(1.0/60.0,frame>145 and frame<427)
		rescue.iven._process(1.0/60.0)
		if frame>95:
			var grip := rescue.raft.to_local(rescue.iven._elbows[1].to_global(Duties.PALM))
			worst = maxf(worst,Vector2(grip.x-Rescue.RAIL.x,grip.y-Rescue.RAIL.y).length())
	check(worst<0.03,"Lookout braces against a rolling raft, max drift %.4f m" % worst)
	rescue.ratio = 0.997
	rescue.advance(0.0,false)
	var step := 0.0
	var continuous := true
	var clear := true
	var reacts := false
	var keeper := Vector3(7.5,0,-11.36)
	var balanced := false
	var rested := false
	var warmed := false
	var clearance := INF
	var body := PhysicsShapeQueryParameters3D.new()
	body.collision_mask = 1
	body.shape = rescue.iven.get_node("VillagerBody").get_child(0).shape
	for frame in 900:
		var before := rescue.iven.global_position
		if rescue.ashore: rescue.threat = Rescue.WINCH
		rescue.advance(1.0/60.0,true,keeper)
		clearance = minf(clearance,rescue.iven.position.distance_to(keeper))
		rescue.iven._process(1.0/60.0)
		var lookout := rescue.iven
		if lookout.recovery:
			var palm := lookout.to_local(lookout._elbows[1].to_global(Duties.PALM))
			balanced = balanced or (not rescue.ashore and palm.x>.49 and palm.y>1.0)
			rested = rested or (lookout.recovery.sheltered>.5 and palm.y<.72 and lookout._body.rotation.x<-.50)
			var free := lookout.to_local(lookout._elbows[0].to_global(Duties.PALM))
			warmed = warmed or (lookout.recovery.sheltered>3.0 and palm.y>1.12 and palm.distance_to(free)<.16)
		step = maxf(step,before.distance_to(rescue.iven.global_position))
		if rescue.iven.alarm.close and rescue.iven._pose == "flee": reacts = true
		if rescue.ashore:
			body.transform.origin = rescue.iven.global_position + Vector3.UP*0.94
			if not winter.get_world_3d().direct_space_state.intersect_shape(body,1).is_empty(): clear = false
		if rescue.iven.global_position.x < 14.45:
			continuous = continuous and rescue.iven.global_position.z < -8.8
	check(rescue.ashore and rescue.iven.get_parent() == rescue and rescue.iven.position.distance_to(Rescue.SHELTER) < 0.02,
		"Iven steps off the raft and reaches shelter")
	check(clearance>.65 and clearance<1.4,"Iven steps around a keeper blocking the rescue route (%.2f m)" % clearance)
	check(reacts and clear, "Iven recoils, flees the winch and clears the palisade through the north opening")
	check(continuous and step < 0.079 and rescue.raft.rotation.is_zero_approx(), "No jump, cable crossing or rolling raft at disembarkation")
	check(balanced and rested and warmed, "Iven steadies himself, catches his breath and warms his hands at shelter")
	rescue.free()
	winter.free()
	quit(1 if failed else 0)
