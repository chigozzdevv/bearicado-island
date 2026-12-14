extends SceneTree
## Run the opening route and optionally all fourteen nights through the shipping app.
const Island := preload("res://outpost/island.tscn")
const Journey := preload("res://raids/trail/journey.gd")
const DISTRICTS := {3:"harbour", 5:"pass", 6:"harbour", 8:"pass", 11:"ridge", 13:"river"}
const FOUNDING := {
	"harbour":{"stages":[0,1,2,3,4,5,6,7,8],"holds":[0,1,3,4,6],"timber":0},
	"pass":{"stages":[0,1,2,3,4,5,6],"holds":[0,1,2,3,4],"timber":0},
	"pine":{"stages":[0,1,2,3,4,5,6],"holds":[0,1,2,3,4,5],"timber":8},
	"cove":{"stages":[0,1,2,3,4,5,6],"holds":[0,1,2,3,4,5],"timber":10},
	"flats":{"stages":[0,1,2,3,4,5,6],"holds":[0,1,2,4],"timber":10},
	"wharf":{"stages":[0,1,2,3,4,5,6,7],"holds":[0,2,3,5],"timber":12}
}
const RELIEF := {
	"harbour": {"stages":[0,1,2], "holds":[0,2], "timber":8},
	"pass": {"stages":[0,1,2,3,4,5,6], "holds":[0,1,2,3,4], "timber":12},
	"ridge": {"stages":[0,1,2], "holds":[0,1], "timber":10},
	"river": {"stages":[0,1,2], "holds":[0,2], "timber":8},
}
var failures := 0
var total := 0.0
var app
var game
var menu
var weather := "offline"
var bells := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures += 1

func press(title: String) -> bool:
	for button in menu._column.find_children("*","Button",true,false):
		if button.accessibility_name == title and not button.disabled:
			button.pressed.emit()
			return true
	check(false,"Missing button "+title+" on "+menu.page)
	return false

func run():
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	app = Island.instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 45000
	while app._menu.page == "loading" and Time.get_ticks_msec() < deadline:
		await process_frame
	if app._menu.page != "home":
		check(false,"Loading reaches the main menu")
		return await finish()
	menu = app._menu
	game = app._village
	game._villagers.bell_struck.connect(func(): bells += 1)
	if OS.get_cmdline_user_args().has("--red"): weather = "red"
	if OS.get_cmdline_user_args().has("--storm"): weather = "storm"
	if weather != "offline":
		game._expansion.quote = {"price":47 if weather=="red" else 46, "high":50, "low":45, "at":int(Time.get_unix_time_from_system())}
	if not press("About"): return await finish()
	check(menu.page=="about","About explains the island")
	menu._back()
	if not press("Play"): return await finish()
	for id in ["river", "ridge"]:
		check(game.preparation.active and not menu.visible,"Play starts in the yard")
		check(game.preparation._forecast.kind == weather,"Weather applied in the yard")
		if weather == "red": check("SOLdium" in game.preparation._scroll.message and game.preparation._scroll.visible,"Falling SOL unfurls a river warning")
		if id == "river":
			var before: float = game.preparation.remaining
			app._pause()
			for frame in 80: await physics_frame
			check(is_equal_approx(game.preparation.remaining,before),"Pause freezes preparation")
			if not press("Resume"): return await finish()
		await gather("timber",Vector3(-5.70,0,5.4))
		await gather("stock",Vector3(4.55,0,-0.25))
		var before_bell := bells
		await gather("bell",game._villagers.bell_position() + Vector3.FORWARD)
		check(bells > before_bell, "Early start sounds the bell")
		check(game._night.departure and game._night.departure.travelling and game._passage==0 and
			game._player.position.distance_to(game._villagers.bell_position()) < 2.,
			"The bell opens the way without moving the keeper")
		for i in 120: await physics_frame
		if game.preparation.active:
			check(false,"Bell starts watch")
			return await finish()
		for index in 3:
			var mission = game._night
			if not mission or mission.journey != Journey.LEGS[id][index]:
				check(false,"Wrong encounter or returning menu")
				return await finish()
			check(not menu.visible and not game._hud._radio.visible, "Started "+mission.journey+" in world")
			check(mission.reserve>=40 and mission._spec.stores.size()==2 and mission._spec.conditions==weather,"Supplies and conditions carried forward")
			await play(mission)
			if not mission.round.held: return await finish()
			var watches: Array = game._watch_record.history(id)
			check(watches.size()==index+1 and watches[index].run.length()==64 and watches[index].kills.size()==mission.round.bears_stopped and watches[index].hp==mission.round.player_health,"Route record matches "+mission.journey)
			if index < 2:
				check(not game._expansion.practice_can_claim(id) and Journey.index(id) == index + 1, "Saved progress without granting territory")
			if id=="river" and index<2:
				var camera: Camera3D = game._player.view_camera()
				var eye := camera.global_transform
				var sled: Node3D = mission.convoy.sled if index==0 else mission.field.crossing.sled
				var mara: Node3D = mission.convoy.runner if index==0 else mission.field.crossing.runner
				var iven: Node3D = mission.field.cargo.iven if index==1 else null
				for f in 3: await physics_frame
				var next = game._night
				if index==0:
					check(next.field.crossing.sled==sled and next.field.crossing.runner==mara,
						"Mara leaves the same sled at the landing")
				else:
					var crew: Dictionary = game._villagers.defense.members
					check(crew.Mara.actor==mara and crew.Iven.actor==iven,
						"The people rescued at the river take up their own posts")
				check(not game._fade.visible and camera.global_position.distance_to(eye.origin)<.21 and camera.global_basis.z.dot(eye.basis.z)>.968,
					"The keeper continues on foot at the river")
				for f in 107: await physics_frame
			elif id=="ridge" and index<2:
				var scout: Node3D = mission.field.tova
				var lamp: Node3D = mission.field.lamps[0]
				var camera: Camera3D = game._player.view_camera()
				var eye := camera.global_transform
				var medic: Node3D = mission.field.helper
				for f in 3: await physics_frame
				var next = game._night.field
				check(next.tova==scout and lamp.get_parent()==next and next.helper==medic,
					"Tova and the signal fires stay in place at "+next.task)
				check(not game._fade.visible and camera.global_position.distance_to(eye.origin)<.21 and camera.global_basis.z.dot(eye.basis.z)>.968,
					"The keeper continues on foot without a camera cut")
				for f in 107: await physics_frame
			else:
				for i in 110: await physics_frame
		check(menu.page == "village" and game._expansion.practice_can_claim(id),"Completed "+id+" opens the claim")
		check(game._expansion.practice_owned(id)==false and not game._expansion.deed(id),"Clearing does not claim wallet land")
		var prior := int(game._winter_watch.state.night)
		var retry := {"territory":id,"replay":false}
		check(game.Cycle.settle(retry,null,game._winter_watch)==OK and game._winter_watch.state.night==prior,"Re-verifying a clear never advances winter twice")
		check(preload("res://tests/deeds.gd").confirm(game._expansion,id)==OK,"Wallet confirmed "+id)
		menu.update_event(game.live_event())
		if not press("Continue"): return await finish()
	check(game._winter_watch.state.night==3 and game._winter_watch.state.held==2 and game.preparation.active,"Both routes feed one continuing winter")
	check(total >= 300.0, "Six encounters span at least five minutes after shorter regroup windows")
	if "--winter" in OS.get_cmdline_user_args():
		await play_winter()
	print("SIMULATED PLAY SECONDS ", total)
	await finish()

func play_winter() -> void:
	for n in range(3,15):
		print("NIGHT ", n," ",game._expansion.secured_plots())
		if not game.preparation.active:
			check(false,"Yard after night "+str(n-1))
			return
		await gather("timber",Vector3(-5.70,0,5.4))
		await gather("stock",Vector3(4.55,0,-0.25))
		if not game.preparation.delivery.trail_site.is_empty():
			await hike(game.preparation.delivery.trail_site)
		else:
			await gather("bell",Vector3(7.1,0,3.45))
			for i in 120: await physics_frame
		if game.preparation.active:
			check(false, "Bell starts watch")
			return
		var watch = game._night
		var expected: String = DISTRICTS.get(n,"")
		var balance: int = game._expansion.practice_timber()
		check(watch.district == expected, "Night %d starts %s" % [n,expected if expected else "village defense"])
		if expected:
			check(watch.field != null and not watch.round.objective_done and watch.round.landing_yield == 0,
				expected+" starts with work outstanding and no payout")
		await play(watch)
		if not watch.round.held: return
		for frame in 110: await physics_frame
		if expected and n not in [3,5]:
			check(game._expansion.practice_timber() == balance + RELIEF[expected].timber,
				"%s credits exactly %d timber at dawn" % [expected,RELIEF[expected].timber])
		if n<14:
			if menu.visible and menu.page=="village":
				check(preload("res://tests/deeds.gd").confirm(game._expansion,game._expansion.selected)==OK,"Wallet confirmed "+game._expansion.selected)
				menu.update_event(game.live_event())
				if not press("Continue"): return
			elif game.session_finished(): game._next_session()
			for frame in 3: await physics_frame
	var final: Dictionary = game._winter_watch.state
	check(final.night == 15 and final.held == 14, "Reached the last dawn by playing all fourteen nights")
	check(game._expansion.secured_plots().size() == 4, "Secured all four routes in the same winter")

func finish():
	app.queue_free()
	# Let the last frame's audio callbacks release their playback references.
	for i in 3: await process_frame
	OS.delay_msec(90)
	quit(1 if failures else 0)

func use_action() -> void:
	var hud = game._hud
	if hud.is_touch:
		var finger := InputEventScreenTouch.new()
		finger.index = 3
		finger.position = hud._action.get_global_rect().get_center()
		finger.pressed = true
		root.push_input(finger,true)
		finger.pressed = false
		root.push_input(finger,true)
	else:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = true
		game._input(event)
		event.pressed = false
		game._input(event)

func gather(key: String, goal: Vector3) -> void:
	var hero = game._player
	var tapped := false
	for frame in 500:
		await physics_frame
		if game.preparation.stores.has(key) or not game.preparation.active or game._passage > 0: break
		var stick: Vector3 = hero._head.global_basis.inverse() * (goal - hero.global_position)
		hero.touch_input = Vector2(stick.x,stick.z).limit_length()
		if game.preparation._near == key and not tapped:
			tapped = true
			use_action()
	hero.touch_input = Vector2.ZERO
	check(game.preparation.stores.has(key) or (key=="bell" and (not game.preparation.active or game._passage>0)),"Reached "+key+" at "+str(hero.position))

func hike(id: String) -> void:
	var previous: Vector3 = game._player.position
	var longest := 0.0
	var hiked := 0.0
	var steps := 0
	for i in 2000:
		await physics_frame
		var at: Vector3 = game._player.position
		longest=maxf(longest,at.distance_to(previous))
		hiked += at.distance_to(previous)
		previous = at
		if not game.preparation.active: break
		var guide: Vector2 = game._hud._radar.goal
		var move: Vector3 = game._player._head.global_basis.inverse()*(Vector3(guide.x,0,guide.y)-at)
		game._player.touch_input=Vector2(move.x,move.z).limit_length()
		if steps!=game.preparation.delivery._leg or i%600==599:
			print("WALK ",id," ",at," to ",guide," at ",i)
			steps=game.preparation.delivery._leg
	game._player.touch_input=Vector2.ZERO
	check(game._night.on_foot and not game.preparation.active and longest<0.24 and hiked>11.0,
		"Walked %.1fm to %s without a camera cut or a jump" % [hiked,id])
	if game.preparation.active:
		game.preparation.remaining=0.001
		for frame in 114: await physics_frame

func site_goal(field,feet:Vector3) -> Vector3:
	var point: Vector3 = field.objective
	match field.task:
		"pass":
			if field.stage==0: return field.objective+Vector3(.034,0,.683)
			if field.stage==1: return field.objective+Vector3(1.364,0,.54)
			if field.stage==2: return field.objective+Vector3(.717,0,.761)
			if field.stage==3: return field.Foundry.LEVER+Vector3(.308,-.808,.823)
			if field.stage==4: return point+Vector3(.031,0,1.027)
			return field.Foundry.LIFT+Vector3(.078,0,1.748)
		"harbour":
			if field.stage==0: return point+Vector3(0.93,0,0.5)
			if field.stage==1: return point+Vector3(0.45,0,-0.94)
			if field.stage<4: return point+Vector3(0.46,0,-0.56) if point.z>26 else point
			if field.stage==4: return field.Davit.POST
			if field.stage==5 or feet.z>24.9: return Vector3(-22.55,0,24.4)
			if field.stage==6: return point+Vector3(-.26,0,1.12)
			if field.stage==7: return point+Vector3(.18,0,1.53)
			return point+Vector3(1.32,0,-1.38)
		"pine":
			if field.stage==1: return point
			if field.stage==2: return point+Vector3(0,0,0.99)
			if field.stage==3:
				if feet.x < -17.87: return Vector3(-17.48,0,-8.93)
				return point+Vector3(.28,0,1.01)
			if field.stage==4: return point+Vector3(.15,0,1.114)
			if field.stage==5: return point+Vector3(-.11,0,-1.)
			if field.complete: return point+Vector3(-1.48,0,-.96)
			return point+Vector3(0.33,0,1.15)
		"cove":
			if field.stage>=4:
				if feet.x>24.97 and absf(feet.z-point.z)>1.11: return Vector3(24.57,0,feet.z)
				if field.complete: return point+Vector3(-1.86,0,-.34)
				return point+Vector3(-1.17,0,-.16)
			if field.stage%2==0 and field.stage<4: return point+Vector3(1.0,0,0.63)
			return point+Vector3(-1.08,0,0.19)
		"flats":
			if field.stage>=4:
				if feet.z>18.52: return Vector3(4.8,0,17.42)
				return point+Vector3(-1.41,0,0.)
			if field.stage<2: return point+Vector3(0,0,1.03)
			return point+Vector3(0,0,-1.02)
		"wharf":
			if field.stage==1: return point
			if field.stage==3:
				if feet.z>7.44 and feet.x>-24.9: return Vector3(-24.47,.1,6.99)
				return point+Vector3(.95,0,.02)
			if field.stage==4: return Vector3(-26.52,.1,7.13)
			if field.stage==5: return point+Vector3(.891,0,.031)
			if field.stage>5: return Vector3(-25.67,.1,6.64)
			return point+Vector3(0,0,0.83)
	return point+Vector3(1.12,0,0.55)

func play(night):
	var hero = game._player
	var state = night.round
	var field = night.field
	var district: String = night.district
	var max_bear_height:=0.0
	var stages := []
	var holds := []
	var retry := 0
	var clear_path := true
	var escort: PhysicsShapeQueryParameters3D
	var medic: bool = district=="harbour" and night.pack.worksite!=null
	var pickup_error := INF
	var runner_faced_pack := false
	var fence_defended := false
	var fence_contact := false
	var feed_delta := 0.
	var seen_split := false
	var returning := PhysicsShapeQueryParameters3D.new()
	var torso := CapsuleShape3D.new()
	torso.height = 1.33
	torso.radius = .21
	returning.shape = torso
	returning.collision_mask = 1
	var blocked := {}
	var visits := {}
	var separation := INF
	var start := hero.global_position as Vector3
	var previous := start
	var stride := 0.
	var went_through := false
	var reaching: bool = night.journey=="guide" or (district=="harbour" and not medic)
	var contact_frames := 0
	var lift := 0.
	var grip_error := 0.
	if night.journey == "guide" or medic:
		escort = PhysicsShapeQueryParameters3D.new()
		escort.collision_mask = 1
		escort.shape = (field.runner.person if medic else field.tova).get_node("VillagerBody").get_child(0).shape
	var min_height := 1.
	var max_height := 0.
	for i in (9600 if night.pack.worksite else 18000):
		await physics_frame
		if reaching and field.stage==0 and hero.reach.contact and hero.reach.mode=="assist" and field.work>0.:
			var patient = field.tova if night.journey=="guide" else field._worker
			var palm: Vector3 = hero._hands._arms[0].to_global(hero.reach.palm())
			contact_frames+=1
			lift = maxf(lift,1.-patient._kneel)
			grip_error = maxf(grip_error,palm.distance_to(field.hand_position(hero.position)))
			if field.work>.15:
				var camera: Camera3D = hero.view_camera()
				var eyes: Vector3 = patient._head.to_global(Vector3(0,.104,-.069))
				var height := root.get_visible_rect().size.y
				min_height = minf(min_height,camera.unproject_position(eyes).y/height)
				max_height = maxf(max_height,camera.unproject_position(palm).y/height)
		if night.departure and not night.departure._shut:
			stride = maxf(stride,hero.global_position.distance_to(previous))
			previous = hero.global_position
			if night.departure.crossing:
				if absf(previous.x-17.)<.25 and absf(previous.z-2.03)<1.: went_through=true
			elif absf(previous.z-10.)<.25 and absf(previous.x)<1.9: went_through=true
		if night.journey=="gate" and i%6==0:
			if night.returning.size()==2:
				separation = minf(separation,night.returning.Mara.position.distance_to(night.returning.Iven.position))
			for id in night.returning:
				var w = game._villagers.defense.members[id]
				if w.arrival.is_empty():
					visits[id] = true
				elif not blocked.has(id):
					returning.transform.origin = w.actor.global_position + Vector3.UP*.94
					var hit := game.get_world_3d().direct_space_state.intersect_shape(returning,1) as Array
					if not hit.is_empty():
						blocked[id] = [w.actor.global_position,hit.front().collider.get_path()]
		if district and field.stage not in stages:
			stages.append(field.stage)
			if night.pack.worksite: print("STAGE ",district," ",field.stage," ",i/60.0," ",hero.position," ",field.instruction)
		if game.session_finished(): break
		if district=="pine":
			if field.stage==4 and field.saw.holder.visible and field.saw._feed.visible:
				var raw_end: float = field.saw._feed.global_position.x+field.saw._feed.scale.x*field.Lumber.LENGTH*.5
				var cut_end: float = field.saw.holder.global_position.x-field.saw.holder.scale.x*field.Lumber.LENGTH*.5
				feed_delta = maxf(feed_delta,absf(raw_end-cut_end))
				seen_split = true
			if field.complete and night.pack.alive()>0:
				fence_defended = true
				if not fence_contact:
					var rail: Vector3 = field.Saw.POST+field.Saw.CENTER
					var ray := PhysicsRayQueryParameters3D.create(rail+Vector3.BACK,rail+Vector3.FORWARD,1)
					var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
					fence_contact = hit.get("collider")==field.saw.shutter
		if medic:
			if field.stage==4 and field.work>.15 and hero.reach.contact:
				var grip: Vector3 = hero._hands._arms[0].to_global(hero.reach.palm())
				pickup_error = minf(pickup_error,grip.distance_to(field.davit.case.to_global(field.Davit.HANDLE)))
			if field.stage==7 and night.pack.alive() and night.pack.escort == field.runner.person:
				runner_faced_pack = true
		if escort and i % 6 == 0:
			escort.transform.origin = (field.runner.person if medic else field.tova).global_position + Vector3.UP*0.92
			if not game.get_world_3d().direct_space_state.intersect_shape(escort,1).is_empty():
				clear_path = false
		if night.braces.active:
			var site: String = state.opening_side()
			if not night.braces._fitted.is_empty(): site = "river" if site == "gate" else "gate"
			var goal := Vector3(8.5,0,7.1)
			if site == "gate" and hero.position.z>6.0: goal = Vector3(0,0,7.5)
			if site == "river" and hero.position.x>7.6: goal = Vector3(10.6,0,2.03)
			if site == "gate" and hero.position.x>9.1 and hero.position.z<2.6: goal=Vector3(8.7,0,2.04)
			if night.braces.supplies:
				if not night.braces.supplies.loaded():
					site = "timber"
					goal = night.braces.supplies.pickup_goal(hero.position)
				else:
					goal = Vector3(0,0,8.05) if site=="gate" else Vector3(10.68,0,2.03)
			var walk: Vector3 = hero._head.global_basis.inverse() * (goal-hero.global_position)
			hero.touch_input = Vector2(walk.x,walk.z).limit_length()
			if not night.action.busy and night.action.key==site and i>=retry:
				use_action()
				retry = i+21
			continue
		if i == 50 and night.journey == "guide":
			check(field.tova._kneel > 0.85,"Tova starts injured")
		if i == 300 and night.journey == "guide":
			check(field.tova._limp > 0.85,"Tova shifts weight onto her good leg")
		var eye: Vector3 = hero.view_camera().global_position
		var target: Node3D
		var visible := Vector3.ZERO
		var best := INF
		for b in night.pack.bears:
			if b.hp <= 0: continue
			max_bear_height=maxf(max_bear_height,b.global_position.y)
			# Only interact with a visible point on the character. The lower
			# part of a small bear can be hidden by the repaired boards.
			for height in [0.98, 1.44, 1.61]:
				var at: Vector3 = b.global_position + Vector3.UP * b.size * height
				if eye.distance_squared_to(at) >= best: continue
				var ray = PhysicsRayQueryParameters3D.create(eye, at, 1|4)
				if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					best = eye.distance_squared_to(at)
					visible = at
					target = b
					break
		if target:
			var aim: Vector3 = visible - eye
			hero.set_view(atan2(-aim.x,-aim.z),atan2(aim.y,Vector2(aim.x,aim.z).length()),true)
			if not night.mag: night.reload()
			elif night._cooldown <= 0 and night._reload <= 0: night.press_action()
		var goal: Vector3 = hero.position
		var work_now := false
		if night.departure and night.departure.travelling:
			goal = night.departure.goal
		elif night.convoy and not state.delivered:
			goal = night.convoy.sled.position + Vector3(-0.65,0,1.7)
			work_now = not state.sled_freed
			if night.convoy.needs_ramp():
				work_now = true
				goal = night.convoy.LATCH + Vector3(0.4,0,0.91)
		elif field:
			goal = field.objective + Vector3(1.12,0,0.55)
			if night.journey=="winch" and field.stage>=2: goal = field.objective
			if night.pack.worksite or district=="pass":
				goal = site_goal(field,hero.position)
			if district == "river" and field.stage <= 1:
				# Regression: approaching diagonally used to snag the trading counter.
				goal = field.objective + Vector3(1.05,0,0.83)
			if district:
				var action = game._hud._action
				var use: bool = action.visible and not action.disabled
				work_now = use
				if use and field.work >= 0.5 and field.stage not in holds:
					holds.append(field.stage)
			else:
				work_now = true
		elif night.journey in ["gate",""] or night._spec.get("mode")=="winter":
			var near: String = night.posts.closest(hero.position)
			work_now = near != "" and state.health[near] < state.max_health[near]
			var gate: bool = night.pack.alive_at("gate") > 0
			var river: bool = night.pack.alive_at("river") > 0
			if gate and river:
				gate = night._spec.get("route_side") == "gate" or (night._spec.get("route_side") != "river" and (target != null or i % 720 < 360))
			if gate or (not night.pack.alive() and state._sides[0]=="gate"):
				goal = Vector3(0,0,8.95) if hero.position.z > 6.0 else Vector3(8.5,0,7.1)
			else:
				goal = Vector3(10.9,0,2.04) if hero.position.x > 7 else Vector3(8.5,0,7.1)
			if hero.position.x>9.1 and hero.position.z<2.6 and goal.z>6: goal=Vector3(8.7,0,2.04)
			if hero.position.z>3.6 and hero.position.x>7 and goal.x>10: goal=Vector3(8.7,0,2.04)
		# A combat input releases a grip. Tap again when the lane is clear.
		if work_now and not target and not night.action.busy and i>=retry and game._hud._action.visible and not game._hud._action.disabled:
			use_action()
			retry = i+21
		var stick: Vector3 = hero._head.global_basis.inverse() * (goal - hero.global_position)
		hero.touch_input = Vector2(stick.x,stick.z).limit_length()
		if i % 1200 == 0:
			print(night.journey," ",state.phase, " t ",i/60," hero ",hero.position.snapped(Vector3.ONE*0.1)," hp ",state.player_health," stopped ",state.bears_stopped," target ",goal," ",field.instruction if field else "")
			for b in night.pack.bears:
				if b.hp > 0: print("  ", b.kind," ", b.state, " ", b.position)
	hero.touch_input = Vector2.ZERO
	if district:
		var contract: Dictionary = FOUNDING[district] if night.pack.worksite else RELIEF[district]
		check(stages == contract.stages and holds == contract.holds,
			"%s stages %s, completed taps %s" % [district,stages,holds])
		check(state.objective_done and state.landing_yield == contract.timber,
			"%s completed for %d timber" % [district,state.landing_yield])
	if district=="cove":
		var shutter: Vector3 = field.Curing.SLOT
		var ray := PhysicsRayQueryParameters3D.create(shutter+Vector3.LEFT,shutter+Vector3.RIGHT,1)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
		check(hit.get("collider")==field.smoker.closed and field.smoker.smoke.emitting,"The curing shed closes behind its load")
	if district=="pine":
		check(seen_split and feed_delta<.005,"Cut length follows the log through the frame (%.2f mm)" % (1000.*feed_delta))
		check(fence_defended and fence_contact and field.saw.holder.position.distance_to(field.cargo+field.Saw.CENTER)<.01,"A solid timber fence faces the last pack")
	if medic:
		check(pickup_error < .015, "The case lands in the glove (%.1f mm)" % (1000*pickup_error))
		check(runner_faced_pack and clear_path, "The pack reaches the runner on an open path")
		check(field.runner._placing>=1.0 and field.davit.case.global_position.distance_to(field.port.get_node("FishersSledge").position)<1.17,"The same case reaches the sled")
	if night.departure:
		check(went_through and stride<.24 and night.departure._shut and night.departure._door.transform.is_equal_approx(night.departure._rest),
			"The keeper walks through a moving gate that swings shut behind them (%.3f m)" % stride)
	if night.journey == "gate":
		check(separation>.68,"Mara and Iven leave space for each stride (%.3f m)" % separation)
		check(blocked.is_empty() and visits.size()==2, "Both runners pass the lodge and reach their posts unhindered %s" % str(blocked))
		check(night.braces.left == 0 and night.braces._fitted.size() == int(night._spec.cargo / 6), "Every delivered bundle fitted on the walk between posts")
		check(state._crew_members.gate.front() == "Iven" and state._crew_members.river.front() == "Mara", "Both rescues return to lead their posts")
	if night.journey == "lamps":
		check(field.found and field.objective==field.tova.position and state._work_step==3, "All three signals lead to the missing patrol")
	if night.journey == "winch":
		check(field.cargo.ashore and field.cargo.iven.global_position.x < 13.4, "The rescue completes on the bank")
		check(field.north.through and field.north.sheltered, "Iven and the keeper are both inside the palisade")
	if reaching and state.held:
		check(min_height>.08 and max_height<.94,"The face and grip remain on screen during the lift (%.3f to %.3f)" % [min_height,max_height])
		check(contact_frames>45 and lift>.95 and grip_error<.006,
			"The keeper supports a moving wrist through the rise (%d frames, %.3f m)" % [contact_frames,grip_error])
	if night.journey == "guide":
		check(clear_path, "Tova clears the trees, signal fires and moving gate")
		check(field.tova.position.z < 8.5 and field._opening == 1.0, "Tova makes it through the gate before the trail clears")
	total += state.elapsed
	check(max_bear_height < 1.2, "Pack stays on the terrain")
	if state.held and night._spec.has("expected"):
		check(state.bears_stopped==night._spec.expected,"Pack matches the watch forecast (%d)" % night._spec.expected)
	check(state.held, "%s in %.1fs stopped %d health %d reason %s" % [night.journey if night.journey else night._spec.id,state.elapsed,state.bears_stopped,state.player_health,state.loss_reason])
