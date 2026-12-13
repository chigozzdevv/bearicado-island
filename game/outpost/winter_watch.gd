extends RefCounted

const Profile := preload("res://outpost/profile.gd")
const NIGHTS := 14
const VILLAGERS := ["Iven", "Mara", "Tova", "Runa", "Edda", "Liv", "Nils", "Signe", "Kari", "Astrid", "Oskar", "Soren"]
const ROLES := {"gate": "gateCrew", "river": "riverCrew", "supply": "runners"}
const SECTION := "winter_watch"
const SAVE := "village"

var state: Dictionary

func _init() -> void:
	state = Profile.data().get_value(SECTION, SAVE, _fresh()).duplicate(true)

func _fresh() -> Dictionary:
	var roster := {}
	for member: String in VILLAGERS:
		roster[member] = 0
	return {"season":1,"closed":[],"night": 1, "held": 0, "roster": roster, "scars": 0}

func season() -> int:
	return int(state.get("season",1))

func reconcile(land) -> void:
	# A fresh installation restores deeds. Mid-mission checkpoints stay on their device.
	var year := 1
	for id: String in land.secured_plots():
		year = maxi(year,int(land.Territories.plot(id).get("season",1)))
	if year>season():
		state.season = year
		state.night = 1
	if season()==1:
		var first := 3 if land.practice_owned("ridge") else (2 if land.practice_owned("river") else 1)
		state.night = maxi(state.night,first)
	_save(Profile.timber())

func ready_to_play() -> bool:
	return int(state.night) <= NIGHTS and villagers_alive() > 0

func villagers_alive() -> int:
	var survivors := 0
	for member: String in VILLAGERS:
		if int(state.roster.get(member, 0)) < 2:
			survivors += 1
	return survivors

func assignments(plan: Dictionary) -> Dictionary:
	var result := {"gate": [], "river": [], "supply": []}
	var available: Array[String] = []
	for member: String in VILLAGERS:
		if int(state.roster.get(member, 0)) < 2:
			available.append(member)
	if not available.is_empty():
		var offset := (int(state.night) - 1) % available.size()
		for role: String in ROLES:
			for _assignment in int(plan.get(ROLES[role], 0)):
				if available.is_empty():
					break
				var pick := offset % available.size()
				result[role].append(available.pop_at(pick))
	return result

func defense(plan: Dictionary, base: Dictionary) -> Dictionary:
	var night := int(state.night)
	var result := base.duplicate(true)
	var crew := assignments(plan)
	var staffed := {"gateCrew": crew.gate.size(), "riverCrew": crew.river.size(), "runners": crew.supply.size(), "trapCrew": 0}
	result.merge({
		"salt":state.get("salt",false), "season":season(), "closed":state.get("closed",[]).duplicate(), "id": "winter_%02d" % night, "mode": "winter", "label": "Night %d" % night, "winter_night": night,
		"plan": staffed, "roster": state.roster.duplicate(), "crew_members": crew,
		"wave_sizes": [3, 4, 5] if night <= 4 else ([4, 5, 5, 6] if night <= 9 else [5, 5, 6, 6]),
		"fronts": "gate" if night == 1 else "both", "old_red": night in [5, 10, NIGHTS],
		"old_red_scars": int(state.scars), "thaw": false,
	}, true)
	return result

func record(night: int, held: bool, roster: Dictionary, escaped: bool, payout: int, damage: Array = [], defended: Array = ["gate","river"], salt_change := 0) -> Error:
	if night != int(state.night):
		return ERR_ALREADY_IN_USE
	var previous := state
	var balance := Profile.timber()
	var closed: Array = previous.get("closed",[]).duplicate()
	for side: String in ["gate","river"]:
		if side in damage:
			if side not in closed: closed.append(side)
		elif held and side in defended:
			closed.erase(side)
	state = {
		"salt":salt_change>0 or (salt_change==0 and previous.get("salt",false)),
		"season":season(), "closed":closed,
		"night": night + 1, "held": int(previous.held) + int(held), "roster": roster.duplicate(),
		"scars": mini(3, int(previous.scars) + int(escaped)), "damage": damage.duplicate(), "returning": previous.get("returning",false),
	}
	var stocked := str(Profile.data().get_value("outpost","stocked",""))
	Profile.data().set_value("outpost","stocked","")
	var result := _save(balance + payout)
	if result != OK:
		Profile.data().set_value("outpost","stocked",stocked)
		state = previous
		Profile.data().set_value(SECTION, SAVE, previous)
		Profile.data().set_value("outpost", "timber", balance)
	return result

func restart() -> Error:
	if ready_to_play():
		return ERR_UNAVAILABLE
	var old := state
	state = _fresh()
	state["season"] = int(old.get("season",1)) + (1 if int(old.night)>NIGHTS and old.roster.values().any(func(v): return v<2) else 0)
	state["closed"] = old.get("closed",[]).duplicate()
	state["salt"] = old.get("salt",false)
	state["damage"] = old.get("damage",[]).duplicate()
	state["scars"] = old.get("scars",0)
	# The village repopulates between winters. Roads stay damaged until defended.
	var profile := Profile.data()
	var old_route := {}
	for id in ["river","ridge"]:
		old_route[id] = profile.get_value("trail", id, {})
		profile.set_value("trail", id, {})
	var saved := _save(Profile.timber())
	if saved != OK:
		state = old
		for id in old_route: profile.set_value("trail",id,old_route[id])
		Profile.data().set_value(SECTION, SAVE, old)
	return saved

func _save(timber: int) -> Error:
	var profile := Profile.data()
	profile.set_value(SECTION, SAVE, state)
	profile.set_value("outpost", "timber", timber)
	return Profile.persist()
