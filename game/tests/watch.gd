extends SceneTree

var failures := 0
var game
var player
var raid

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS ",description)
	else:
		failures += 1
		printerr("FAILED ",description)

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)

func step(seconds: float) -> void:
	for frame in ceili(seconds*60):
		game._physics_process(1.0/60)

func face() -> void:
	var diff: Vector3 = game._bear.global_position+Vector3.UP*1.28-player.view_camera().global_position
	player.set_view(atan2(-diff.x,-diff.z),asin(diff.normalized().y),true)

func fight() -> void:
	player.global_position = game._bear.global_position+Vector3.FORWARD*2.8+Vector3.UP*0.05
	face()

func approach(number: int) -> void:
	for i in 3600:
		if raid.wave == number and raid.phase in ["approach","duel"]:
			return
		game._physics_process(1.0/60)
	check(false,"approach reachable")

func length_of(route: PackedVector2Array) -> float:
	var distance := 0.
	for i in range(1,route.size()): distance+=route[i].distance_to(route[i-1])
	return distance

func run() -> void:
	game = load("res://outpost/outpost.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	var route = game._navigation
	route.advance(1.0,game.get_world_3d().direct_space_state,Vector3(0,0.05,13.5),Vector3(9.3,0.05,2))
	check(route.path().size() > 2 and route.next_point != Vector2(9.3,2), "Compass routes around the palisade toward the river opening")
	var viable := true
	for j in range(1,route.path().size()):
		viable = viable and route._clear(game.get_world_3d().direct_space_state,route.path()[j-1],route.path()[j])
	check(viable, "Every radar path segment clears the blocking scenery")
	var gate: Node3D = game.get_node("Winter/GateFront")
	var original := gate.transform
	var detour := length_of(route.path())
	gate.position.y += 4.
	await physics_frame
	route.advance(1.0,game.get_world_3d().direct_space_state,Vector3(0,0.05,13.5),Vector3(9.3,0.05,2))
	check(length_of(route.path())+4.<detour, "An open gate shortens the route without resetting the compass")
	gate.transform=original
	await physics_frame
	game._open({"encounter":"gate_and_river","mode":"training"})
	game.set_physics_process(false)
	player = game._player
	player.set_physics_process(false)
	game.open_raid({"mode":"training", "encounter":"gate_and_river"})
	game.begin_session()
	raid = game._director
	var hud = game._hud
	check(hud._radar.point.y > player.global_position.z, "Start points out toward the forest approach")
	check(hud._sword.is_visible_in_tree() and not hud._sword.disabled,"Sword button is visible and usable at spawn")
	check(player.get_viewport().get_camera_3d() == player.view_camera(),"The active play camera is the defender's eye camera")
	approach(0)
	check(hud._enemy.visible and hud._bear_meter.value == raid.bear_health,"An arriving bear exposes its real health")
	var before: int = raid.bear_health
	press(KEY_F)
	step(0.62)
	check(raid.bear_health == before and raid.power == 0,"Swinging at empty space inflicts no damage or power")
	game._bear.global_position = Vector3(0,0,11.2)
	player.global_position = Vector3(0,0.05,8.2)
	face()
	check(not game._bear.can_strike(player,player.view_camera()),"Gate blocks a sword despite its open viewing slot")
	game._bear.global_position = Vector3(0,0,17.8)
	fight()
	player.set_view(0,0,true)
	press(KEY_F)
	step(0.55)
	check(raid.bear_health == before,"Swinging away misses")
	fight()
	hud._sword.button_down.emit()
	press(KEY_F)
	step(0.20)
	check(raid.bear_health == 66 and raid.power == 34 and hud._bear_number.text == "66","Sword button lands one hit on the contact frame and updates HP")
	step(0.4)
	fight()
	press(KEY_F)
	step(0.56)
	fight()
	press(KEY_F)
	step(0.23)
	check(raid.phase == "fallen" and raid.bear_health == 0 and raid.defeated == 1,"Third hit defeats this bear and ends its assault")
	check(raid.power == 100 and not hud._power.disabled,"Landed swings fill the power control")
	step(0.9)
	check(game._bear.animal.rotation.z > 0.8,"Defeated bear visibly falls")
	approach(1)
	fight()
	hud._power.button_down.emit()
	press(KEY_F)
	step(0.24)
	check(raid.bear_health == raid.bear_max_health-56 and raid.power_left > 0 and raid.power == 0,"Earned Aurora power increases real hit damage")
	var timer: float = raid.power_left
	var phase_time: float = raid.elapsed
	game.set_map_open(true)
	step(2)
	press(KEY_F)
	check(raid.elapsed == phase_time and raid.power_left == timer,"Menu freezes the encounter and charge")
	game.set_map_open(false)
	step(0.50)
	fight()
	step(2.5)
	check(raid.player_health < 100 and hud._player_number.text == str(raid.player_health),"Bear swipe changes player HP and its top bar")
	var hp: int = raid.player_health
	player.global_position = game._villagers.runner.global_position + Vector3.BACK
	press(KEY_E)
	check(raid.player_health > hp and not raid.supply_ready and not game._villagers.can_hand_over(),"Mara gives the wounded player one physical field dressing")
	game.begin_session()
	raid = game._director
	check(raid.wave == 0 and raid.player_health == 100 and raid.power == 0 and raid.defeated == 0 and not game._finished,"Restart clears combat and health state")
	game.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)
