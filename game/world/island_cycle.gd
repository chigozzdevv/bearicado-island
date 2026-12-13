extends RefCounted
## A night begins in the village. Keep provisions and weather constant across its checkpoints.
const Ice := preload("res://world/ice_watch.gd")
const Weather := preload("res://world/weather.gd")
const Journey := preload("res://raids/trail/journey.gd")
const Profile := preload("res://outpost/profile.gd")

static func reading(land) -> Dictionary:
	return Weather.reading(land.quote if not land.quote.is_empty() else land.night)

static func ticker(forecast: Dictionary, source := false) -> String:
	if not forecast.fresh:
		return ("SOL  $%.2f  ·  Last seen" % forecast.price + ("  /  CoinGecko" if source else "")) if forecast.price > 0 else "SOL  ·  Offline"
	var thaw: bool = forecast.kind == "thaw"
	var range_text := "%.1f%% above 24h low" % forecast.recovery if thaw else "%.1f%% below 24h high" % forecast.drop
	var status := "  ·  Daily" if forecast.snapshot else ("" if forecast.recent else "  ·  Cached")
	return Weather.price_text(forecast) + status + "  ·  " + range_text + ("   /   CoinGecko" if source else "")

static func alert(forecast: Dictionary, preparing := true) -> String:
	if not forecast.fresh: return ""
	var price := "$%.2f" % forecast.price
	if not preparing:
		if forecast.kind == "thaw":
			return "SOL rose to %s. The ice will thin.\nExpeditions are open from the island menu." % price
		if forecast.kind in ["red","storm","frost"]:
			return "SOL fell to %s. The river is losing SOLdium.\nExpect more ice and bears on the next watch." % price
		return ""
	match forecast.kind:
		"red", "storm":
			var warning := "Protect both entrances." if forecast.kind == "storm" else "Watch the river first."
			return "SOL fell to %s. SOLdium is low.\nIce is spreading. %s" % [price,warning]
		"frost":
			return "SOL fell to %s. The river is losing SOLdium.\nIce is forming along the banks. Expect more bears." % price
		"thaw":
			return "SOL rose to %s. SOLdium is returning.\nThe ice is thinning. Expeditions are open." % price
	return ""

# Weather dispatches use the same roster and terrain. They never move a story checkpoint.
static func dispatch(land, winter, at: int = 0) -> Dictionary:
	if not winter.ready_to_play(): return {}
	var forecast := Weather.reading(land.quote,at)
	if not forecast.live or forecast.kind not in ["red","storm","thaw"]: return {}
	var day := int(forecast.at / Weather.DAY)
	var recovery: bool = forecast.kind == "thaw"
	var site := "river"
	if recovery:
		var sites: Array = land.secured_plots()
		if not sites.is_empty(): site = sites[day % sites.size()]
	var title := "Defend both gates" if forecast.kind == "storm" else "Defend the river"
	if recovery: title = "Expedition  ·  " + land.Territories.title(site)
	return {"label": title, "site": site, "kind": forecast.kind, "stamp": day,
		"key": "expedition" if recovery else "defense"}

static func arrival(payload: Dictionary, offer: Dictionary, now: int) -> bool:
	var stamp := int(payload.get("arrival",0))
	return stamp > 0 and now - stamp >= -Weather.CLOCK_SKEW and now - stamp <= Weather.FRESH_SECONDS and \
		not offer.is_empty() and offer.kind == payload.get("destination","") and \
		stamp <= int(payload.get("quote",{}).get("at",0))

static func excursion(land, winter) -> Dictionary:
	var offer := dispatch(land, winter)
	if offer.is_empty(): return {}
	var spec: Dictionary = winter.defense(land.plan, land.defense(land.plan, false))
	spec.merge({"island":true, "gather":false, "sortie":offer, "label":offer.label, "old_red":false,
		"pressure":mini(2, floori(float(land.Territories.combined_area(land.secured_plots()))/240.0)),
		"wave_sizes":[3,4,4], "fronts":"both" if offer.kind == "storm" else "river",
		"landing":"river" in land.secured_plots(), "ridge":"ridge" in land.secured_plots()}, true)
	if offer.kind == "thaw":
		spec["relief"] = offer.site
		spec["territory"] = offer.site
		spec["route_objective"] = land.Territories.relief_task(offer.site)
		if offer.site in land.Territories.FRONTIER:
			spec["wave_sizes"] = land.Territories.waves(offer.site, true)
	spec["perk"] = land.perk()
	equip(spec,{},offer.kind)
	return spec

static func reward(offer: Dictionary) -> int:
	var profile := Profile.data()
	var last := int(profile.get_value("market",offer.key,-1))
	if last >= int(offer.stamp): return 0
	var timber := Profile.timber()
	profile.set_value("market",offer.key,offer.stamp)
	profile.set_value("outpost","timber",timber+8)
	if Profile.persist() == OK: return 8
	profile.set_value("market",offer.key,last)
	profile.set_value("outpost","timber",timber)
	return -1

static func ice_cover(kind: String) -> float:
	return float({"thaw":0.0, "frost":0.38,"red":0.72,"storm":0.96}.get(kind,0.16))

static func next_land(land) -> String:
	for id in ["river", "ridge"]:
		if not land.practice_owned(id):
			return id
	return ""

static func build(land, winter, replay_id := "") -> Dictionary:
	var parcel := next_land(land) if replay_id.is_empty() else replay_id
	var base: Dictionary = winter.defense(land.plan, land.defense(land.plan, false))
	var watch := base.duplicate(true)
	if parcel != "":
		land.selected = parcel
		var replay: bool = land.practice_owned(parcel)
		watch = Journey.prepare(land.expedition(false, parcel), replay)
		for key in ["winter_night", "roster", "old_red_scars", "landing", "ridge", "pressure"]:
			watch[key] = base[key]
		if watch.journey == "gate":
			watch.plan = base.plan
			watch.crew_members = base.crew_members
			# The sled payload belongs to the player until it is fitted at a post.
			watch.gate_brace = base.gate_brace
			watch["lots"] = clampi(int(watch.cargo / 6), 0, 2)
			watch["fitted"] = Journey.record(parcel).get("fitted", []).duplicate()
			watch["river_brace"] = base.river_brace
		var progress := Journey.record(parcel)
		if watch.leg > 0:
			watch["stores"] = progress.get("stores", {})
			watch["conditions"] = progress.get("conditions", "offline")
	# Story, repeat runs and later defenses all use the same village footprint.
	var area: int = land.Territories.combined_area(land.secured_plots())
	watch.pressure = mini(3, floori(float(area)/240.0))
	watch["season"] = winter.season()
	watch["perk"] = land.perk()
	watch["closed"] = winter.state.get("closed",[]).duplicate()
	if parcel.is_empty():
		land.route_for(watch)
		if watch.has("relief"):
			# A narrow work site has fewer approach lanes than the village.
			# Added pressure still comes in from the island and the weather.
			watch.pressure = mini(2,watch.pressure)
		if winter.season()>1 and not watch.has("relief"):
			watch.wave_sizes.append(mini(7,2+winter.season()))
		watch["damage"] = winter.state.get("damage", []).duplicate()
	watch["island"] = true
	watch["gather"] = watch.get("leg", 0) == 0
	return watch

static func provisions(spec: Dictionary) -> Dictionary:
	# Production stops when its road is cut. Spare stock stays in the yard
	# for a village watch, where the runner can make a separate delivery.
	var stores := {}
	if not (spec.has("journey") or spec.has("relief")): return stores
	var closed: Array = spec.get("closed",[])
	if spec.get("landing",false) and "river" not in closed: stores.timber = true
	if spec.get("ridge",false) and "gate" not in closed: stores.stock = true
	return stores

static func equip(spec: Dictionary, stores: Dictionary, kind: String) -> void:
	spec["stores"] = stores.duplicate()
	spec["gather"] = false
	spec["equipped"] = true
	spec["conditions"] = kind
	spec["ice_cover"] = ice_cover(kind)
	var braces := bool(stores.get("timber", false))
	if braces:
		# The yard protects the sled and gives a small repair reserve. Only
		# recovered cargo can reinforce the village on the first night.
		spec["timber"] = int(spec.get("timber", 6)) + 2
	if not spec.has("journey"):
		spec["lots"] = (1 if braces else 0) + (1 if kind == "thaw" else 0)
		if Profile.stocked(Profile.kit_id(spec)):
			for front in ["river_brace","gate_brace"]:
				spec[front]=int(spec.get(front,0))+20
		for side in spec.get("damage", []):
			if side in ["gate","river"]:
				var key: String = side + "_brace"
				spec[key] = int(spec.get(key,0)) - 20
	spec["extra_stock"] = (12 if stores.get("stock", false) else 0) + (8 if kind == "thaw" else 0)
	# An optional daylight run pays out once, at the bell. Equipment rides
	# in the same night snapshot as the weather.
	if not spec.has("journey"):
		match stores.get("delivery", ""):
			"river": spec.lots = mini(2,spec.lots+1)
			"pass": spec.gate_brace += 30
			"harbour": spec.extra_stock += 12
			"ridge":
				var injured := false
				for worker: String in spec.roster:
					if spec.roster[worker] == 1:
						spec.roster[worker] = 0
						spec["recovered"] = worker
						injured = true
						break
				if not injured: spec.timber = int(spec.get("timber",6)) + 4
	spec["thaw"] = kind == "thaw"
	var forecast := Ice.plan(spec,kind)
	spec["weather_bears"] = forecast.change
	spec["salt_used"] = forecast.blocked
	spec["expected"] = forecast.count
	spec.wave_sizes = forecast.waves
	var reinforcements: int = forecast.extra
	# Extra land brings both more enemies and help from the expanded village.
	spec.extra_stock += 2 * maxi(0, reinforcements - 3)
	if not spec.has("journey") and int(spec.winter_night) >= 5:
		spec.extra_stock += 12
	spec["range"] = float({"frost":4.0,"red":7.0,"storm":12.0,"thaw":0.5}.get(kind, 2.0))

static func settle(spec: Dictionary, result, winter) -> Error:
	# Write the cleared route, checkpoint and winter outcome in one profile save.
	var parcel: String = spec.territory
	if spec.replay:
		return Journey.remember(parcel, {})
	var section := "landing_practice" if parcel == "river" else "ridge_parcel"
	var save := Profile.data()
	# Replaying to recover a missing online record cannot advance winter twice.
	if save.has_section_key(section,"stage"): return Journey.remember(parcel,{})
	var before := Journey.record(parcel)
	save.set_value("trail", parcel, {})
	save.set_value(section, "stage", "cleared")
	save.set_value(section, "cargo", spec.cargo)
	var error: Error = winter.record(spec.winter_night, true, result.roster, false, result.supplies_delivered + result.landing_yield, result.broken_posts, result.attacked)
	if error != OK:
		save.set_value("trail", parcel, before)
		save.erase_section_key(section, "stage")
		save.erase_section_key(section, "cargo")
	return error
