extends RefCounted
## One training night. The scene creates and moves bears, this object owns the outcome.

signal bell(sides: Array[String])
signal wave(sides: Array[String], kinds: Array[String])
signal impact(post: String, damage: int)
signal completed(held: bool)
signal crew_hurt(member: String, lost: bool)

const BUILD_SECONDS := 10.0
const QUIET_SECONDS := 10.0
const PEAK_AT := 15.0
const ATTACK_SECONDS := 33.0
const POST_HP := 100
const CROSSING_PACKS := [
	["grizzly", "cub", "cub"],
	["cub", "grizzly", "grizzly", "cub"],
	["grizzly", "cub", "grizzly", "old_red"],
	["grizzly", "cub", "cub", "grizzly"],
	["grizzly", "grizzly", "cub", "grizzly"],
]

var label := "Training night"
var phase := "idle"
var elapsed := 0.0
var remaining := 0.0
var wave_number := 0
var wave_count := 0
var bears_left := 0
var timber := 0
var player_health := 100
var health := {"gate": POST_HP, "river": POST_HP}
var max_health := {"gate": POST_HP, "river": POST_HP}
var river_crew := 0
var runners := 0
var supplies_delivered := 0
var landing_yield := 0
var attacked: Array[String] = []
var frost_guard := false
var hunting := false
var journey := ""
var objective_done := true
var crossing := false
var sled_health := 100
var sled_capacity := 100
var sled_freed := false
var delivered := false
var rescue_time := 32.0
var cargo_reward := 0
var _landing := false
var _ridge := false
var _gate_crew := 0
var _crew_repair := 0.0
var storehouse_health := 100
var worst_post := "gate"
var broken_posts: Array[String] = []
var old_red_escaped := false
var bears_stopped := 0
var held := false
var loss_reason := ""
var escort_health := 100
var escort_name := ""
var roster: Dictionary = {}
var wounded: Array[String] = []
var lost: Array[String] = []
var _crew_members: Dictionary = {}
var _attacked_posts: Array[String] = []

var _sizes: Array[int] = []
var _fronts := "both"
var _island := false
var _weather := ""
var _route := ""
var _on_site := false
var _workplace := ""
var _night_number := 1
var _daily := false
var _winter := false
var _opening_seconds := BUILD_SECONDS
var _with_old_red := true
var _soak := false
var _sides: Array[String] = []
var _kinds: Array[String] = []
var _arrived := 0
var _alive := {}
var _work_step := 0
var _noise := 0.0
var _counterattack := false

# Work can call an already budgeted group out of cover. The last group
# waits for the cargo instead of leaving a cleared site full of errands.
func work_changed(step: int, finished: bool) -> void:
	if journey in ["crossing","winch","guide"]:
		_work_step = maxi(_work_step, step)
		return
	if not _on_site and journey != "lamps": return
	if step>_work_step or (finished and not _counterattack):
		_work_step = maxi(step,_work_step)
		_noise = 4.0
		if finished: _counterattack=true
		if phase=="repair" and wave_number<wave_count: remaining=minf(remaining,1.65)
		if phase=="build": remaining=minf(remaining,1.0)
		if phase=="rush" and _arrived<_kinds.size(): remaining=minf(remaining,1.45)

func _waiting_for_load() -> bool:
	# Only the first group starts on a clock. The other four follow
	# the release, the pack ice, the opening ramp and the safe landing.
	if journey == "crossing": return wave_number > _work_step + 1
	if _island and not objective_done:
		if journey=="winch": return wave_number > _work_step + 1
		if journey in ["lamps","guide"]: return wave_number > _work_step
	if not _island or not _on_site or objective_done or wave_count<2: return false
	# Don't send the last group to an empty dock or unopened ice holes.
	if _workplace=="harbour" and wave_number==wave_count: return _work_step < 7
	if _workplace=="pine":
		if wave_number==wave_count: return _work_step<6
		if wave_number==wave_count-1 and wave_number>1: return _work_step<4
	if _workplace=="pass":
		if wave_number==wave_count and wave_count>=4: return _work_step<5
		if wave_number==3: return _work_step<3
	if _workplace=="wharf":
		if wave_number==wave_count: return _work_step<6
		if wave_number==wave_count-1: return _work_step<4
		if wave_number==3: return _work_step<2
	if _workplace=="flats":
		if wave_number==wave_count: return _work_step<5
		if wave_number==3: return _work_step<2
	if _workplace=="cove":
		if wave_number==wave_count: return _work_step<5
		if wave_number==3: return _work_step<3
		if wave_number==2: return _work_step<2
	# On the pass, the second and third groups operate the forge sequence.
	if wave_number==wave_count and _work_step<2: return true
	return wave_number==2 and _work_step==0

var _damage := {"gate": 0, "river": 0}

func configure(spec: Dictionary, starting_timber: int) -> void:
	_soak = bool(spec.get("soak", false))
	_daily = spec.get("mode") == "daily"
	_winter = spec.get("mode") == "winter"
	_island = spec.get("island", false)
	_weather = str(spec.get("conditions",""))
	_route = str(spec.get("route_side",""))
	_on_site = spec.has("relief")
	_workplace = spec.get("route","")
	var repeat_site: String = spec.get("relief","")
	if repeat_site in preload("res://world/territories.gd").FRONTIER: _workplace = repeat_site
	_work_step=0
	_noise=0
	_counterattack=false
	_night_number = int(spec.get("winter_night",1))
	_opening_seconds = 6.0 if spec.get("quick_start", false) else BUILD_SECONDS
	hunting = bool(spec.get("hunt", false)) or spec.has("relief")
	journey = str(spec.get("journey", ""))
	objective_done = not spec.has("relief") and journey not in ["winch", "lamps", "guide"]
	crossing = hunting and not spec.has("relief") and spec.get("territory") == "river" and journey != "winch"
	sled_capacity = 135 if spec.get("stores", {}).get("timber",false) else 100
	sled_health = sled_capacity
	sled_freed = false
	delivered = false
	rescue_time = 32.0
	cargo_reward = 0
	if crossing:
		_opening_seconds = 4.5
		if journey == "crossing": rescue_time = 50.0
	attacked.clear()
	frost_guard = spec.get("perk","")=="frost"
	_landing = bool(spec.get("landing", false))
	_ridge = bool(spec.get("ridge", false))
	var plan: Dictionary = spec.get("plan", {})
	_gate_crew = clampi(int(plan.get("gateCrew", 0)), 0, 6)
	river_crew = clampi(int(plan.get("riverCrew", 0)), 0, 6)
	runners = clampi(int(plan.get("runners", 0)), 0, 6)
	supplies_delivered = 0
	landing_yield = 0
	_crew_repair = 0.0
	_fronts = str(spec.get("fronts", "both"))
	_with_old_red = bool(spec.get("old_red", true))
	label = str(spec.get("label", "Training night"))
	_sizes.clear()
	var layout: Variant = spec.get("wave_sizes", [3, 4, 5, 6, 6])
	if layout is Array or layout is PackedInt32Array or layout is PackedInt64Array:
		for count in layout:
			if (count is int or count is float) and count >= 1:
				_sizes.append(clampi(int(count) + int(spec.get("pressure", 0)), 1, 8))
	if _soak:
		_sizes.assign([8])
	elif _sizes.is_empty():
		_sizes.assign([3, 4, 5, 6, 6])
	wave_count = _sizes.size()
	wave_number = 0
	elapsed = 0.0
	player_health = 100
	max_health = {"gate": POST_HP + _gate_crew * 25, "river": POST_HP}
	max_health.gate += int(spec.get("gate_brace", 0))
	max_health.river += int(spec.get("river_brace", 0))
	health = max_health.duplicate()
	storehouse_health = 100
	roster = spec.get("roster", {}).duplicate()
	_crew_members = spec.get("crew_members", {}).duplicate(true)
	_attacked_posts.clear()
	wounded.clear()
	lost.clear()
	_damage = {"gate": 0, "river": 0}
	worst_post = "gate"
	timber = maxi(0, starting_timber)
	held = false
	loss_reason = ""
	escort_health = 100
	escort_name = ""
	broken_posts.clear()
	old_red_escaped = false
	bears_stopped = 0
	_next_wave()

func opening_side() -> String:
	if _weather in ["red","storm"]: return "river"
	if not _route.is_empty(): return _route
	if _weather == "thaw": return "gate"
	if _night_number == 9 or (_night_number > 2 and _night_number % 2 == 0): return "river"
	return "gate"

func _fronts_for_wave() -> Array[String]:
	var first := opening_side()
	var other := "river" if first == "gate" else "gate"
	var result: Array[String] = []
	# A thaw closes the exposed river approach. In deep frost both banks
	# become traversable immediately. The bell reports the actual lanes.
	if _weather == "storm":
		result.assign([first,other])
	elif wave_number == 1:
		result.append(first)
	elif _weather == "thaw" and _route.is_empty() and wave_number < wave_count:
		result.append("gate")
	elif not _route.is_empty() or wave_number >= 3 or _weather == "red":
		result.assign([first,other])
	elif _weather == "frost":
		result.assign(["river","gate"])
	else:
		result.append(other)
	# On the alternating watches the second group comes from the other
	# entrance. Established ice and contested delivery routes take precedence.
	if _route.is_empty() and _weather not in ["storm", "thaw", "red", "frost"]:
		if _night_number == 7:
			result.assign([first if wave_number % 2 == 1 else other])
		elif _night_number == 9 and wave_number <= 2:
			result.assign(["river"])
		elif _night_number >= 12:
			result.assign([first,other] if wave_number % 2 else [other,first])
	return result

func _next_wave() -> void:
	wave_number += 1
	_sides.clear()
	_kinds.clear()
	_alive.clear()
	_arrived = 0
	bears_left = _sizes[wave_number - 1]
	var lanes: Array[String] = []
	var opened_route := _landing and ((_winter and wave_number == 1) or (_fronts == "gate" and wave_number == wave_count))
	if _island and not hunting:
		lanes = _fronts_for_wave()
	elif opened_route:
		lanes.assign(["gate", "river"])
	elif _fronts in ["gate", "river"]:
		lanes.append(_fronts)
	elif _soak or _daily or _sizes[0] >= 5 or wave_number > 2 or wave_count == 1:
		lanes.assign(["gate", "river"])
	else:
		lanes.append("gate" if wave_number == 1 else "river")
	for index in bears_left:
		_sides.append(lanes[index % lanes.size()])
		if _sides[-1] not in attacked: attacked.append(_sides[-1])
		if crossing and wave_number <= CROSSING_PACKS.size() and index < CROSSING_PACKS[wave_number - 1].size():
			var breed: String = CROSSING_PACKS[wave_number - 1][index]
			_kinds.append("grizzly" if journey == "crossing" and breed == "old_red" else breed)
			continue
		var old_red := _with_old_red and wave_number == wave_count and index == bears_left - 1
		var grizzly := (hunting and index != 0) or (index + wave_number) % 3 == 0 or (wave_number >= 4 and index % 2 == 1)
		match _workplace:
			"cove": grizzly = index % 3 == 2 or (wave_number==wave_count and index==0)
			"pine": grizzly = index == 0 or index%2 == 0
			"harbour": grizzly = wave_number >= 3 or index%2 == 1
			"pass": grizzly = index != 1
		if _island and not hunting and _route.is_empty():
			# Fast scouts lead the alternating attacks, heavy bears lead the siege.
			if _night_number == 7 and index < 2: grizzly = false
			if _night_number == 12 and index < 2: grizzly = true
		_kinds.append("old_red" if old_red else ("grizzly" if grizzly else "cub"))
	if journey == "last" and wave_number == wave_count and _kinds.back() == "old_red":
		# The leader breaks cover beside the first runners, not after them.
		_kinds.pop_back()
		_kinds.push_front("old_red")
	phase = "build"
	remaining = _opening_seconds if wave_number == 1 else (2.0 if crossing else BUILD_SECONDS)
	if journey != "" and not crossing:
		remaining = 6.0 if wave_number == 1 else 5.0
	elif _winter and hunting:
		remaining = 7.0 if wave_number == 1 else 2.5
	elif _island and _night_number >= 3 and wave_number > 1:
		remaining = 5.0 if _night_number == 7 else 7.0
	if _island and _on_site:
		if wave_number==1:
			remaining=float({"storm":1.5,"red":2.0,"frost":2.55,"thaw":4.6}.get(_weather,3.0))
		elif _noise>0: remaining=1.1
	elif _island and crossing and wave_number==1:
		remaining=float({"storm":2.8,"red":3.15,"frost":3.65,"thaw":5.2}.get(_weather,4.1))
	if _island and journey=="lamps": remaining = 0.85
	if journey == "crossing" and wave_number > 1: remaining = .90
	if _island:
		match journey:
			"winch": remaining = 4.65 if wave_number==1 else 1.20
			"guide": remaining = 2.45 if wave_number==1 else 1.25
			"gate","last":
				if wave_number>1: remaining = 2.50
	bell.emit(lanes)

func advance(delta: float) -> void:
	_noise=maxf(0,_noise-delta)
	if phase == "objective":
		elapsed += delta
		if objective_done:
			_end(true, "")
		return
	if crossing and phase not in ["idle", "complete"]:
		if not sled_freed:
			rescue_time = maxf(0.0, rescue_time - delta)
			if rescue_time <= 0.0:
				lose_sled("ice")
				return
		if phase == "escort":
			elapsed += delta
			if delivered:
				_end(true, "")
			return
	var budget := maxf(0.0, delta)
	while budget > 0.0 and phase not in ["idle", "complete"]:
		if phase=="build" and _waiting_for_load():
			elapsed+=budget
			return
		if phase == "peak" and remaining <= 0.0:
			# Bears left standing keep fighting until driven off or the watchkeeper falls.
			elapsed += budget
			return
		var step := minf(remaining, budget)
		elapsed += step
		remaining -= step
		budget -= step
		if remaining > 0.00001:
			return
		match phase:
			"build":
				phase = "rush"
				remaining = PEAK_AT
				var arrivals := _kinds.size()
				if journey == "crossing" and arrivals >= 2:
					arrivals = 1 if wave_number == 1 else mini(2,arrivals-1)
					remaining = 6.0 if wave_number == 1 else 4.2
				elif _island and journey in ["guide","winch","gate"] and arrivals>=3:
					arrivals = clampi(arrivals-2,1,3)
					remaining = 4.1 if journey=="gate" else 3.8
				elif _on_site and _island and arrivals>=3:
					arrivals = 3 if arrivals>=5 else 2
					remaining=3.5 if _weather in ["red","storm"] else 4.75
				elif journey=="last" and arrivals>=4:
					arrivals=2
					remaining=4.1
				elif arrivals >= 5 and not _soak:
					arrivals = 4 if _daily else 3
				_release(arrivals)
			"rush":
				phase = "peak"
				remaining = ATTACK_SECONDS - PEAK_AT
				_release(_kinds.size() - _arrived)
			"repair":
				if wave_number == wave_count:
					if not objective_done:
						phase = "objective"
						return
					if crossing and not delivered:
						phase = "escort"
						return
					_end(true, "")
				else:
					_next_wave()

func _release(count: int) -> void:
	if count <= 0:
		return
	var sides: Array[String] = []
	var kinds: Array[String] = []
	for index in range(_arrived, _arrived + count):
		var kind := _kinds[index]
		sides.append(_sides[index])
		kinds.append(kind)
		_alive[kind] = int(_alive.get(kind, 0)) + 1
	_arrived += count
	wave.emit(sides, kinds)

func crew_repair(delta: float) -> void:
	if _gate_crew <= 0 or health.gate <= 0 or health.gate >= max_health.gate:
		return
	_crew_repair += _gate_crew * delta * 0.42
	var restored := mini(floori(_crew_repair), int(max_health.gate) - int(health.gate))
	if restored > 0:
		_crew_repair -= restored
		health.gate += restored
		impact.emit("gate", -restored)

func bear_down(kind: String) -> void:
	if phase not in ["rush", "peak"] or int(_alive.get(kind, 0)) <= 0:
		return
	_alive[kind] = int(_alive[kind]) - 1
	bears_stopped += 1
	bears_left -= 1
	if bears_left == 0:
		phase = "repair"
		remaining = 4.0 if crossing else QUIET_SECONDS
		if journey == "crossing": remaining = 2.5
		if _island and journey=="gate":
			remaining = 2.0 if health==max_health else 4.6
		if _island and journey in ["guide","winch"]:
			remaining = 2.8
		if _island and journey=="lamps":
			remaining = 2.5
		if _on_site:
			remaining = 1.25 if wave_number == wave_count else (2.6 if objective_done or _noise>0 else 4.0)
		if _island and _night_number >= 3 and not hunting:
			# Leave the longer repair window when there is work to do.
			if health == max_health or wave_number == wave_count:
				remaining = 3.0
		# There are no barriers to repair by the last fire. Leave enough
		# time to refuel without forcing an extra ten-second wait.
		if journey == "last":
			remaining = 3.0
		if journey != "" and wave_number == wave_count:
			remaining = 1.25
	elif _arrived < _kinds.size() and _kinds.size() - _arrived == bears_left:
		# With the vanguard cleared, the remaining tracks appear immediately.
		remaining = minf(remaining, 1.4)

func lose_sled(reason: String) -> void:
	sled_health = 0
	impact.emit("sled", 100)
	_end(false, reason)


func hurt(amount: int) -> void:
	if phase not in ["rush", "peak"] or amount <= 0:
		return
	if frost_guard:
		amount = ceili(amount*0.5)
		frost_guard = false
	player_health = maxi(0, player_health - amount)
	if player_health == 0:
		_end(false, "watchkeeper")

func hit_post(post: String, amount: int) -> void:
	if phase not in ["rush", "peak"] or amount <= 0:
		return
	if post == "sled" and crossing:
		if delivered or sled_health == 0:
			return
		if sled_health <= amount:
			lose_sled("sled")
		else:
			sled_health -= amount
			impact.emit("sled", amount)
		return
	if post == "storehouse":
		if storehouse_health == 0:
			return
		var dealt := mini(amount, storehouse_health)
		storehouse_health -= dealt
		if storehouse_health == 0:
			timber = 0
		impact.emit(post, dealt)
		return
	if not health.has(post) or health[post] <= 0:
		return
	var dealt := mini(int(health[post]), amount)
	health[post] -= dealt
	_damage[post] += dealt
	if int(_damage[post]) >= int(_damage[worst_post]):
		worst_post = post
	if health[post] == 0 and post not in broken_posts:
		broken_posts.append(post)
	impact.emit(post, dealt)

func hurt_escort(id: String, amount: int) -> void:
	if phase not in ["rush","peak"] or amount <= 0 or delivered or (not crossing and objective_done): return
	escort_name = id
	escort_health = maxi(0, escort_health - amount)
	if escort_health == 0: _end(false, "escort")


func crew_breached(post: String) -> void:
	if post in _attacked_posts: return
	for id: String in _crew_members.get(post, []):
		if roster.get(id, 2) < 2:
			hurt_worker(id)
			return


func hurt_worker(id: String) -> void:
	if phase not in ["rush","peak"] or roster.get(id,2) >= 2: return
	for post: String in _crew_members:
		if id in _crew_members[post] and post not in _attacked_posts: _attacked_posts.append(post)
	var died: bool = roster[id] == 1
	roster[id] = 2 if died else 1
	if died:
		lost.append(id)
		wounded.erase(id)
	else:
		wounded.append(id)
	crew_hurt.emit(id, died)
	if roster.values().count(2) == roster.size(): _end(false, "village")


func repair(post: String) -> bool:
	if phase in ["idle", "complete"] or not health.has(post) or timber == 0:
		return false
	var restored := mini(20, int(max_health[post]) - int(health[post]))
	if restored <= 0:
		return false
	timber -= 1
	health[post] += restored
	impact.emit(post, -restored)
	return true

func _end(survived: bool, cause: String) -> void:
	if phase == "complete":
		return
	held = survived
	if survived and crossing:
		cargo_reward = 6 if "river" in broken_posts else 12
	if survived and not hunting:
		if "gate" not in broken_posts and storehouse_health > 0:
			supplies_delivered = runners * 10
		if _landing and "river" not in broken_posts:
			landing_yield = 12
		if _ridge and "gate" not in broken_posts:
			landing_yield += 8
		timber += supplies_delivered + landing_yield
	loss_reason = cause
	old_red_escaped = not survived and int(_alive.get("old_red", 0)) > 0
	phase = "complete"
	remaining = 0.0
	completed.emit(held)
