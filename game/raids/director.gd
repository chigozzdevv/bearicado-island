extends Node

signal impact(post: String, damage: int, reduced: int)
signal finished(held: bool)
signal phase_changed(phase: String, post: String)
signal blade_hit(damage: int)
signal defender_hit(damage: int)

const POWER_SECONDS := 8.0
const SWING_TIME := 0.54
const CONTACT_TIME := 0.16
const MAX_INTEGRITY := 100

var phase := "prep"
var crew_post := "gate"
var crew_in_position := true
var target_post := "gate"
var gate_reinforced := false
var post_in_reach := true
var integrity := MAX_INTEGRITY
var player_health := 100
var bear_max_health := 100
var bear_health := 100
var power := 0
var power_left := 0.0
var defeated := 0
var supply_ready := false
var bear_intent := ""
var encounter: Dictionary = {}
var waves: Array[String] = ["gate", "river", "gate"]
var wave := 0
var elapsed := 0.0
var duration := 0.0
var total_damage := 0
var damage_stopped := 0
var last_damage := 0
var used_traps := 0
var braces := 0
var _damage_at_post := {"gate": 0, "river": 0, "pier": 0}
var night_ferry := false
var _pier_lit := false
var _pressing_breach := false
var _elapsed_match := 0.0
var _brace_until := -1.0
var _brace_ready := 0.0
var _wave_resolved := false
var _engaged := false

func configure(spec: Dictionary) -> void:
	encounter = spec.duplicate(true)
	night_ferry = spec.get("mode") == "training" and spec.get("mission") in ["night_ferry","second_light"]
	if night_ferry:
		waves.assign(["gate", "pier"])
	elif spec.get("encounter") == "gate":
		waves.assign(["gate", "gate", "gate"])
	var plan: Variant = spec.get("plan")
	if plan is Dictionary:
		crew_post = "river" if int(plan.get("riverCrew", 0)) > int(plan.get("gateCrew", 0)) else "gate"

func can_reassign() -> bool:
	if phase == "prep":
		return not (encounter.get("mode") in ["live", "historical"] and encounter.get("plan") is Dictionary)
	return encounter.get("mode") == "training" and (phase == "waiting" or (phase in ["fallen", "retreat"] and wave < waves.size() - 1))

func assign(post: String) -> bool:
	if post not in ["gate", "river"] or not can_reassign():
		return false
	if post != crew_post:
		crew_in_position = false
		crew_post = post
	return true

func start() -> void:
	if phase == "prep":
		_enter("waiting", 1.2)

func story_watch() -> void:
	_enter("story",0)

func start_ferry() -> void:
	_enter("waiting",1.2)

func update(delta: float) -> void:
	if phase in ["dark_pier", "harbor"]:
		power_left = maxf(0, power_left - delta)
		return
	if phase in ["prep", "complete", "story"]:
		return
	var remaining := maxf(delta, 0.0)
	while remaining > 0.0 and phase not in ["complete", "dark_pier", "harbor","story"]:
		var step := minf(remaining, time_left())
		remaining -= step
		elapsed += step
		_elapsed_match += step
		power_left = maxf(0, power_left - step)
		if elapsed < duration:
			return
		_advance()

func _advance() -> void:
	match phase:
		"waiting":
			target_post = waves[wave]
			bear_max_health = 100 + wave * 12
			bear_health = bear_max_health
			post_in_reach = true
			_wave_resolved = false
			_engaged = false
			_enter("approach", (5.8 if target_post == "river" else 5.2) * (0.78 if _pressing_breach else 1.0))
		"approach", "breakaway":
			var warning := 1.75 if _pressing_breach else 2.55
			if crew_post == target_post and crew_in_position:
				warning += 0.78
			_enter("windup", warning)
		"duel":
			_enter("breakaway", 1.35)
		"windup":
			_enter("charge", 1.75 if target_post == "river" else 1.2)
		"charge":
			if post_in_reach:
				_resolve_impact(false)
			if integrity == 0:
				_end(false)
			else:
				_enter("retreat", 2.8)
		"stagger":
			_enter("retreat", 2.8)
		"fallen", "retreat":
			wave += 1
			if wave >= waves.size():
				if night_ferry:
					_enter("harbor", 0.0)
				else:
					_end(true)
				return
			if wave == 1:
				supply_ready = true
			if night_ferry and not _pier_lit:
				_enter("dark_pier", 0.0)
				return
			if not night_ferry and wave == waves.size() - 1 and encounter.get("mode") == "training" and encounter.get("encounter") == "gate_and_river":
				_choose_final_approach()
			_enter("waiting", 5.8 if waves[wave] != target_post else 3.0)

func light_pier() -> void:
	if night_ferry:
		_pier_lit = true
		if phase == "dark_pier":
			_enter("waiting", 2.5)

func turn_pier_charge(committed_swipe: bool) -> bool:
	if not night_ferry or target_post != "pier" or (phase != "charge" and not (phase == "duel" and committed_swipe)):
		return false
	_resolve_impact(true)
	_enter("stagger", 1.3)
	return true

func finish_ferry(delivered: bool) -> void:
	if night_ferry and phase != "complete" and (not delivered or (_pier_lit and phase == "harbor")):
		_end(delivered)

func _choose_final_approach() -> void:
	var gate_damage := int(_damage_at_post.gate)
	var river_damage := int(_damage_at_post.river)
	_pressing_breach = gate_damage != river_damage
	if _pressing_breach:
		waves[wave] = "gate" if gate_damage > river_damage else "river"
		bear_intent = "Pressing the breach"
	else:
		waves[wave] = "river" if crew_post == "gate" else "gate"
		bear_intent = "Circling the crew"

func can_hit_bear() -> bool:
	return not _wave_resolved and phase in ["approach", "duel", "windup", "charge", "breakaway"]

func engage() -> void:
	if not _engaged and phase in ["approach", "windup"]:
		_engaged = true
		_enter("duel", 8.4)

func strike(powered: bool) -> bool:
	if not can_hit_bear():
		return false
	var damage := mini(bear_health, 56 if powered else 34)
	bear_health -= damage
	if not powered:
		power = mini(100, power + 34)
	if bear_health == 0:
		_wave_resolved = true
		defeated += 1
		damage_stopped += _raw_damage()
		last_damage = 0
		_enter("fallen", 2.2)
	blade_hit.emit(damage)
	return true

func activate_power() -> bool:
	if phase in ["prep", "complete"] or power < 100 or power_left > 0:
		return false
	power = 0
	power_left = POWER_SECONDS
	return true

func hurt_player() -> void:
	if not can_hit_bear() or player_health <= 0:
		return
	var damage := mini(player_health, 24 + 5 * wave)
	player_health -= damage
	defender_hit.emit(damage)
	if player_health == 0:
		_end(false)

func can_resupply() -> bool:
	return supply_ready and player_health < 100 and phase != "complete"

func collect_resupply() -> bool:
	if not can_resupply():
		return false
	supply_ready = false
	player_health = mini(100, player_health + 42)
	return true

func interact(post: String) -> bool:
	if phase == "prep":
		return assign(post)
	if phase == "complete":
		return false
	if post == "gate" and _elapsed_match >= _brace_ready:
		_brace_until = _elapsed_match + 4.7
		_brace_ready = _elapsed_match + 6.5
		return true
	if post == "river" and target_post == post and phase == "charge" and progress() >= 0.19:
		_resolve_impact(true)
		_enter("stagger", 1.3)
		return true
	return false

func progress() -> float:
	return clampf(elapsed / duration, 0.0, 1.0) if duration > 0 else 0.0

func time_left() -> float:
	return maxf(0.0, duration - elapsed)

func brace_active() -> bool:
	return _elapsed_match < _brace_until

func brace_cooldown() -> float:
	return maxf(0, _brace_ready - _elapsed_match)

func _enter(next_phase: String, seconds: float) -> void:
	phase = next_phase
	elapsed = 0.0
	duration = seconds
	phase_changed.emit(phase, target_post)

func _raw_damage() -> int:
	if target_post == "river":
		return 48 if _pressing_breach else 38
	return 43 if wave == waves.size() - 1 else 33

func _resolve_impact(trapped: bool) -> void:
	if _wave_resolved:
		return
	_wave_resolved = true
	var raw_damage := _raw_damage()
	var mitigation := 0
	if crew_post == target_post and crew_in_position:
		mitigation += 16 if target_post == "gate" else 14
	if target_post == "gate" and gate_reinforced:
		mitigation += 8
	if target_post == "gate" and brace_active():
		mitigation += 24
		braces += 1
	if trapped:
		mitigation = raw_damage
		used_traps += 1
	last_damage = maxi(0, raw_damage - mitigation)
	damage_stopped += raw_damage - last_damage
	total_damage += last_damage
	_damage_at_post[target_post] += last_damage
	integrity = maxi(0, integrity - last_damage)
	impact.emit(target_post, last_damage, raw_damage - last_damage)

func _end(held: bool) -> void:
	_enter("complete", 0.0)
	finished.emit(held)
