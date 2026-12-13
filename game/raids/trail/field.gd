extends Node3D
## Map-space objectives advance with the simulation, including pause and checkpoint retries.
const SignalFire := preload("res://raids/trail/signals.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Human := preload("res://characters/visuals/crew.gd")
const ESCORT_RANGE := 6.3
const LIGHTS := [Vector3(-15,0.05,16), Vector3(-17,0.05,24), Vector3(-5.5,0.05,23.9)]
const PATH := [Vector3(-16,0.04,21),Vector3(-18,0.04,17),Vector3(-18,0.04,13.5),Vector3(-10,0.04,13),Vector3(-2,0.04,13),Vector3(0,0.04,11.6)]
const PILES := [Vector3(3.45,0.05,13.4),Vector3(-11.3,0.05,14.1)]
var stocked := false
var loaded := false
const FIRE := Vector3(-3.8,0.05,14.4)
const START := {"winch":Vector3(14.2,0.1,-5.5), "lamps":Vector3(-8.7,0.12,15.15),
	"guide":Vector3(-11.15,0.12,19.4),"last":Vector3(-0.5,0.12,13.4)}
var task: String
var stage := 0
var cargo: Rescue
var tova: Node3D
var lamps: Array[SignalFire] = []
var work := 0.0
var objective := Vector3.ZERO
var instruction := ""
var _tend := 0.0
var _elapsed := 0.0
var _moving := 0.0
var _surface: ShaderMaterial
var _cue: Callable
var _previous := 0

func configure(key: String, winter, cue: Callable) -> void:
	task = key
	_cue = cue
	winter.set_evening(true)
	winter.set_story_weather("river" if task == "winch" else ("signal" if task == "lamps" else "pilot"))
	winter.get_node("Snowfall").position = Vector3(17.7,7.0,-9) if task == "winch" else Vector3(-7,7.0,18)
	if task == "winch":
		_surface = ShaderMaterial.new()
		_surface.shader = preload("res://assets/materials/mobile_river.gdshader") if winter._mobile else preload("res://raids/night/thaw.gdshader")
		_surface.set_shader_parameter("snow", preload("res://assets/textures/snow.jpg"))
		winter.get_node("FrozenRiver/Channel").material_override = _surface
		cargo = Rescue.new()
		add_child(cargo)
		cargo.build(winter)
		objective = Rescue.RELAY
	elif task == "lamps" or task == "guide":
		for at: Vector3 in LIGHTS:
			_brazier(winter, at, task == "guide")
		if task == "guide":
			tova = Human.new()
			tova.role = "traps"
			tova.identity = "Tova"
			add_child(tova)
			tova.position = Vector3(-11.65,0.05,22.4)
			tova.set_pose("injured")
			tova.rotation.y = -0.16
			objective = tova.position
		else:
			objective = LIGHTS.front()
	elif task == "last":
		_brazier(winter, FIRE, true)
		objective = PILES[0]
		_barricade(winter)
		for pos: Vector3 in PILES:
			var rack: Node3D = winter._branch(self, "Fuel", pos)
			for row in 4:
				for i in 4-row:
					var start := Vector3(-0.6,row*0.22+0.14,(i-1.5+row*0.5)*0.253)
					winter._beam(rack, start, start+Vector3.RIGHT*(1.14+0.11*sin(row*5+i)), 0.13, "log")
			for side: float in [-1,1]:
				winter._box(rack,Vector3(0,0.48,0.55*side),Vector3(0.12,0.97,0.11),"dark")
			winter._box(rack,Vector3(0,0.96,0),Vector3(1.05,0.06,0.29),"snow")
			winter._solid(rack,Vector3.UP*0.43,Vector3(1.05,0.86,0.96))

func _brazier(winter, at: Vector3, lit: bool) -> void:
	var lamp := SignalFire.new()
	add_child(lamp)
	lamp.build(winter, at)
	lamp.fuel = 1.0 if lit else 0.0
	lamps.append(lamp)

func _barricade(winter) -> void:
	# The three sections of the timber fence are cover, with two gaps to escape through.
	for center: Vector3 in [Vector3(-8.5,0,16.8), Vector3(0.6,0,19.5), Vector3(7.7,0,16.8)]:
		for n in 4:
			var start := center + Vector3(-1.55,0.13 + n*0.24,0)
			winter._beam(self,start,start+Vector3.RIGHT*3.1,0.123,"log")
		winter._box(self,center + Vector3.UP, Vector3(3.05,0.08,0.21),"snow")
		winter._solid(self, center + Vector3.UP*0.5,Vector3(3.05,1,0.25))
		for side: float in [-1,1]:
			winter._box(self,center+Vector3(side*1.25,0.53,-0.16),Vector3(0.13,1.12,0.11),"dark")

func _charge(delta: float, holding: bool, seconds: float) -> bool:
	_tend = minf(seconds, _tend + delta) if holding else maxf(0, _tend - delta*0.5)
	work = _tend / seconds
	if work < 1: return false
	_tend = 0
	_cue.call("bell", objective+Vector3.UP, -9)
	stage += 1
	work = 0
	return true

func _time_left() -> float:
	return (115.0 if stocked else 96.0) - _elapsed

func _waiting_to_refuel() -> bool:
	return loaded and lamps[0].fuel > 0.69

func hand_position(at: Vector3) -> Vector3:
	match task:
		"winch":
			if stage == 0: return Rescue.RELAY+Vector3(0.24,0.873,0)
			if stage == 1: return cargo.crank.to_global(Vector3(0,0.32,0.91))
		"guide":
			if stage == 0: return tova._elbows[0].to_global(Vector3(0,-0.185,0))
		"last":
			if _waiting_to_refuel(): return Vector3.INF
			if not loaded: return objective+Vector3(clampf(at.x-objective.x,-0.44,0.44),0.99,0)
			return lamps[0].rim(at)
		"lamps":
			if stage < lamps.size(): return lamps[stage].rim(at)
	return Vector3.INF

func _within_reach(feet: Vector3) -> bool:
	return feet.distance_to(objective) < 2.3

var endangered := false

func advance(delta: float, state, player, holding: bool) -> void:
	_elapsed += delta
	var feet: Vector3 = player.global_position
	var use := holding and _within_reach(feet)
	match task:
		"winch":
			if _time_left() <= 0 and stage < 2:
				state._end(false, "rescue")
				return
			if stage == 0 and _charge(delta, use, 1.6):
				cargo.tether.hide()
				objective = Rescue.WINCH
			cargo.advance(delta, stage == 1 and use and feet.distance_to(Rescue.WINCH) < 2.3)
			if stage == 1: work = cargo.ratio
			_surface.set_shader_parameter("sled", Vector2(cargo.raft.position.x, cargo.raft.position.z))
			_surface.set_shader_parameter("boots", Vector2(feet.x, feet.z))
			_surface.set_shader_parameter("stride", clampf(player.velocity.length()*0.25,0,1))
			_surface.set_shader_parameter("tow_speed", cargo._speed)
			if stage < 2:
				if floori(cargo.ratio * 12) > _previous:
					_previous += 1
					_cue.call("gate", Rescue.WINCH + Vector3.UP, -18)
				if cargo.ratio >= 1.0:
					stage = 2
					state.objective_done = true
		"lamps":
			if stage < LIGHTS.size():
				if _charge(delta, use, 1.4 if stocked else 2.4):
					lamps[stage-1].fuel = 1.0
					if stage < LIGHTS.size():
						objective = LIGHTS[stage]
					else:
						state.objective_done = true
		"guide":
			objective = tova.position
			if stage == 0:
				if _charge(delta, use, 1.8):
					tova.set_pose("limp")
			elif stage <= PATH.size():
				var target: Vector3 = PATH[stage-1]
				var offset: Vector3 = target - tova.position
				var separated := feet.distance_to(tova.position) > ESCORT_RANGE
				_moving = move_toward(_moving, 0.0 if separated or endangered else 0.76, delta * 1.7)
				var pace := _moving * (0.9 + 0.10*sin(_elapsed*5))
				tova.set_motion(pace)
				tova.rotation.y = lerp_angle(tova.rotation.y, atan2(-offset.x,-offset.z), 1-exp(-delta*5))
				tova.position = tova.position.move_toward(target, pace*delta)
				if tova.position.distance_to(target)<0.05:
					stage += 1
					if stage > PATH.size():
						state.objective_done = true
						tova.set_motion(0)
						tova.set_pose("brace")
		"last":
			var lamp := lamps[0]
			lamp.fuel = maxf(0.0, lamp.fuel - delta * (0.023 if stocked else 0.030))
			if lamp.fuel == 0:
				state._end(false, "fire")
				return
			if _charge(delta, use and not _waiting_to_refuel(), 1.15):
				if loaded:
					lamp.fuel = minf(1.0,lamp.fuel+0.66)
					objective = PILES[(stage / 2) % PILES.size()]
				else:
					objective = FIRE
				loaded = not loaded

func draw_status(hud, camera: Camera3D, feet: Vector3) -> void:
	# Read the new stage after the interaction so the old prompt cannot linger.
	var action := ""
	var detail := ""
	var escort := false
	var reached := _within_reach(feet)
	match task:
		"winch":
			if stage < 2:
				action = "release Iven’s line" if stage == 0 else "pull Iven ashore"
				detail = "   ·   %ds" % ceili(_time_left())
			else:
				instruction = "Clear the bank"
		"lamps":
			if stage < LIGHTS.size():
				action = "light the last signal fire" if stage == LIGHTS.size()-1 else "light the signal fire"
			else:
				instruction = "Clear the ridge"
		"guide":
			if stage == 0:
				action = "help Tova up"
			elif stage <= PATH.size():
				escort = true
				reached = feet.distance_to(objective) <= ESCORT_RANGE
				instruction = "Escort Tova to the gate" if reached else "Return to Tova"
			else:
				instruction = "Clear the trail"
		"last":
			if _waiting_to_refuel():
				instruction = "Hold the ridge"
			else:
				action = "feed the fire" if loaded else "fetch timber"
			detail = "   ·   Fire %d%%" % ceili(100*lamps[0].fuel)

	if escort or not action.is_empty():
		hud.guide(camera, objective + Vector3.UP*1.98, reached)
	else:
		hud.clear_guide()
	if reached and not action.is_empty():
		instruction = hud.hold_prompt(action, work)
	else:
		hud.context_action("")
		if not action.is_empty(): instruction = action.left(1).to_upper() + action.substr(1)
	instruction += detail
	hud._condition.text = instruction

