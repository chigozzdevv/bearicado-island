extends SceneTree
## Exercise both layouts, including the transition from daytime to defense.
const Hud := preload("res://ui/hud.gd")
const Round := preload("res://raids/night/round.gd")
var failures := 0
var down := 0
var up := 0
var fired := 0
var motion := Vector2.ZERO
var view := Vector2.ZERO

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	if not value: failures += 1

func finger(pad, id: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = pressed
	pad._input(event)

func drag(pad, id: int, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.relative = relative
	pad._input(event)

func click(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event,true)

func pointer(at: Vector2, change: Vector2, buttons: MouseButtonMask) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = change
	event.button_mask = buttons
	root.push_input(event,true)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	root.push_input(event,true)

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var state := Round.new()
	state.configure({"wave_sizes":[3,4]}, 1)
	for touch: bool in [false,true]:
		var hud := Hud.new()
		hud.is_touch = touch
		root.add_child(hud)
		await process_frame
		hud.battle()
		hud.transmit("Test","Pending")
		hud.after_current_line("Test","Queued")
		hud.night_controls(true)
		hud.chapter_mode(true)
		hud.transmit("Test","Suppressed")
		hud.after_current_line("Test","Suppressed")
		hud.advance_radio(10)
		check(not hud._radio.visible and hud._next_transmission.is_empty() and hud.dialogue.lines.is_empty(),"Neither radio nor speech runs in preparation")
		hud.market("SOL   ·   Offline")
		hud._radar.goal = Vector2.RIGHT
		hud.context_action("")
		check(hud._compass.visible and is_equal_approx(hud._compass.bearing,PI/2.0), "A compass points toward the next pickup")
		hud.context_action("use", "Tap to take supplies" if touch else "E · take supplies")
		hud._action.fill = 0.47
		check(hud._market.visible and hud._action.visible and hud._verb.visible and not hud._sword.visible, "Day shows supplies and hides the attack")
		check(not hud._compass.visible and hud._action.mouse_filter == Control.MOUSE_FILTER_STOP and is_equal_approx(hud._action.fill,0.47),"The nearby hold ring replaces the compass")
		hud.chapter_mode(false)
		hud.night_controls(true)
		hud.update_night(state,true,5,28,0,0,0,0,false)
		hud.transmit("Test", "Suppressed")
		check(not hud._radio.visible and hud.dialogue.lines.is_empty(), "Combat stays free of radio and speech")
		check(hud._ammo.visible and "28" in hud._ammo.text and not hud._verb.visible and not hud._action.visible,"Combat replaces the daytime prompt")
		hud.working = true
		hud.update_night(state,true,0,28,.2,0,0,0,false)
		check(hud.hold_prompt("feed the fire",0.)=="Feed the fire","An accepted tap waits for free hands without claiming progress")
		hud.update_night(state,true,5,23,0,0,0,0,false)
		check(hud.hold_prompt("feed the fire",0.)=="Feeding the fire","The prompt changes when the hands can work")
		hud.working = false
		hud.context_action("post", "Repair")
		hud._action.fill = 0.52
		if not touch:
			check(hud._sword.visible and hud._reload.visible and hud._switch.visible and not hud._power.visible, "Mac keeps the action cluster visible")
			check(hud._action.size.y >= 80 and "E ·" in hud._verb.text and hud._action.shortcut_key=="E","Mac shows a full-size clickable action button and key prompt")
			hud.update_night(state,true,0,12,0,0,0,0,false)
			check("RELOAD" in hud._ammo.text and hud._play.get_rect().encloses(hud._ammo.get_rect()), "Empty magazine hint stays on screen")
			hud.update_night(state,false,0,12,0,0,3,0,false)
			check("AURORA" in hud._ammo.text and hud._power.visible and not hud._reload.visible,"Mac uses a single slot for the secondary action")
		else:
			var pad := hud._touch_pad
			var rects: Array[Rect2] = []
			var clean := true
			for item in [hud._sword,hud._reload,hud._switch,hud._action,hud._ammo,hud._verb]:
				var area: Rect2 = item.get_rect()
				for earlier in rects:
					if area.intersects(earlier): clean = false
				if not item.visible or not hud._play.get_rect().encloses(area): clean = false
				rects.append(area)
			check(clean and hud._sword.size.x > hud._switch.size.x, "Touch controls have separate hit targets and a prominent primary action")
			var eye := Camera3D.new()
			root.add_child(eye)
			eye.make_current()
			await process_frame
			var corner := eye.project_position(hud._action.get_global_rect().get_center(), 6.0)
			hud.guide(eye,corner)
			var pin := hud._waypoint
			check(pin.visible and not pin.get_rect().intersects(hud._action.get_rect()),"The single marker stays clear of the action button")
			for sign_x in [-1,1]:
				hud.guide(eye, Vector3(sign_x*9,0,2))
				check(pin._edge.x == sign_x and hud._play.get_rect().encloses(pin.get_rect()),"An offscreen objective points toward the correct edge")
			hud.guide(eye, Vector3(0,0,-4))
			check(pin._edge == Vector2.ZERO and not pin.get_rect().has_point(hud._play.size * 0.5),"Looking at a target restores the diamond clear of the reticle")
			hud.guide(eye, Vector3(0,0,-1),true)
			var prompt := hud.hold_prompt("take supplies",0.5)
			check(not pin.visible and not hud._verb.visible and prompt == "Tap to take supplies" and hud._action.fill == 0.5, "Touch uses one tap prompt in reach")
			hud.working = true
			check(hud.hold_prompt("help Tova up",0.26)=="Helping Tova up" and hud._action.fill==0.26, "One tap starts a lift and replaces the prompt")
			check(hud.hold_prompt("free Mara’s sled",0.53)=="Freeing Mara’s sled" and hud.hold_prompt("tie the line",0.41)=="Tying the line","Work labels keep the character name and action")
			hud.working = false
			hud.clear_guide()
			check(not hud._radar.goal.is_finite() and not pin.visible,"Completed tasks clear the active destination")
			eye.queue_free()
			hud.moved.connect(func(value: Vector2): motion = value)
			hud.looked.connect(func(value: Vector2): view += value)
			hud.attack_pressed.connect(func(): fired += 1)
			hud.action_pressed.connect(func(): down += 1)
			hud.action_released.connect(func(): up += 1)
			finger(pad,0,pad._home() + Vector2(0,-48),true)
			finger(pad,1,hud._sword.get_global_rect().get_center(),true)
			drag(pad,1,Vector2(4,2))
			check(fired == 1 and motion.y < -0.9 and view == Vector2(4,2), "Right thumb keeps looking while the left thumb runs")
			finger(pad,2,hud._action.get_global_rect().get_center(),true)
			finger(pad,3,hud._action.get_global_rect().get_center(),true)
			finger(pad,3,Vector2.ZERO,false)
			check(down == 1 and up == 0 and hud._action._held,"A second finger cannot release the first hold")
			hud.reset_navigation()
			check(up == 1 and motion == Vector2.ZERO and not hud._action._held,"Pause releases held buttons and movement once")
			check(hud._sword.size.x>=144 and hud._switch.size.x>=100 and hud._reload.size.x>=100,"Thumb targets keep their full size")
			hud.update_night(state,true,0,11,0,0,0,0,false)
			check(hud._reload.loads==3 and hud._reload.alert and not hud._switch.alert,"The final partial refill counts and only reload pulses")
			hud.update_night(state,true,0,5,1,0,0,0,false)
			check(not hud._reload.alert and not hud._switch.alert,"The glow stops during a refill")
			hud.update_night(state,true,0,0,0,0,0,0,false)
			check(hud._reload.loads==0 and hud._switch.alert and not hud._reload.alert,"An empty reserve lights the switch")
			hud.update_night(state,false,0,12,0,0,3,0,false)
			check(not hud._switch.alert and not hud._reload.alert,"Changing equipment clears both glows")
			check(hud._power.visible and not hud._reload.visible and not hud._power.disabled, "Touch actions share one secondary location")
		hud.queue_free()
		await process_frame
	await yard_route()
	await desktop_play()
	quit(1 if failures else 0)

func yard_route() -> void:
	var game = load("res://outpost/outpost.tscn").instantiate()
	root.add_child(game)
	game.choose_watch("play")
	game.begin_session()
	await physics_frame
	var hero = game._player
	for tick in 17: await physics_frame
	var grounded: Vector3 = hero.position
	hero.position.y = -2.05
	for tick in 12: await physics_frame
	check(grounded.distance_to(hero.position)<.12 and game.preparation.active, "The keeper regains the last solid footing if support disappears during preparation")
	for station: String in ["timber","stock","bell"]:
		for tick in 230:
			await physics_frame
			if game.preparation._near == station: break
			hero.touch_input = Vector2.UP
		hero.touch_input = Vector2.ZERO
		check(game.preparation._near == station, "Forward stick follows the yard bends to " + station)
		if game.preparation._near != station: break
		for i in 15: await physics_frame
		game._interact()
		for i in 135: await physics_frame
		if station == "timber":
			hero.look_delta(Vector2(24,0),true)
			var direction: float = hero._yaw_goal
			for i in 4: await physics_frame
			check(not game._hud._guided and is_equal_approx(direction,hero._yaw_goal),"Manual look cancels steering")
			game._face_objective()
			for i in 23: await physics_frame
	check(not game.preparation.active and game._night.reserve == 40 and game._night.round.sled_capacity == 135, "Both supplies reach Mara without a steering script")
	await held_primary(game)
	game.queue_free()
	await process_frame

func held_primary(game) -> void:
	var night = game._night
	var hud = game._hud
	var pad = hud._touch_pad
	var at: Vector2 = hud._sword.get_global_rect().get_center()
	var yaw: float = game._player._yaw
	finger(pad,6,at,true)
	drag(pad,6,Vector2(12,0))
	check(night.mag == 4 and absf(angle_difference(yaw,game._player._yaw)) > .02,"A single thumb can begin an action and turn in the same frame")
	for tick in 39: await physics_frame
	finger(pad,6,at,false)
	for tick in 29: await physics_frame
	check(night.mag == 2, "Sustained touch repeats at the recovery rate and stops on release")
	finger(pad,6,at,true)
	game.set_map_open(true)
	game.set_map_open(false)
	for tick in 22: await physics_frame
	check(night.mag == 1 and not hud._sword._held, "A held action never resumes on return from the map")
	finger(pad,6,at,true)
	for tick in 23: await physics_frame
	check(night.mag == 0 and night._cooldown == 0.0, "Holding past the last shot stops without repeating the empty click")
	var fill: Vector2 = hud._reload.get_global_rect().get_center()
	finger(pad,7,fill,true)
	finger(pad,7,fill,false)
	for tick in 119: await physics_frame
	finger(pad,6,at,false)
	check(night.mag == 5 and night.reserve == 35, "A thumb still resting on the button after a refill cannot trigger a new action")
	finger(pad,6,at,true)
	var other: Vector2 = hud._switch.get_global_rect().get_center()
	finger(pad,7,other,true)
	finger(pad,7,other,false)
	for tick in 24: await physics_frame
	finger(pad,6,at,false)
	check(not night.rifle and night._swing == 0.0 and night._cooldown == 0.0, "Changing equipment cancels the existing hold")

func desktop_play() -> void:
	var game = load("res://outpost/outpost.tscn").instantiate()
	root.add_child(game)
	if game._hud.is_touch:
		game.queue_free()
		return
	game.choose_watch("play")
	game.begin_session()
	await physics_frame
	var hud = game._hud
	var hero = game._player
	var home: Vector2 = hud._touch_pad._home()
	var compass: Vector2 = hud._compass.get_global_rect().get_center()
	check(hud._compass.is_visible_in_tree() and not game._mouse_look, "Desktop starts with direct access to both controls")
	check(hud._waypoint.visible and hud._waypoint._edge.is_zero_approx() and "Collect timber" in hud._condition.text and not "supplies" in hud._condition.text, "First view shows timber in the world and a single task")
	check(hud._turn_at.is_equal_approx(hud._radar.goal),"A reachable workbench keeps its marker on the bundle")
	check(not hud._direction.visible and game.preparation._pickups.timber.visible,"The old stage row stays hidden and logs sit on the bench")
	var to_logs: Vector3 = game.preparation.STATIONS.timber - hero.global_position
	check(absf(atan2(-to_logs.x,-to_logs.z)-hero._yaw_goal)<0.02 and game.preparation.remaining==60.0,"Opening view faces the timber and the clock waits for movement")
	hero.set_view(0.1,0)
	var before: float = hero._yaw_goal
	click(compass,true)
	click(compass,false)
	check(absf(before-hero._yaw_goal)>0.4, "Clicking the compass turns toward timber")
	var heading: float = hero._yaw_goal
	hero.set_view(0,0)
	key(KEY_C,true)
	check(hud._compass.key_held and is_equal_approx(heading,hero._yaw_goal),"C and the compass button match")
	key(KEY_C,false)
	check(not hud._compass.key_held,"Releasing a key resets its feedback")
	var point := Vector2(620,360)
	pointer(point,Vector2(100,10),0)
	check(is_equal_approx(hero._yaw_goal,heading),"Free pointer movement leaves the camera still")
	pointer(point,Vector2(100,10),MOUSE_BUTTON_MASK_RIGHT)
	check(absf(hero._yaw_goal-heading)>0.2,"Right-drag moves the camera")
	click(home,true)
	pointer(home+Vector2(0,-62),Vector2(0,-62),MOUSE_BUTTON_MASK_LEFT)
	check(hero.touch_input.y < -0.95,"Dragging the visible pad moves the desktop player")
	click(home,false)
	check(hero.touch_input==Vector2.ZERO,"Releasing the pad stops movement")
	key(KEY_TAB,true)
	key(KEY_TAB,false)
	check(game._mouse_look and hud._touch_pad.is_visible_in_tree(),"Tab retains the controls in mouse look")
	key(KEY_TAB,true)
	key(KEY_TAB,false)
	hero.position=Vector3(-5.7,0.01,5.4)
	for i in 3: await physics_frame
	check(not hud._waypoint.visible and not hud._verb.visible and "E ·" in hud._condition.text, "At the bench the action replaces the marker and no duplicate prompt opens")
	var use: Vector2 = hud._action.get_global_rect().get_center()
	click(use,true)
	click(use,false)
	for i in 19: await physics_frame
	check(hud.working and "Collecting timber" in hud._condition.text and not game._night.action.visible,"A released click keeps moving and hides both the prompt and the glow")
	for i in 76: await physics_frame
	check(game.preparation.stores.has("timber") and not game._night.repair_held, "One click collects timber and releases")
	check(not game.preparation._pickups.timber.visible and game.preparation._pickups.stock.visible and hud._waypoint.visible and "Collect supplies" in hud._condition.text, "The bench clears and the one marker moves to supplies")
	check(hero._hands._field.timber.is_visible_in_tree() and not hero._hands._field.lamp.visible,"The right hand carries the bundle to the next pickup")
	check(game.preparation._service.is_empty() and not hud._action.visible,"A second tap after collecting timber cannot open the shop")
	var back_to_bench: Vector3 = game.preparation.STATIONS.timber - hero.global_position
	var bench_angle := atan2(-back_to_bench.x,-back_to_bench.z)
	hero.set_view(bench_angle + PI)
	for i in 3: await physics_frame
	check(not hud._action.visible and hud._compass.visible,"Facing away from the workbench keeps the direction control available")
	hero.set_view(bench_angle)
	for i in 3: await physics_frame
	check(hud._action.visible and hud._action.legend=="TRADE" and hud._action.accessibility_name=="Open Trading Post","Trade action remains available without replacing the next objective")
	game.preparation.remaining=0.001
	for i in 110: await physics_frame
	check(game._night.departure and game._night.departure.travelling and hero.position.distance_to(game.preparation.STATIONS.timber)<2.,
		"Dusk opens the gate without teleporting the keeper away from the workbench")
	game._face_objective()
	for i in 45: await physics_frame
	for i in 570:
		if not game._night.departure.travelling: break
		hero.touch_input = Vector2.UP
		await physics_frame
	hero.touch_input = Vector2.ZERO
	check(not hud._direction.visible and not "WAVE" in hud._condition.text and "Mara" in hud._condition.text and hud._waypoint.visible, "Only the rescue and its deadline appear at the crossing")
	check(not game.preparation._pickups.stock.visible and game._night.round.wave_count == 5,"Departure hides remaining items and keeps the five groups intact")
	check(game._night.braces._runners.size()==2 and game._night.round.sled_capacity==135,"The timber becomes visible protection on both sides of the sled")
	game._night.round.sled_health = 81
	hud.sled_status(game._night.round)
	check("sled (60%)" in hud._condition.text and hud._condition.text.ends_with("s"),"The sled's health sits beside its name, apart from the countdown")
	game._night.round.sled_health = game._night.round.sled_capacity
	game._night.braces.sled_hit(game._night.convoy,115)
	check(game._night.braces._runners.size()==1,"The first rail comes off when its protection is spent")
	game._night.braces.sled_hit(game._night.convoy,100)
	check(game._night.braces._runners.is_empty(),"Only unspent rails stay on the sled")
	var turn_start: float = hero._yaw
	hud.is_touch = true
	check(game._tap_target(hud._radar.get_global_rect().get_center()) and hero._turning, "Tapping the map starts a turn")
	hero.look_delta(Vector2(2,0),true)
	check(not hero._turning and absf(angle_difference(turn_start,hero._yaw_goal))<0.05,"A drag takes control from the current heading")
	hud.is_touch = false
	var stock: int=game._night.mag
	click(point,true)
	click(point,false)
	check(game._night.mag==stock-1, "Clicking the world triggers the primary action once")
	for i in 30: await physics_frame
	var primary: Vector2=hud._sword.get_global_rect().get_center()
	click(primary,true)
	click(primary,false)
	check(game._night.mag==stock-2, "Clicking the main button triggers the same action")
	for i in 11: await physics_frame
	key(KEY_F,true)
	key(KEY_F,false)
	check(game._night._buffered and game._night.mag==stock-2,"An early tap waits until the animation releases")
	game.set_map_open(true)
	for i in 6: await physics_frame
	game.set_map_open(false)
	for i in 18: await physics_frame
	check(not game._night._buffered and game._night.mag==stock-2,"Pausing discards pending actions")
	key(KEY_F,true)
	key(KEY_F,false)
	for i in 11: await physics_frame
	for i in 2:
		click(primary,true)
		click(primary,false)
	for i in 30: await physics_frame
	check(game._night.mag==stock-4 and not game._night._buffered,"Repeated early taps queue at most one action")
	var swap: Vector2=hud._switch.get_global_rect().get_center()
	click(swap,true)
	click(swap,false)
	check(not game._night.rifle and game._night.mag==stock-4, "A secondary button cannot also activate the world click")
	game.queue_free()
	await process_frame
