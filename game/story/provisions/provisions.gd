extends Node3D
## The co-op has one fictional SOL in freight credit and room for one extra kit.
signal transmission(speaker: String, message: String)
signal completed(result: Dictionary)
const Depot := preload("res://story/provisions/depot.gd")
const Quotes := preload("res://story/provisions/quotes.gd")
const ReceiptDesk := preload("res://story/provisions/desk.gd")
const PROVIDERS := ["Jupiter","Raydium",Quotes.HARBOR]
const OIL_PRICE := 16_000_000
const SLING_PRICE := 32_000_000
const DROP_RADIUS := 1.55
const SWAP_SCREENS := {
	"Jupiter":"https://jup.ag/swap/SOL-USDC",
	"Raydium":"https://raydium.io/swap/?inputMint=sol&outputMint=" + Quotes.USDC
}
var depot := Depot.new()
var quotes := Quotes.new()
var _desk: ReceiptDesk
var stage := "closed"
var provider := ""
var credit := 0
var loadout := "standard"
var supplies := 0
var _speed := Vector3.ZERO
var _taut := false
var _history: Dictionary = {}
var _near := false
var _board_tick := 0.0
var _warned := false

func _ready() -> void:
	add_child(depot)
	add_child(quotes)

func configure(history: Dictionary) -> void:
	_history = history.duplicate(true)

func begin() -> void:
	stage = "counter"
	provider = ""
	credit = 0
	loadout = "standard"
	supplies = 0
	_warned = false
	_taut = false
	_near = false
	_speed = Vector3.ZERO
	depot.sled.position = Depot.BAY
	depot.sled.rotation = Vector3.ZERO
	depot.tow.hide()
	depot.show_load(loadout)
	depot.shelves.text = "FREIGHT\n1 SOL"
	if _history.get("signal",{}).get("disclosure") == "broadcast":
		transmission.emit("CO-OP", "I heard Runa on the open channel. I still have her place in the freight book. Come see.")
	else:
		transmission.emit("CO-OP", "Mara says a keeper came back. Send her my coat. You can find me at the western counter.")

func entry_position() -> Vector3:
	return Vector3(-9.65,0.05,16.2)

func restore_scene(result: Dictionary) -> void:
	loadout = str(result.get("loadout","standard"))
	supplies = int(result.get("supplies",0))
	depot.sled.position = Depot.LANDING
	depot.show_load(loadout,supplies)
	depot.shelves.text = "FREIGHT\nASHORE"
	retire()

func retire() -> void:
	stage = "closed"
	depot.tow.hide()
	_speed = Vector3.ZERO

func objective() -> String:
	match stage:
		"counter": return "Visit the western co-op"
		"quotes": return "Price the island's freight"
		"manifest": return "Choose the extra freight"
		"hitch": return "Take the sledge line"
		"haul": return "Tow supplies to the striped berth"
		"receipt": return "Hand over the manifest"
	return ""

func status() -> String:
	match stage:
		"quotes": return "Island reserve · 1 simulated SOL"
		"manifest": return "%s · %.2f USDC freight credit" % [provider,credit/1e6]
		"hitch": return "Freight waiting · %s" % _kit_name()
		"haul": return "Pull to steer · double back if the runners catch"
		"receipt": return "%s · ready for Kestrel" % _kit_name()
	return "Western Co-operative"

func destination() -> Vector3:
	match stage:
		"counter", "quotes", "manifest": return Depot.COUNTER
		"hitch": return depot.sled.global_position
	return Depot.LANDING

func _flat_distance(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func action(at: Vector3) -> String:
	if stage == "haul":
		return "SET DOWN" if _flat_distance(depot.sled.global_position,Depot.LANDING) < DROP_RADIUS else "LET GO"
	if stage == "hitch" and at.distance_to(depot.sled.global_position) < 2.2: return "TAKE LINE"
	if stage == "counter" and at.distance_to(Depot.COUNTER) < 2.15: return "OPEN LEDGER"
	if stage == "receipt" and at.distance_to(Depot.LANDING) < 3.4: return "HAND OVER"
	return ""

func interact(at: Vector3) -> bool:
	var command := action(at)
	match command:
		"OPEN LEDGER":
			stage = "quotes"
			_near = true
			quotes.request_rates()
			transmission.emit("CO-OP", "One SOL from the village book. Which freight rate shall I write down?")
		"TAKE LINE":
			stage = "haul"
			_speed = Vector3.ZERO
			transmission.emit("CO-OP", "Take up the slack. Bring her between the red stakes by the water.")
		"SET DOWN":
			stage = "receipt"
			_speed = Vector3.ZERO
			depot.tow.hide()
			transmission.emit("DOCKHAND", "Right in the berth. Pass me the manifest and she's ours.")
		"LET GO":
			stage = "hitch"
			depot.tow.hide()
		"HAND OVER":
			stage = "done"
			var spent := supplies * (OIL_PRICE if loadout == "lamp_oil" else SLING_PRICE)
			completed.emit({"loadout":loadout,"tide_bonus":float(supplies*8) if loadout=="lamp_oil" else 0.0,
				"cargo_guard":1 if loadout=="cargo_sling" else 0,"provider":provider,"supplies":supplies,
				"budget_usdc":credit/1e6,"balance_usdc":(credit-spent)/1e6})
		_: return false
	return true

func choices() -> PackedStringArray:
	if not _near: return PackedStringArray()
	if stage == "quotes":
		var rows := PackedStringArray()
		for name_value: String in PROVIDERS:
			var micros := quotes.amount(name_value)
			if micros > 0:
				var label := "Offline tariff" if name_value == Quotes.HARBOR else name_value
				rows.append("%s   %.2f USDC" % [label,micros/1e6])
			else:
				rows.append("%s   %s" % [name_value,"Checking…" if quotes.pending(name_value) else "Retry quote"])
		return rows
	if stage == "manifest":
		var tins := oil_units()
		var options := PackedStringArray(["Lamp oil · +%d s to land" % (tins*8) if tins else "Lamp oil · insufficient credit",
			"Cargo sling · save one case" if credit >= SLING_PRICE else "Cargo sling · insufficient credit",
			"Keep credit · standard load"])
		if SWAP_SCREENS.has(provider):
			options.append("Open %s swap site ↗" % provider)
			options.append("Look up public swap receipt")
		return options
	return PackedStringArray()

func oil_units() -> int:
	return mini(3,floori(float(credit)/OIL_PRICE))

func choose(index: int) -> void:
	if not _near or index < 0 or index >= choices().size(): return
	if stage == "manifest" and index == 3:
		OS.shell_open(SWAP_SCREENS[provider])
		return
	if stage == "manifest" and index == 4:
		if not is_instance_valid(_desk):
			_desk = ReceiptDesk.new()
			add_child(_desk)
		_desk.open(provider)
		return
	if stage == "quotes":
		var choice: String = PROVIDERS[index]
		var amount := quotes.amount(choice)
		if amount <= 0:
			quotes.request_rates()
			return
		provider = choice
		credit = amount
		stage = "manifest"
		depot.shelves.text = "%s\n%.2f USDC" % [provider.to_upper(),credit/1e6]
		transmission.emit("CO-OP", "Oil lets the pilot hold offshore. A sling keeps a case aboard if the pier takes a hit. One fits.")
		return
	if stage != "manifest": return
	match index:
		0:
			supplies = oil_units()
			if supplies == 0: return
			loadout = "lamp_oil"
		1:
			if credit < SLING_PRICE: return
			loadout = "cargo_sling"
			supplies = 1
		2:
			loadout = "standard"
			supplies = 0
	stage = "hitch"
	depot.show_load(loadout,supplies)
	transmission.emit("CO-OP", "I've marked the sledge for Kestrel. Her crew will be waiting at the landing.")

func _kit_name() -> String:
	match loadout:
		"lamp_oil": return "%d oil tins" % supplies
		"cargo_sling": return "cargo sling"
	return "standard load"

func advance(delta: float, player: Node3D) -> void:
	if stage in ["closed","done"]: return
	var at := player.global_position
	if stage in ["quotes","manifest"]:
		_near = at.distance_to(Depot.COUNTER) < 3.0
		_board_tick -= delta
		if stage == "quotes" and _board_tick <= 0:
			_board_tick = 0.5
			var live := maxi(quotes.amount("Jupiter"),quotes.amount("Raydium"))
			depot.shelves.text = ("SOL / USDC\n%.2f" % (live/1e6)) if live > 0 else "ISLAND TARIFF\n48.00"
	if stage != "haul":
		return
	var gap := at-depot.sled.global_position
	gap.y = 0.0
	var distance := gap.length()
	if distance > 6.0:
		stage = "hitch"
		_speed = Vector3.ZERO
		depot.tow.hide()
		transmission.emit("CO-OP", "Line slipped. Walk back to the sledge to take it again.")
		return
	_taut = distance > 1.48
	var pull := gap.normalized()*maxf(0,distance-1.48)*12.5
	_speed += pull*delta
	_speed *= exp(-2.9*delta)
	var speed_cap := 4.4 if loadout == "lamp_oil" else 5.2
	_speed = _speed.limit_length(speed_cap)
	var step := _speed * minf(delta,0.1)
	var from := depot.sled.global_position
	if step.length_squared() > 0.000001:
		var support := _snow_height(from+step)
		if is_finite(support) and absf(support-from.y) < 0.38:
			step.y = support - from.y
			var struck := depot.sled.move_and_collide(step)
			if struck:
				var slide := struck.get_remainder().slide(struck.get_normal())
				if slide.length_squared() > 0.00001: depot.sled.move_and_collide(slide)
				_speed = _speed.slide(struck.get_normal())
		else:
			_speed = Vector3.ZERO
		var travel := depot.sled.global_position-from
		depot.runner_noise(travel.length())
		if _taut and travel.length() > 0.006:
			var heading := atan2(-gap.x,-gap.z)
			depot.sled.rotation.y = lerp_angle(depot.sled.rotation.y,heading,minf(delta*4,1.0))
	depot.rope_to(at+Vector3.UP*0.78)
	if _flat_distance(depot.sled.global_position,Depot.LANDING) < DROP_RADIUS and not _warned:
		_warned = true
		transmission.emit("DOCKHAND", "That'll do. Set her down between the stakes.")

func _snow_height(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.32,at+Vector3.DOWN*0.90,1)
	q.exclude = [depot.sled.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.65 or hit.position.y < -0.60:
		return INF
	return float(hit.position.y)
