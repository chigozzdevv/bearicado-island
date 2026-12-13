extends SceneTree
## Exercise the actual articulated models without reading or writing a player profile.
const Crew := preload("res://characters/visuals/crew.gd")
const Watch := preload("res://outpost/winter_watch.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Winter := preload("res://outpost/winter.gd")
const Duties := preload("res://characters/visuals/duties.gd")
const Hauler := preload("res://characters/visuals/hauler.gd")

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

func run() -> void:
	stopping()
	shoulder_check()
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
	var rescue := Rescue.new()
	root.add_child(rescue)
	rescue.build(winter)
	var worst := 0.0
	for frame in 540:
		rescue.advance(1.0/60.0,frame>145 and frame<427)
		rescue.iven._process(1.0/60.0)
		if frame>95:
			var grip := rescue.raft.to_local(rescue.iven._elbows[1].to_global(Duties.PALM))
			worst = maxf(worst,Vector2(grip.x-Rescue.RAIL.x,grip.y-Rescue.RAIL.y).length())
	check(worst<0.03,"Lookout braces against a rolling raft, max drift %.4f m" % worst)
	rescue.free()
	winter.free()
	quit(1 if failed else 0)
