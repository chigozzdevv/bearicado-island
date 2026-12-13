extends Node

signal island_weather(payload: Dictionary)
signal island_signed(payload: Dictionary)
signal callout_received(payload: Dictionary)
signal seal_received(payload: Dictionary)
signal night_received(payload: Dictionary)
signal night_signed(payload: Dictionary)
signal territories_received(payload: Dictionary)
signal expedition_opened(payload: Dictionary)

const REFRESH_INTERVAL := 18.0

var active := false
var daily_active := false
var territories_active := false
var island_active := false
var alerts := false
var _check := 0.0
var _weather := 0.0
var _prices: Node
var price_origin := ""
var _visit := Vector2i(-1, -1)
var _plugin: Object
var _remaining := REFRESH_INTERVAL


func _ready() -> void:
	set_process(false)
	if not Engine.has_singleton("Bearricade"):
		return
	_plugin = Engine.get_singleton("Bearricade")
	# Android plugins bind Java methods separately from the ordinary Object methods.
	var lookup := &"has_java_method" if _plugin.has_method("has_java_method") else &"has_method"
	island_active = _plugin.call(lookup, &"refreshIsland") and _plugin.has_signal("island_signed") and _plugin.has_signal("island_weather")
	if island_active:
		if _plugin.call(lookup, &"islandOrigin") and _plugin.call(lookup, &"streamPrice"):
			price_origin = str(_plugin.call("islandOrigin")).trim_suffix("/")
		_plugin.connect("island_weather", _island.bind(island_weather), CONNECT_DEFERRED)
		_plugin.connect("island_signed", _island.bind(island_signed), CONNECT_DEFERRED)
		set_process(true)
	active = (
		_plugin.call(lookup, &"refreshCallout")
		and _plugin.call(lookup, &"sealDefense")
		and _plugin.has_signal("callout_updated")
		and _plugin.has_signal("defense_sealed")
	)
	daily_active = (
		_plugin.call(lookup, &"refreshNight") and _plugin.call(lookup, &"signNight")
		and _plugin.has_signal("night_updated") and _plugin.has_signal("night_signed")
	)
	territories_active = (
		daily_active and _plugin.call(lookup, &"refreshTerritories") and _plugin.call(lookup, &"startExpedition")
		and _plugin.has_signal("territories_updated") and _plugin.has_signal("expedition_opened")
	)
	if territories_active:
		_plugin.connect("territories_updated", _receive_territories, CONNECT_DEFERRED)
		_plugin.connect("expedition_opened", _open_expedition, CONNECT_DEFERRED)
	if daily_active:
		_plugin.connect("night_updated", _receive_night, CONNECT_DEFERRED)
		_plugin.connect("night_signed", _receive_night_signature, CONNECT_DEFERRED)
		set_process(true)
		if not island_active: refresh.call_deferred()
		return
	if not active:
		return
	_plugin.connect("callout_updated", _receive_callout, CONNECT_DEFERRED)
	_plugin.connect("defense_sealed", _receive_seal, CONNECT_DEFERRED)
	set_process(true)
	refresh.call_deferred()


func follow_prices(feed: Node) -> void:
	_prices = feed
	feed.updated.connect(func(quote: Dictionary):
		_plugin.call("streamPrice", JSON.stringify(quote)))


func _process(delta: float) -> void:
	if island_active:
		_check -= delta
		_weather -= delta
		if _check <= 0.0:
			_check = 0.75
			var previous := alerts
			alerts = bool(_plugin.call("watchStatus"))
			if alerts and not previous: _weather = 0.0
			var streaming: bool = is_instance_valid(_prices) and _prices.streaming()
			if (_weather <= 0.0 and not streaming) or _plugin.call("islandArrival") or (alerts and not previous):
				_weather = 30.0
				_plugin.call("refreshIsland")
		return
	_remaining -= delta
	if _remaining <= 0.0:
		refresh()


func _island(raw: String, channel: Signal) -> void:
	var payload: Variant = JSON.parse_string(raw)
	channel.emit(payload if payload is Dictionary else {})


func sign_island(parcel: String, owner: String) -> void:
	if island_active: _plugin.call("signIsland",parcel,owner)


func submit_deed(parcel: String, owner: String, session: String) -> void:
	if island_active: _plugin.call("submitDeed",parcel,owner,session)


func update_widget(area: int, night: int) -> void:
	var state := Vector2i(area,night)
	if not island_active or state == _visit: return
	_visit = state
	_plugin.call("islandVisit",area,night)


func toggle_alerts() -> void:
	if island_active: _plugin.call("toggleAlerts")


func refresh() -> void:
	if not active and not daily_active:
		return
	_remaining = REFRESH_INTERVAL
	_plugin.call("refreshNight" if daily_active else "refreshCallout")


func seal(callout_id: String, crew_post: String) -> void:
	if not active or callout_id.is_empty():
		return
	var plan := {
		"gateCrew": 1 if crew_post == "gate" else 0,
		"riverCrew": 1 if crew_post == "river" else 0,
		"trapCrew": 0,
		"runners": 0,
	}
	_plugin.call("sealDefense", JSON.stringify({"calloutId": callout_id, "plan": plan}))


func _receive_callout(raw: String) -> void:
	var payload: Variant = JSON.parse_string(raw)
	if payload is Dictionary:
		callout_received.emit(payload)


func _receive_seal(raw: String) -> void:
	var payload: Variant = JSON.parse_string(raw)
	if payload is Dictionary:
		seal_received.emit(payload)

func sign_night(action: String, date: String, plan: Dictionary, evidence := {}) -> void:
	if daily_active:
		var input := {"action": action, "date": date, "plan": plan}
		input.merge(evidence)
		_plugin.call("signNight", JSON.stringify(input))


func refresh_territories(owner: String) -> void:
	if territories_active:
		_plugin.call("refreshTerritories", owner)


func start_expedition(date: String, parcel: String) -> void:
	if territories_active:
		_plugin.call("startExpedition", JSON.stringify({"date": date, "territoryId": parcel}))


func _receive_territories(raw: String) -> void:
	var payload: Variant = JSON.parse_string(raw)
	if payload is Dictionary:
		territories_received.emit(payload)


func _open_expedition(raw: String) -> void:
	var payload: Variant = JSON.parse_string(raw)
	if payload is Dictionary:
		expedition_opened.emit(payload)


func _receive_night(raw: String) -> void:
	var payload: Variant = JSON.parse_string(raw)
	if payload is Dictionary:
		night_received.emit(payload)


func _receive_night_signature(raw: String) -> void:
	var payload: Variant = JSON.parse_string(raw)
	if payload is Dictionary:
		night_signed.emit(payload)
