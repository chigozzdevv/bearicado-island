extends SceneTree
## Bounded-input rehearsal for the two critical outdoor encounters. These are
## repeatable stress cases, not measurements of real players or win rates.
const Island := preload("res://outpost/island.tscn")
const Cycle := preload("res://world/island_cycle.gd")
const Journey := preload("res://raids/trail/journey.gd")
const TRIALS := {
	"quick": [0.18, 215.0, 0.36, 0.9],
	"steady": [0.34, 144.0, 0.49, 2.2],
	"slow": [0.56, 95.0, 0.65, 3.6],
	"hesitant": [0.74, 81.0, 0.87, 6.0]
}
var app
var game
var hero
var failures := 0
var contacts := 0
var hits_taken := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func run() -> void:
	app = Island.instantiate()
	root.add_child(app)
	while app._menu.page == "loading": await process_frame
	game = app._village
	hero = game._player
	for leg in ["crossing","last"]:
		for style in TRIALS:
			await trial(leg,style,"offline")
		await trial(leg,"steady","storm")
	app.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)

func trial(leg: String, style: String, weather: String) -> void:
	var values: Array = TRIALS[style]
	var parcel := "river" if leg == "crossing" else "ridge"
	var leg_number: int = Journey.LEGS[parcel].find(leg)
	Journey.remember(parcel,{"leg":leg_number})
	var plan: Dictionary = Cycle.build(game._expansion,game._winter_watch,parcel)
	Cycle.equip(plan, {"timber":true,"stock":true}, weather)
	game._open(plan)
	app._start()
	var night = game._night
	var eye: Camera3D = hero.view_camera()
	var state = night.round
	contacts = 0
	hits_taken = 0
	night.pack.confirmed.connect(func(_point: Vector3, _ratio: float): contacts += 1)
	night.pack.damaged_player.connect(func(_amount: int): hits_taken += 1)
	var focus := -1
	var latency := 0.0
	var action_delay := 0.0
	var shots := 0
	var waiting := 0.0
	var breaks := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1947
	var bias := Vector2.ZERO
	for tick in 9000:
		await physics_frame
		if game.session_finished() or state.phase == "complete": break
		var goal: Vector3 = hero.position
		if night.convoy and not state.delivered:
			goal = night.convoy.sled.position + Vector3(-0.65,0,1.70)
			if night.convoy.needs_ramp(): goal = night.convoy.LATCH + Vector3(0.4,0,0.91)
		elif night.field:
			goal = night.field.objective + Vector3(1.12,0,0.55)
		var walk: Vector3 = hero._head.global_basis.inverse() * (goal - hero.position)
		hero.touch_input = Vector2(walk.x, walk.z).limit_length(0.84) if tick>45 else Vector2.ZERO
		night.repair_held = game._hud._action.visible and not game._hud._action.disabled
		# A drag turns away from the work point. Finish a pickup before
		# tracking another bear unless one is already on top of us.
		var closest := INF
		var seen := -1
		var point := goal + Vector3.UP * 1.0
		var origin := eye.global_position
		for bear in night.pack.bears:
			if bear.hp <= 0: continue
			for height in [1.15,1.48]:
				var at: Vector3 = bear.global_position + Vector3.UP * bear.size * height
				var distance := origin.distance_to(at)
				if distance >= closest or not night.pack._visible_line(origin,at): continue
				point = at
				closest = distance
				seen = bear.id
				break
		if night.repair_held and closest > 3.2:
			focus = -1
			continue
		if seen != focus:
			focus = seen
			latency = values[0]
			bias = Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.15,1.0)
		if night.pack.alive()==0:
			waiting += 1.0/60
			breaks = maxf(breaks, waiting)
		else:
			waiting = 0
		latency -= 1.0/60
		action_delay -= 1.0/60
		if latency > 0: continue
		var delta := point - origin
		if focus < 0 and Vector2(delta.x,delta.z).length()<1.8: continue
		var turn := Vector2(angle_difference(hero._yaw_goal, atan2(-delta.x,-delta.z)), asin(delta.normalized().y) - hero._pitch_goal)
		if focus >= 0: turn += bias * deg_to_rad(values[3])
		hero.look_delta(-turn.limit_length(deg_to_rad(values[1])/60.0)/0.0025)
		if focus < 0 or action_delay>0: continue
		if night.mag==0 and night.reserve>0:
			night.reload()
		elif night.mag==0 and night.rifle:
			night.switch_weapon()
		elif turn.length()<0.036 and night._reload<=0.0 and night._switch<=0:
			night.fire()
			shots += 1
			action_delay = values[2]
			bias = Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.15,1.0)
	print("TRIAL ",leg," ",weather," ",style," win=",state.held," health=",state.player_health," interruptions=",night.danger.interruptions," impacts=",hits_taken," landed=",contacts,"/",shots," stopped=",state.bears_stopped," longest_gap=",snappedf(breaks,0.1)," time=",snappedf(state.elapsed,0.1)," reason=",state.loss_reason)
	if state.phase != "complete" or (style in ["quick","steady"] and not state.held):
		failures += 1
		printerr("FAIL ",leg," ",weather," ",style," ",state.phase," ",hero.position)
	# Allow timing jitter while catching the former 15-second wait and
	# an encounter where delayed turns carry no risk to the defender.
	if leg == "last" and (breaks > 9.0 or (style == "slow" and hits_taken == 0)):
		failures += 1
		printerr("FAIL last fire pacing ",weather," ",style," gap=",breaks," impacts=",hits_taken)
	hero.touch_input = Vector2.ZERO
	app._leave()
	await process_frame
