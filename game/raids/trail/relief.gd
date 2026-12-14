extends Node3D
## A district can call for help after its road has been secured.
## Work is done on site. The outcome belongs to the ongoing winter.
const Fire := preload("res://raids/trail/signals.gd")
const Villagers := preload("res://outpost/villagers.gd")
const Human := preload("res://characters/visuals/crew.gd")
const Kit := preload("res://outpost/watch_bell.gd")
const Prints := preload("res://outpost/bootprints.gd")
const ARRIVAL := {
	"harbour": Vector3(-14.2,0.10,13.7),
	"ridge": Vector3(-8.2,0.10,14.65),
	"river": Vector3(24.35,0.10,-3.75),
}
const DOCK := Vector3(-18.15,0.08,21.28)
const REFUGE := Vector3(-15.13,0.06,14.92)
const PATROL := [Vector3(-6.25,0.04,14.4),Vector3(-4.9,0.04,21.4)]
# Keep the chest on the open side of the boardwalk. A straight line from
# either side of the pickup to the bridge must clear the trading counter.
const MEDICINE := Vector3(24.0,0.04,1.14)
const CROSS := Vector3(17.15,0.17,2.05)
const CLINIC := Vector3(10.62,0.05,1.12)
var task := ""
var objective: Vector3
var instruction := ""
var stage := 0
var work := 0.0
var _fuel := 0.0
var _hold := ""
var _cue: Callable
var _fires: Array[Fire] = []
var _worker: Human
var _resting_place := REFUGE + Vector3(-1.22,-0.055,0.12)
var haul := preload("res://characters/defender/portage.gd").new()
var _kit: Node3D
var _tracks: Prints
var _foot := 0
var _completed := false
var _medicine: Node3D
var _snow: CPUParticles3D
var _flare: OmniLight3D

func configure(site: String, winter, cue: Callable, roster: Dictionary) -> void:
	task = site
	_cue = cue
	_snow = winter.get_node("Snowfall")
	match task:
		"harbour":
			_tracks = Prints.new()
			add_child(_tracks)
			_worker = Human.new()
			# Only people still alive can be found at the fishing pier.
			var active := ""
			for id: String in roster:
				if roster[id] == 2: continue
				if active == "" or roster[id] == 1: active = id
				if roster[id] == 1: break
			_worker.identity = active
			_worker.role = "runner"
			add_child(_worker)
			_worker.position = DOCK
			_worker.position.y = .005
			_worker.rotation.y = -0.35
			_worker.set_pose("injured")
			_fire(winter,REFUGE,0.13)
			objective = DOCK
		"ridge":
			# One fire alone cannot warm the lodge through a whiteout.
			for spot: Vector3 in PATROL:
				_fire(winter,spot,0.12)
			objective = PATROL[0]
		"river":
			_fire(winter,CLINIC,0.84)
			_medicine = winter._branch(self,"ClinicChest",MEDICINE)
			winter._crate(_medicine,Vector3.ZERO,0.68)
			_kit = Kit.supply_tin()
			_medicine.add_child(_kit)
			_kit.position.y = 0.86
			_kit.scale = Vector3.ONE * 2.0
			_flare = OmniLight3D.new()
			_flare.light_color = Color("#ffcb88")
			_flare.light_energy = 2.8
			_flare.omni_range = 4.25
			_medicine.add_child(_flare)
			_flare.position.y = 1.4
			objective = MEDICINE

func _fire(world, at: Vector3, fuel: float) -> void:
	var lamp := Fire.new()
	add_child(lamp)
	lamp.build(world,at)
	lamp.fuel = fuel
	_fires.append(lamp)

func _charge(delta: float, use: bool, duration: float) -> bool:
	if use: work = minf(1.0,work+delta/duration)
	if work < 1: return false
	work = 0
	_cue.call("gate",objective+Vector3.UP,-8)
	return true

var endangered := false

func advance(delta: float, state, player, use: bool) -> void:
	if _completed: return
	var feet: Vector3 = player.global_position
	var close := feet.distance_to(objective) < 2.02
	_snow.position = feet + Vector3.UP * 6.9
	_hold = ""
	match task:
		"harbour":
			if stage == 0:
				_hold = "help " + _worker.identity + " up"
				_worker.offer_wrist(close or work>0.)
				if work<.04 and feet.distance_squared_to(_worker.position)<16.:
					Villagers.face(_worker,feet,delta)
				var steady := _charge(delta,close and use,1.55)
				if work>.29 or steady: _worker.set_pose("limp")
				if steady:
					_worker.offer_wrist(false)
					stage = 1
			elif stage == 1:
				var moving := not endangered and feet.distance_squared_to(_worker.position) <= 4.2 * 4.2
				if not moving:
					_worker.set_motion(0.0)
					Villagers.face(_worker,feet,delta)
				elif Villagers.walk(_worker,_resting_place,1.08,delta,"limp",feet):
					# If the keeper stood in the resting place, settle alongside it.
					if _worker.position.distance_to(REFUGE) < 1.65:
						_worker.recovery = Human.Recovery.new(false)
						_worker.recovery.notice(_worker,feet)
						stage = 2
				var foot := int(_worker._cycle >= 0.5)
				if foot != _foot and _worker._speed > 0: _tracks.plant(_worker,foot)
				_foot = foot
				objective = REFUGE if stage == 2 else _worker.position
				instruction = "Stay with "+_worker.identity if moving else "Return to "+_worker.identity
			else:
				_make_room(feet,delta)
				_hold = "stoke the shelter fire"
				if _charge(delta,close and use,1.42):
					_fires[0].fuel = 1.0
					_worker.recovery.shelter()
					if state.roster.get(_worker.identity,0)==1: state.roster[_worker.identity]=0
					_finish(state,8)
		"ridge":
			# Relight the other hearth before the carried flame gutters out.
			# A missed window leaves both braziers usable.
			if stage == 1:
				_fuel = maxf(0.0,_fuel-delta)
				_fires[0].fuel = maxf(0.07,_fuel/13.0)
				if _fuel <= 0:
					stage = 0
					objective = PATROL[0]
					close = feet.distance_to(objective) < 2.02
					work = 0
			if stage <= 1:
				_hold = "take a flame" if stage == 0 else "light the ridge fire"
				if _charge(delta,close and use,1.35):
					_fires[stage].fuel = 1.0
					if stage == 0:
						stage = 1
						_fuel = 13.0
						objective = PATROL[1]
					else:
						stage = 2
						_fires[0].fuel = 1.0
						_finish(state,10)
		"river":
			if stage == 0:
				_hold = "collect medicine"
				if _charge(delta,close and use,1.24):
					_kit.reparent(self)
					haul.take(_kit,Vector3.UP*.117,Vector3(-.32,-.113,-.62),Basis(Vector3.UP,.29))
					_medicine.queue_free()
					stage = 1
					objective = CROSS
			elif stage == 1:
				instruction = "Cross the bridge"
				if close:
					stage = 2
					objective = CLINIC
			else:
				_hold = "deliver medicine"
				var here := CLINIC+Vector3.LEFT*.85+Vector3.UP*.12
				var given := _charge(delta,close and use,1.16)
				haul.lower(here,1.0 if given else work,.15)
				if given:
					for id: String in state.roster:
						if state.roster[id] == 1: state.roster[id] = 0
					_finish(state,8)

# Leave an arc clear for the player to reach the brazier from either bank.
func _make_room(feet: Vector3, delta: float) -> void:
	var flat := Vector3(1,0,1)
	var lane := (feet-REFUGE)*flat
	var radial := (_resting_place-REFUGE)*flat
	if lane.length_squared()<5.76 and radial.normalized().dot(lane.normalized()) > .72:
		var step := 1.12 if radial.cross(lane).y < 0 else -1.12
		for arc: float in [step,-step]:
			var next := REFUGE + radial.rotated(Vector3.UP,arc)
			next.y = _resting_place.y
			if _worker.passing.clears(_worker,_worker.position,next):
				_resting_place = next
				break
	if _worker.position.distance_squared_to(_resting_place) > .003:
		Villagers.walk(_worker,_resting_place,1.1,delta,"limp",feet)
	else:
		_worker.set_motion(0.0)
		_worker.set_pose("idle")
		Villagers.face(_worker,REFUGE,delta)

func _finish(state, reward: int) -> void:
	if _completed: return
	_completed = true
	if _worker:
		_worker.set_motion(0.0)
		_worker.set_pose("idle")
	_hold = ""
	state.objective_done = true
	state.landing_yield += reward
	_cue.call("bell",objective+Vector3.UP,-8)
	instruction = {"ridge":"Hold the ridge","river":"Hold the bridge","harbour":"Protect the shelter"}[task]

func draw_status(hud, camera: Camera3D, feet: Vector3) -> void:
	var near := feet.distance_to(objective) < 2.02
	if _completed:
		hud.clear_guide()
	else:
		hud.guide(camera,objective+Vector3.UP*1.86,near)
	if near and not _hold.is_empty():
		instruction = hud.hold_prompt(_hold,work)
	else:
		hud.context_action("")
		if not _hold.is_empty(): instruction = _hold.left(1).to_upper()+_hold.substr(1)
	hud._condition.text = instruction + ("   ·   %ds" % ceili(_fuel) if task=="ridge" and stage==1 else "")

func hand_position(at: Vector3) -> Vector3:
	if _completed: return Vector3.INF
	match task:
		"harbour":
			if stage==0: return _worker._elbows[0].to_global(Human.WRIST)
			if stage==2: return _fires[0].rim(at)
		"ridge":
			if stage < _fires.size(): return _fires[stage].rim(at)
		"river":
			if stage==0: return _kit.to_global(Vector3.UP*0.117)
			if stage==2: return _fires[0].rim(at)
	return Vector3.INF
