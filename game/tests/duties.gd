extends SceneTree
## Exercise the actual articulated models without reading or writing a player profile.
const Crew := preload("res://characters/visuals/crew.gd")
const Watch := preload("res://outpost/winter_watch.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Winter := preload("res://outpost/winter.gd")
const Duties := preload("res://characters/visuals/duties.gd")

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

func run() -> void:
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
