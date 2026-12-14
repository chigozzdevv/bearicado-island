extends Node3D
## Map-space objectives advance with the simulation, including pause and checkpoint retries.
const SignalFire := preload("res://raids/trail/signals.gd")
const North := preload("res://raids/trail/north.gd")
const Rescue := preload("res://raids/trail/rescue.gd")
const Human := preload("res://characters/visuals/crew.gd")
const Villagers := preload("res://outpost/villagers.gd")
const ESCORT_RANGE := 6.3
const LIGHTS := [Vector3(-15,0.05,16), Vector3(-17,0.05,24), Vector3(-5.5,0.05,23.9)]
const PATH := [Vector3(-16,0,21),Vector3(-18,0,17),Vector3(-17.35,0,14.1),Vector3(-10,0,13),Vector3(-2,0,13),Vector3(0,0,11.6)]
const PILES := [Vector3(3.45,0.05,14.31),Vector3(-11.3,0.05,14.1)]
var stocked := false
const Watchfire := preload("res://world/scenery/watchfire.gd")
const Batch := preload("res://world/scenery/batch.gd")
const Woodpile := preload("res://raids/trail/woodpile.gd")
var wood: Woodpile
var loaded := false
var haul := preload("res://characters/defender/portage.gd").new()
const FIRE := Vector3(-3.8,0.05,14.4)
const PASSAGE := Vector3(0,0,12.17)
const START := {"winch":Vector3(14.2,0.1,-5.5), "lamps":Vector3(-8.7,0.12,15.15),
	"guide":Vector3(-11.15,0.12,19.4),"last":Vector3(-0.5,0.12,13.4)}
var task: String
var stage := 0
var cargo: Rescue
var crossing: Node3D
var north: North
var tova: Node3D
var helper: Human
var _safe := 0.0
var found := false
var _past_birches := false
var lamps: Array[SignalFire] = []
var work := 0.0
var objective := Vector3.ZERO
var instruction := ""
var _tend := 0.0
var _elapsed := 0.0
var _rising := 0.0
var _gate: Node3D
var _closed: Transform3D
var _opening := 0.0
var _shelter := Vector3(0.82,0,5.39)
var _surface: ShaderMaterial
var _cue: Callable
var _previous := 0

func continue_patrol(from) -> void:
	tova = from.tova
	tova.reparent(self)
	if from.task == "lamps":
		for lamp: SignalFire in from.lamps:
			lamp.reparent(self)
			lamps.append(lamp)
	else:
		helper = from.helper
		if helper: helper.reparent(self)
		_shelter = from._shelter
		_safe = from._safe
		_gate = from._gate
		from._gate = null
		_closed = from._closed
		_opening = 1.
		_turn_gate()
		for lamp: SignalFire in from.lamps:
			lamp.reparent(self)
			lamp.burn_out()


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
		_surface.set_shader_parameter("rime",winter.RIME)
		_surface.set_shader_parameter("wind_map",winter.CHOP)
		winter.get_node("FrozenRiver/Channel").material_override = _surface
		cargo = Rescue.new()
		add_child(cargo)
		cargo.build(winter)
		cargo.guided = true
		north = North.new()
		add_child(north)
		north.build(winter,crossing!=null)
		objective = Rescue.RELAY
	elif task == "lamps" or task == "guide":
		if lamps.is_empty():
			for at: Vector3 in LIGHTS:
				_brazier(winter, at, task == "guide")
		if task == "guide":
			_gate = winter.get_node("GateFront")
			_closed = _gate.transform
		if not tova:
			tova = Human.new()
			tova.role = "traps"
			tova.identity = "Tova"
			add_child(tova)
			tova.position = Vector3(-11.65,0,22.4)
			tova.set_pose("injured")
			tova.rotation.y = -1.32 if task == "lamps" else -.16
			tova.patrol = Human.Patrol.new()
			tova.patrol.equip(tova,winter._materials)
		objective = tova.position if task == "guide" else LIGHTS.front()
	elif task == "last":
		_brazier(winter, FIRE, true)
		objective = PASSAGE if helper else PILES[0]
		_barricade(winter)
		wood = Woodpile.new()
		wood.build(self,winter,PILES)

func _exit_tree() -> void:
	if is_instance_valid(_gate):
		_gate.transform = _closed

func _brazier(winter, at: Vector3, lit: bool) -> void:
	var lamp := SignalFire.new()
	add_child(lamp)
	lamp.build(winter, at)
	lamp.fuel = 1.0 if lit else 0.0
	lamps.append(lamp)

func _barricade(winter) -> void:
	# The three sections of the timber fence are cover, with two gaps to escape through.
	for center: Vector3 in [Vector3(-8.5,0,16.8), Vector3(0.6,0,19.5), Vector3(7.7,0,16.8)]:
		Batch.mount(self,winter._materials,"LogWall",Watchfire.wall).position = center
		winter._solid(self,center+Vector3.UP*.5,Vector3(3.05,1,.25))

func _charge(delta: float, holding: bool, seconds: float) -> bool:
	if holding: _tend = minf(seconds, _tend + delta)
	work = _tend / seconds
	if work < 1: return false
	_tend = 0
	_cue.call("bell", objective+Vector3.UP, -9)
	stage += 1
	work = 0
	return true

func _time_left() -> float:
	return (115.0 if stocked else 96.0) - _elapsed

func _fire_supplied() -> bool:
	# Ask for a bundle only once there is room. A bundle already in hand
	# can always be laid on the fire, even after an interrupted approach.
	return not loaded and (lamps[0].fuel>.76 or wood.empty())

func hand_position(at: Vector3) -> Vector3:
	match task:
		"winch":
			if stage == 0: return Rescue.RELAY+Vector3(0.24,0.873,0)
			if stage == 2 and objective==North.WHEEL: return north.gate.grip()
			if stage == 1: return cargo.crank.to_global(Vector3(0,0.32,0.91))
		"guide":
			if stage == 0: return tova._elbows[0].to_global(Human.WRIST)
		"last":
			if objective==PASSAGE or _fire_supplied(): return Vector3.INF
			if not loaded: return wood.handle()
			return lamps[0].rim(at)
		"lamps":
			if stage < lamps.size(): return lamps[stage].rim(at)
	return Vector3.INF

func _within_reach(feet: Vector3) -> bool:
	return feet.distance_to(objective) < 2.3

var endangered := false

func ambush_step() -> int:
	# A pull across the ice and the turn towards the gate expose new approaches.
	if task=="winch":
		if cargo.ashore: return 3
		if cargo.ratio >= .50: return 2
		if cargo.ratio >= .17: return 1
		return 0
	if task=="guide":
		if stage > PATH.size(): return 4
		if stage >= 5: return 3
		if stage >= 3: return 2
		return mini(stage,1)
	return stage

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
			cargo.advance(delta, stage == 1 and use and feet.distance_to(Rescue.WINCH) < 2.3,feet)
			if stage == 1: work = cargo.ratio
			_surface.set_shader_parameter("sled", Vector2(cargo.raft.position.x, cargo.raft.position.z))
			_surface.set_shader_parameter("boots", Vector2(feet.x, feet.z))
			_surface.set_shader_parameter("stride", clampf(player.velocity.length()*0.25,0,1))
			_surface.set_shader_parameter("tow_speed", cargo._speed)
			var clear: bool = not crossing or crossing.ashore(delta,feet)
			north.follow(cargo,feet,clear,delta,stage==3,work if stage==2 else 0.)
			if stage < 2:
				if floori(cargo.ratio * 12) > _previous:
					_previous += 1
					_cue.call("gate", Rescue.WINCH + Vector3.UP, -18)
				if cargo.ratio >= 1.0:
					stage = 2
					work = 0.
					objective = north.approach(feet)
			elif stage == 2:
				objective = north.approach(feet)
				if objective==North.WHEEL and _charge(delta,use,2.1):
					north.gate.set_stroke(1.)
					_cue.call("gate",North.Gate.SILL+Vector3.UP,-5)
			else:
				objective = north.passage(feet)
				state.objective_done = north.sheltered and north.through
		"lamps":
			if stage < LIGHTS.size():
				if _charge(delta, use, 1.4 if stocked else 2.4):
					lamps[stage-1].strike(1.)
					tova.patrol.answer(stage==LIGHTS.size())
					if stage < LIGHTS.size():
						objective = LIGHTS[stage]
					else:
						objective = tova.position
						_cue.call("hurt",objective+Vector3.UP,-10)
				else:
					lamps[stage].strike(work)
			else:
				if not found and feet.distance_to(tova.position)<2.1:
					found = true
					tova.patrol.found()
				# Round the birches on the open side, clear of the boulder.
				_past_birches = _past_birches or found or feet.x < -9.4 or (feet.x < -8.3 and (feet.z>24.4 or feet.z<22.1))
				objective = tova.position if _past_birches else Vector3(-9.78,0.05,24.9)
				# Keep her exposed until the last group has been driven off.
				state.objective_done = found and state.wave_number==state.wave_count and state.bears_left==0
		"guide":
			objective = tova.position
			if stage == 0:
				tova.offer_wrist(_within_reach(feet) or work>0.)
				if work<.04 and feet.distance_squared_to(tova.position)<16.:
					Villagers.face(tova,feet,delta)
				# Rise under the keeper's pull, while the two hands are together.
				var steady := _charge(delta, use, 1.65)
				if work>.29 or steady: tova.set_pose("limp")
				if steady:
					tova.offer_wrist(false)
					_rising = .26
			elif stage <= PATH.size():
				var target: Vector3 = PATH[stage-1]
				var separated := feet.distance_to(tova.position) > ESCORT_RANGE
				_rising = maxf(0.0,_rising-delta)
				var pace := 0.0 if separated or endangered or _rising > 0 else 0.69 + 0.08*sin(_elapsed*5)
				if Villagers.walk(tova, target, pace, delta, "limp",feet):
					stage += 1
					if stage > PATH.size():
						if feet.x > 0: _shelter.x *= -1
						_cue.call("gate", _gate.global_position, -9)
			elif not state.objective_done:
				_open_gate(delta)
				_treat(delta,false)
				state.objective_done = Villagers.walk(tova, _shelter, 0.86 if _opening > 0.65 else 0.0, delta, "limp",feet)
				if state.objective_done: tova.set_pose("injured")
			else:
				_treat(delta,true)
		"last":
			if tova:
				_treat(delta,true)
				if _opening>0. and feet.z>11.32:
					if _opening==1.: _cue.call("gate",_gate.global_position,-12)
					_opening = maxf(0.,_opening-delta*.76)
					_turn_gate()
			var lamp := lamps[0]
			lamp.fuel = maxf(0.0, lamp.fuel - delta * (0.023 if stocked else 0.030))
			if lamp.fuel == 0:
				state._end(false, "fire")
				return
			if objective==PASSAGE:
				if feet.z<11.36: return
				objective = wood.choose(feet)
				use = false
			wood.burn(delta,FIRE)
			if _fire_supplied(): return
			if not loaded and not holding:
				var next := wood.choose(feet)
				if next!=objective:
					_tend = 0.
					work = 0.
					objective = next
			var charged := _charge(delta, use, 1.15)
			if loaded:
				haul.lower(FIRE+Vector3.UP*Woodpile.HEIGHT,1.0 if charged else work,.22)
			if charged:
				if loaded:
					lamp.feed()
					objective = wood.drop()
				else:
					wood.lift(haul)
					objective = FIRE
				loaded = not loaded

func _treat(delta: float, safe: bool) -> void:
	var side := signf(_shelter.x)
	if not helper:
		helper = Human.new()
		helper.name = "Relief"
		helper.identity = "Edda"
		helper.role = "runner"
		helper.patient = tova
		add_child(helper)
		helper.position = Vector3(.3*side,0,3.54)
		helper.rotation.y = PI
	var place := _shelter + Vector3(.85*side,0,.125)
	if safe:
		_safe += delta
		Villagers.face(tova,_shelter+Vector3(.19*side,0,1.0),delta)
		tova.watch_pack(helper.global_position,false)
	else:
		place.z -= 1.0
	if _safe <= .0 or helper.position.distance_squared_to(place) > .0001:
		if not Villagers.walk(helper,place,1.32 if safe else 2.46,delta): return
	Villagers.face(helper,tova.position,delta)
	helper.set_pose("tend" if _safe>.4 else "offer")

func _open_gate(delta: float) -> void:
	if _opening >= 1.0: return
	_opening = minf(1.0, _opening + delta*0.82)
	_turn_gate()

func _turn_gate() -> void:
	var hinge := Vector3.LEFT*1.865
	var turn := Basis(Vector3.UP, PI*0.5*smoothstep(0.0,1.0,_opening))
	_gate.transform = _closed * Transform3D(turn, hinge - turn*hinge)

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
			elif stage==2:
				escort = true
				instruction = "Raise the north gate"
				if objective==North.WHEEL: action = "raise the north gate"
			else:
				escort = not north.through
				instruction = "Get inside" if escort else ("Protect Iven" if not north.sheltered else "Clear the north trail")
		"lamps":
			if stage < LIGHTS.size():
				action = "light the last signal fire" if stage == LIGHTS.size()-1 else "light the signal fire"
			else:
				escort = true
				instruction = "Protect Tova" if found else "Find Tova"
		"guide":
			if stage == 0:
				action = "help Tova up"
			elif stage <= PATH.size():
				escort = true
				reached = feet.distance_to(objective) <= ESCORT_RANGE
				instruction = "Escort Tova to the gate" if reached else "Return to Tova"
			else:
				instruction = "Clear the trail" if tova.position.z < 9.5 else "Protect Tova"
		"last":
			if objective==PASSAGE:
				instruction = "Return to the ridge"
				escort = true
				reached = false
			elif _fire_supplied():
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
