extends SceneTree
## Takes the normal defender around the palisade, reads both types of evidence and makes the radio call.
const Story := preload("res://story/signal/signal.gd")
const Winter := preload("res://outpost/winter.gd")
const Defender := preload("res://characters/defender/defender.tscn")
const Nav := preload("res://outpost/navigation.gd")
var stage := Story.new()
var player = Defender.instantiate()
var world := Node3D.new()
var route := Nav.new()
var failures := 0
var decision := {}

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: print("PASS ",label)
	else:
		failures+=1
		printerr("FAILED ",label)

func tick() -> void:
	await physics_frame
	stage.advance(1.0/60,player)

func visit(target: Vector3, tolerance := 0.68) -> bool:
	route.reset()
	for frame in 1550:
		var pos := Vector2(player.position.x,player.position.z)
		if pos.distance_to(Vector2(target.x,target.z)) <= tolerance:
			player.touch_input=Vector2.ZERO
			for i in 4: await tick()
			return true
		route.advance(1.0/60,world.get_world_3d().direct_space_state,player.position,target)
		var dir := route.next_point - pos
		player.set_view(atan2(-dir.x,-dir.y),-0.18)
		player.touch_input=Vector2(0,-0.77)
		await tick()
	player.touch_input=Vector2.ZERO
	printerr("Route stalled at ",player.global_position,"m, for ",target," waypoint ",route.next_point)
	return false

func use() -> bool:
	return stage.interact(player.global_position)

func run() -> void:
	root.add_child(world)
	world.add_child(Winter.new())
	world.add_child(stage)
	world.add_child(player)
	player.position=Vector3(-1.5,0.05,14.0)
	await physics_frame
	stage.completed.connect(func(value: Dictionary): decision=value)
	stage.begin()
	check(stage.destination().distance_to(player.global_position)<3.0,"Gate conversation is discoverable from spawn")
	check(not stage.interact(Vector3(15,0,-18)),"Conversation cannot start from the far bank")
	check(await visit(stage.destination(),0.75) and use(),"Reach the watchkeeper and open dialogue")
	check(stage.choices().size()==3,"Conversation offers testimony, the recorded sound and a route forward")
	stage.choose(0)
	stage.choose(1)
	stage.choose(2)
	check(await visit(stage.destination(),0.65) and use() and stage.stage=="rake","Walk to the physical archive and lift the inquiry page")
	check(not use(),"Floodlighting the book head-on leaves the pressure copy unreadable")
	check(await visit(stage.destination(),0.34) and use() and stage.stage=="chart","Moving around the end of the bench catches the hidden strokes")
	check(await visit(stage.destination(),0.54) and use(),"Cross through the palisade opening to the signal register")
	stage.choose(2)
	check(stage.stage=="identify","Wrong station identification keeps the evidence in play")
	stage.choose(1)
	check(await visit(stage.destination(),0.53) and use(),"Open the physical receiver")
	stage.choose(1)
	check(stage.stage=="tune","Keying empty air cannot establish contact")
	for i in 6: stage.choose(2)
	for i in 25: await tick()
	stage.choose(1)
	check(stage.stage=="decide" and stage._props.display.text=="09","Correct station and settled physical tuning needle pick up Runa")
	stage.choose(0)
	for i in 215: await tick()
	check(decision.get("disclosure")=="broadcast" and decision.get("keeper")=="Runa","Public call commits witness choice")
	stage.retire()
	check(stage._props.is_visible_in_tree() and stage._props.display.text=="09" and not stage._mara.visible and stage._mara.get_node("VillagerBody").collision_layer==0,"The receiver and archive remain on the island when the watch leaves for the rescue")
	stage.begin()
	check(stage.mark==3 and stage.stage=="meet" and stage.disclosure.is_empty(),"Replay clears dial, publication and case notes")
	stage.stage="decide"
	stage.interact(Story.DIAL)
	stage.choose(1)
	stage.advance(4.0,player)
	check(decision.get("disclosure")=="private","Private call produces its own durable outcome")
	world.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
