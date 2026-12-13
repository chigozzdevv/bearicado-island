extends RefCounted

const Profile := preload("res://outpost/profile.gd")
const SolPrice := preload("res://platform/sol_price.gd")
const TRADE_COST := 12
const Territories := preload("res://world/territories.gd")
const Settlements := preload("res://world/settlements.gd")

var night: Dictionary = {}
var plan := {"gateCrew": 2, "riverCrew": 2, "trapCrew": 0, "runners": 2}
var available := false
var locked := false
var pending := false
var notice := ""
var selected := Territories.RIVER
var council: Array = []
var online_claims: Array = []
var standings_state := ""
var expedition_pending := false
var wallet := ""
var quote := {}
var wallet_open := false
var owner := ""
var proofs := {}
var _seeker_until := 0

var session := ""
var abilities: Array[String] = []
var _expires := 0

func seeker() -> bool:
	return Time.get_ticks_msec() < _seeker_until

func linked() -> bool:
	return session!="" and Time.get_ticks_msec()<_expires

func proof() -> String:
	if not proofs.has(selected): return ""
	return "https://explorer.solana.com/address/%s?cluster=devnet" % proofs[selected].mint

func pending_plot() -> String:
	for id: String in Territories.catalog():
		if practice_can_claim(id): return id
	return ""

func signable(id: String) -> bool:
	if not practice_can_claim(id): return false
	var parent: String = Territories.plot(id).get("parent","")
	return parent=="" or proofs.has(parent)

func restore(payload: Dictionary) -> bool:
	if payload.get("success")!=true or payload.get("chain")!="devnet" or not payload.get("claims") is Array:
		notice = str(payload.get("error","Wallet not connected. Try again.")).left(88)
		if payload.get("expired",false) or "Link wallet again" in notice: session = ""
		return false
	var key := str(payload.get("playerId",""))
	var signature := str(payload.get("session",session))
	if signature.length()!=64 or key.length()<32 or key.length()>44 or int(payload.get("slot",0))<=0:
		notice = "Link wallet again."
		return false
	if owner!="" and owner!=key and (not proofs.is_empty() or Profile.data().has_section("island_owner")):
		notice = "Use the wallet that claimed this island."
		return false
	var verified := {}
	for entry in payload.claims:
		if not entry is Dictionary: continue
		var parcel := str(entry.get("parcel",""))
		if not Territories.catalog().has(parcel) or int(entry.get("area",0))!=Territories.area(parcel): continue
		var parent: String = Territories.plot(parcel).get("parent","")
		if parent!="" and not verified.has(parent): continue
		var mint := str(entry.get("mint",""))
		if mint.length()<32 or mint.length()>44: continue
		verified[parcel] = {"mint":mint,"owner":key,"account":entry.get("account","")}
	var requested := str(payload.get("requested",""))
	if requested!="" and not verified.has(requested):
		notice = "Deed not yet finalized."
		return false
	var config := Profile.data()
	var before := config.encode_to_text()
	if not verified.is_empty(): config.set_value("island_owner","wallet",key)
	for id: String in verified:
		var section := _plot_section(id)
		if config.get_value(section,"stage","")=="cleared":
			config.set_value("outpost","timber",practice_timber()+cargo(id))
		# This marker only prompts the next wallet check. Never use it for land rights.
		config.set_value(section,"stage","recorded")
		if id in ["river","ridge"]: config.set_value("trail",id,{})
	if Profile.persist()!=OK:
		config.clear()
		config.parse(before)
		notice = "Save failed. Restore from wallet."
		return false
	proofs = verified
	owner = key
	session = signature
	if payload.has("session"):
		_expires = Time.get_ticks_msec()+21540000
		_seeker_until = Time.get_ticks_msec()+1800000 if payload.get("seeker")==true else 0
	abilities.clear()
	for finish in payload.get("finishes",[]): grant_finish(str(finish))
	notice = "Deed confirmed" if requested!="" else ("Seeker verified" if seeker() else "Wallet linked")
	return true

func _init() -> void:
	var profile := Profile.data()
	owner = str(profile.get_value("island_owner","wallet",""))
	var reclaimed := int(profile.get_value("landing_practice", "timber", 0))
	if reclaimed > 0:
		var balance := Profile.timber()
		profile.set_value("outpost", "timber", balance + reclaimed)
		profile.set_value("landing_practice", "timber", 0)
		if Profile.persist() != OK:
			profile.set_value("outpost", "timber", balance)
			profile.set_value("landing_practice", "timber", reclaimed)
	var saved: Variant = profile.get_value("winter_watch", "assignments", {})
	if saved is Dictionary and saved.size() == plan.size() and plan.keys().all(func(role: String):
		var value: Variant = saved.get(role)
		return value is int and value >= 0 and value <= 6):
		plan.merge(saved, true)


func update(payload: Dictionary) -> void:
	var snapshot: Variant = payload.get("night")
	if snapshot is Dictionary:
		if night.get("date", "") != snapshot.get("date", ""):
			locked = bool(payload.get("locked", false))
		else:
			locked = locked or bool(payload.get("locked", false))
		night = snapshot
	elif not payload.has("error"):
		night = {}


func crew_left() -> int:
	return 6 - int(plan.gateCrew) - int(plan.riverCrew) - int(plan.runners)


func adjust(role: String, amount: int) -> void:
	if not pending and role in ["gateCrew", "riverCrew", "runners"] and abs(amount) == 1:
		if (amount < 0 and plan[role] > 0) or (amount > 0 and crew_left() > 0):
			plan[role] += amount
			Profile.data().set_value("winter_watch", "assignments", plan.duplicate())
			Profile.persist()


func date() -> String:
	return str(night.get("date", ""))


func sees_thaw() -> bool:
	return bool(night.get("thaw", false))


func owns_landing() -> bool:
	return not wallet.is_empty() and bool(Profile.data().get_value("landing", wallet, false))


func owns_plot(id: String, online: bool) -> bool:
	if online:
		return id in online_claims or (id == Territories.RIVER and owns_landing())
	return practice_owned(id)


func owned_plots(online: bool) -> Array[String]:
	var ids: Array[String] = []
	for id: String in Territories.catalog():
		if owns_plot(id, online):
			ids.append(id)
	return ids


func can_claim() -> bool:
	if selected not in [Territories.RIVER,Territories.RIDGE]:
		return false
	var evidence := claim_evidence()
	return available and not date().is_empty() and evidence.get("date") == date() and not owns_plot(selected, true)


func claim_evidence() -> Dictionary:
	return Profile.data().get_value("expedition_receipts", wallet + "/" + selected, {})


func remember_expedition(raid: Dictionary, kills: int) -> Error:
	var evidence := {
		"date": str(raid.id), "territoryId": str(raid.territory),
		"expeditionId": str(raid.expedition_id), "kills": kills,
	}
	var profile := Profile.data()
	profile.set_value("expedition_receipts", wallet + "/" + raid.territory, evidence)
	var saved := Profile.persist()
	if saved != OK:
		profile.erase_section_key("expedition_receipts", wallet + "/" + raid.territory)
	return saved


func can_hunt() -> bool:
	if selected not in [Territories.RIVER,Territories.RIDGE]:
		return false
	var parcel := Territories.plot(selected)
	var parent := str(parcel.get("parent", ""))
	return available and not date().is_empty() and not wallet.is_empty() and (not parcel.requiresThaw or sees_thaw()) and not owns_plot(selected, true) and not can_claim() and (parent.is_empty() or owns_plot(parent, true)) and bool(Profile.data().get_value("defense", wallet + "/" + date(), false))


func load_standings(payload: Dictionary) -> void:
	if payload.has("error"):
		standings_state = str(payload.error)
		return
	if str(payload.get("owner", "")) != wallet:
		return
	online_claims = payload.get("owned", [])
	council = payload.get("entries", [])
	standings_state = ""
	


func grant_finish(id: String) -> void:
	if id not in ["ember","frost"]: return
	if id not in abilities: abilities.append(id)
	if not Profile.owned(id):
		Profile.data().set_value("finishes", id, true)
		Profile.persist()


func perk() -> String:
	return Profile.finish() if Profile.finish() in abilities else ""

func defense(accepted_plan: Dictionary, is_daily: bool) -> Dictionary:
	var holdings := owned_plots(is_daily)
	var spec := {
		"pressure": mini(2, floori(Territories.combined_area(holdings) / 120.0)), "ridge": Territories.RIDGE in holdings,
		"id": date() if is_daily else "crew_practice", "encounter": "gate_and_river",
		"mode": "daily" if is_daily else "training", "mission": "winter_night",
		"label": "Daily defense" if is_daily else "Crew practice",
		"plan": accepted_plan.duplicate(true),
	}
	if not is_daily:
		spec.merge({
			"quick_start": true, "wave_sizes": [3, 4, 5], "fronts": "both", "old_red": false,
			"landing": practice_owned(), "thaw": practice_owned(),
			"gate_brace": 25 if bool(Profile.data().get_value("outpost", "gate_reinforced", false)) else 0,
			"river_brace": 30 if bool(Profile.data().get_value("landing_practice", "river_brace", false)) else 0,
		})
	if is_daily:
		spec.merge({
			"fronts": night.get("fronts", "gate"), "wave_sizes": night.get("waveSizes", [3, 3]),
			"old_red": night.get("oldRed", false), "range": night.get("rangePct", 0),
			"thaw": sees_thaw(), "landing": owns_landing(),
			"timber": 6, "river_brace": 30 if has_trade_brace() else 0,
		})
	return spec


func expedition(is_daily: bool, parcel := Territories.RIVER, permit := "") -> Dictionary:
	var plot := Territories.plot(parcel)
	return {
		"id": date() if is_daily else "landing_practice", "encounter": "gate_and_river", "territory": parcel,
		"mode": "expedition" if is_daily else "training", "mission": "winter_night", "hunt": true,
		"wave_sizes": plot.waves, "fronts": "river", "old_red": false, "timber": 3 if parcel == Territories.RIVER else 0, "label": plot.name,
		"expedition_id": permit,
	}


func visit() -> Dictionary:
	return {
		"id": "landing_visit", "encounter": "gate_and_river", "mode": "training", "mission": "winter_night",
		"visit": true, "landing": true, "thaw": selected == Territories.RIVER, "territory": selected,
	}


func record_dawn(id: String, held: bool, payout: int) -> Error:
	var key := wallet + "/" + id
	var profile := Profile.data()
	if profile.has_section_key("defense", key):
		return OK
	var old := Profile.timber()
	profile.set_value("defense", key, held)
	profile.set_value("outpost", "timber", old + payout)
	var saved := Profile.persist()
	if saved != OK:
		profile.erase_section_key("defense", key)
		profile.set_value("outpost", "timber", old)
	return saved


func record_claim(owner: String, parcel := Territories.RIVER) -> Error:
	if owner != wallet or owner.is_empty():
		return ERR_UNAUTHORIZED
	if parcel not in online_claims:
		online_claims.append(parcel)
	if parcel != Territories.RIVER:
		return OK
	var profile := Profile.data()
	profile.set_value("landing", owner, true)
	var saved := Profile.persist()
	if saved != OK:
		profile.erase_section_key("landing", owner)
	return saved


func _plot_section(id: String) -> String:
	return "landing_practice" if id == Territories.RIVER else id + "_parcel"


func secured_plots() -> Array[String]:
	return owned_plots(false)

func core_plots() -> Array[String]:
	var result: Array[String] = []
	for id in secured_plots():
		if id not in Territories.FRONTIER: result.append(id)
	return result

func settle_world(world, replay := "", visiting := "") -> void:
	# The work site exists before the player earns a deed. Its production and
	# the permanent map marker still come exclusively from wallet proofs.
	var built := secured_plots()
	if visiting != "" and visiting not in built:
		built.append(visiting)
	Settlements.show_sites(world, built, replay)


func assign_route(watch: Dictionary, id: String) -> void:
	var route := Territories.plot(id)
	watch["route"] = id
	watch["route_side"] = route.side
	watch["route_objective"] = route.objective
	watch["label"] = route.name
	watch["fronts"] = route.side
	watch["relief"] = id
	watch["territory"] = id
	watch["wave_sizes"] = Territories.waves(id)

func route_for(watch: Dictionary) -> void:
	var routes := secured_plots()
	watch["settlements"] = routes.size()
	if watch.get("mode") != "winter" or watch.has("journey"):
		return
	var night_number := int(watch.winter_night)
	var closed: Array = watch.get("closed",[])
	watch["landing"] = Territories.RIVER in routes and "river" not in closed
	watch["ridge"] = Territories.RIDGE in routes and "gate" not in closed
	if Territories.HARBOUR in routes and "river" not in closed:
		watch["timber"] = int(watch.get("timber", 6)) + 3
	if Territories.PASS in routes and "gate" not in closed:
		watch["gate_brace"] = int(watch.get("gate_brace", 0)) + 25
	# The second front opens as soon as its night arrives. If both are
	# unfinished, alternate them so a missed delivery never blocks the pass.
	var candidates: Array[String] = []
	for id: String in Territories.WINTER_ROUTES:
		if id not in routes and night_number >= Territories.plot(id).night:
			candidates.append(id)
	for site in Territories.FRONTIER:
		var years: int = Territories.plot(site).season
		if site not in routes and int(watch.get("season",1))>=years and night_number>=4 and Territories.plot(site).parent in routes:
			candidates.append(site)
			break
	if not candidates.is_empty():
		var id := candidates[night_number % candidates.size()]
		assign_route(watch,id)
	else:
		# A contested road takes priority over leaving the village. Only
		# settlements already reached in this save can request relief.
		var site: String = {6:"harbour",8:"pass",11:"ridge",13:"river"}.get(night_number,"")
		# Make the later settlements part of every winter once they're built.
		# Rotate the routes instead of consuming all the village watches.
		if night_number in [3, 9] and int(watch.get("season",1))>1:
			var extras := Territories.FRONTIER.filter(func(key): return key in routes)
			if not extras.is_empty():
				site = extras[(int(watch.season) - 2 + (1 if night_number == 9 else 0)) % extras.size()]
		if site in routes:
			watch["relief"] = site
			watch["territory"] = site
			watch["route_objective"] = Territories.relief_task(site)
			watch["label"] = Territories.title(site)
			watch["wave_sizes"] = Territories.waves(site, true)
		else:
			watch["route_objective"] = "Protect the timber runners" if night_number % 2 == 0 else "Keep the bridge intact"


func record_winter(winter, spec: Dictionary, result, payoff: int) -> Error:
	var id := str(spec.get("route", ""))
	var earned: bool = result.held and result.objective_done and result.hunting and id == spec.get("relief","") \
		and (id in Territories.WINTER_ROUTES or id in Territories.FRONTIER) and id not in secured_plots() and not practice_can_claim(id) \
		and Territories.plot(id).side not in result.broken_posts
	var save := Profile.data()
	var section := _plot_section(id)
	# The unlock, roster, balance and next night are one profile write. A
	# retry after a failed write must not grant the site or pay a second time.
	if earned:
		save.set_value(section, "stage", "cleared")
		save.set_value(section, "cargo", 0)
	if result.held and not spec.has("relief"):
		for extra: String in Territories.FRONTIER:
			var side := Territories.side(extra)
			if practice_owned(extra) and side not in result.broken_posts and side not in spec.get("closed",[]):
				payoff += 4
				spec["trade_income"] = int(spec.get("trade_income",0))+4
	# Salt ships with a successful field run and is spent at the next
	# frozen village defense. Persist it with the outcome in one write.
	var salt := 1 if spec.has("relief") and result.held and result.objective_done else -int(spec.get("salt_used",0))
	var status: Error = winter.record(int(spec.winter_night), result.held, result.roster, result.old_red_escaped, payoff, result.broken_posts, [] if spec.has("relief") else result.attacked,salt)
	if earned:
		if status == OK:
			selected = id
			spec["secured_now"] = id
		else:
			save.erase_section_key(section, "cargo")
			save.erase_section_key(section, "stage")
	return status


func practice_owned(id := Territories.RIVER) -> bool:
	return proofs.has(id)


func practice_can_claim(id := Territories.RIVER) -> bool:
	return not proofs.has(id) and str(Profile.data().get_value(_plot_section(id), "stage", "")) in ["cleared","recorded","owned"]


func practice_timber() -> int:
	return Profile.timber()


func practice_clear(id := Territories.RIVER, reward := TRADE_COST) -> Error:
	if practice_owned(id) or practice_can_claim(id):
		return OK
	var section := _plot_section(id)
	Profile.data().set_value(section, "cargo", reward)
	return _save_practice("cleared", practice_timber(), id)


func cargo(id: String) -> int:
	return int(Profile.data().get_value(_plot_section(id), "cargo", TRADE_COST))


func practice_income(amount: int) -> Error:
	if not practice_owned() or amount <= 0:
		return OK
	return _save_practice("recorded", practice_timber() + amount)


func buy_river_brace() -> Error:
	var profile := Profile.data()
	if not practice_owned() or practice_timber() < TRADE_COST or profile.get_value("landing_practice", "river_brace", false):
		return ERR_UNAVAILABLE
	profile.set_value("landing_practice", "river_brace", true)
	var status := _save_practice("recorded", practice_timber() - TRADE_COST)
	if status != OK:
		profile.erase_section_key("landing_practice", "river_brace")
	return status


func has_trade_brace() -> bool:
	return owns_landing() and bool(Profile.data().get_value("landing_brace", wallet, false))


func buy_trade_brace() -> Error:
	var balance := Profile.timber()
	if not owns_landing() or has_trade_brace() or balance < TRADE_COST:
		return ERR_UNAVAILABLE
	var profile := Profile.data()
	profile.set_value("landing_brace", wallet, true)
	profile.set_value("outpost", "timber", balance - TRADE_COST)
	var status := Profile.persist()
	if status != OK:
		profile.erase_section_key("landing_brace", wallet)
		profile.set_value("outpost", "timber", balance)
	return status


func _save_practice(stage: String, timber: int, id := Territories.RIVER) -> Error:
	var profile := Profile.data()
	var section := _plot_section(id)
	var old_stage := str(profile.get_value(section, "stage", ""))
	var old_timber := practice_timber()
	profile.set_value(section, "stage", stage)
	profile.set_value("outpost", "timber", timber)
	var status := Profile.persist()
	if status != OK:
		profile.set_value(section, "stage", old_stage)
		profile.set_value("outpost", "timber", old_timber)
	return status


func deed(id: String) -> Dictionary:
	return proofs.get(id, {})


func _price_text() -> String:
	if quote.has("price"):
		var stamp := Time.get_time_string_from_unix_time(int(quote.at)).left(5)
		var stale := Time.get_unix_time_from_system() - int(quote.at) > SolPrice.FRESH_SECONDS
		return "SOL  $%.2f  ·  %s UTC%s" % [float(quote.price), stamp, " · Last seen" if stale else ""]
	if not night.is_empty():
		return "SOL  $%.2f  ·  %s UTC snapshot" % [float(night.closeUsd), date()]
	return "SOL price unavailable"


func view() -> Dictionary:
	var parent := str(Territories.plot(selected).get("parent", ""))
	var secured := secured_plots()
	var blocked := pending_plot()
	var restoring: bool = blocked!="" and Profile.data().get_value(_plot_section(blocked),"stage","")=="recorded"
	var detail := "No live watch scheduled"
	if available:
		if night.is_empty():
			detail = "Daily market data unavailable"
		else:
			var sizes: Array = night.get("waveSizes", [])
			var bears := 0
			for count in sizes:
				bears += int(count)
			detail = "%d waves   ·   %d bears   ·   %s   ·   %.1f%% below high" % [
				sizes.size(), bears, "Thaw" if sees_thaw() else ("Both fronts" if night.get("fronts") == "both" else "South gate"),
				float(night.get("dropPct", 0)),
			]
	return {
		"mac_wallet": OS.has_feature("macos"), "wallet_open": wallet_open, "deed": deed(selected),
		"parent_signed": parent.is_empty() or proofs.has(parent), "blocked":blocked,"restore":restoring,
		"connected":linked(),"abilities":abilities.duplicate(),"proof":proof()!="",
		"parent_id": parent, "parent_title": Territories.title(parent),
		"parcel_title": Territories.title(selected), "parcel_hint": Territories.hint(selected, selected in secured),
		"secured": secured, "secured_area": Territories.combined_area(secured),
		"daily_menu": true, "title": "Defend the village", "detail": detail, "price_text": _price_text(), "market_loaded": not quote.is_empty() or not night.is_empty(), "online": available and not night.is_empty(),
		"locked": locked, "remaining": crew_left(), "plan": plan.duplicate(), "waiting": pending,
		"market_source": str(night.get("source", "CoinGecko")) if quote.is_empty() else "CoinGecko",
		"notice": notice, "claim": can_claim(), "hunt": can_hunt(), "landing": proofs.has(selected),
		"selected": selected, "parcel_name": Territories.plot(selected).name, "parcel_area": Territories.area(selected),
		"local_land": [], "signed_land": secured_plots(),
		"area": Territories.combined_area(owned_plots(false)), "signed_area": Territories.combined_area(secured_plots()),
		"standings": council.duplicate(true), "standings_state": standings_state, "expedition_pending": expedition_pending,
		"trade_timber": Profile.timber(), "trade_brace": has_trade_brace(),
		"thaw": sees_thaw(), "practice_owned": practice_owned(selected), "practice_claim": practice_can_claim(selected),
		"cargo": cargo(selected), "practice_timber": practice_timber(), "river_brace": Profile.data().get_value("landing_practice", "river_brace", false),
	}
