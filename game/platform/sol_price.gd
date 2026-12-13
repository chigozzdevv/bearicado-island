extends Node
## One read-only SOL connection per running game. Background widgets and
## deep links still use the same last-known server snapshot.

signal updated(quote: Dictionary)

const Weather := preload("res://world/weather.gd")
const ORIGIN := "https://bearicado.termbook.xyz"
const FRESH_SECONDS := Weather.FRESH_SECONDS
const UTC_PATTERN := "^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])T" + \
	"([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]([.][0-9]+)?Z$"
var origin := ORIGIN
var native_snapshot := false
var _request: HTTPRequest
var _quote: Dictionary = {}
var _socket: WebSocketPeer
var _opened := 0
var _last_event := -1
var _next_try := 0
var _next_fetch := 0
var _backoff := 1000
var _asleep := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not native_snapshot:
		_request = HTTPRequest.new()
		_request.timeout = 9.0
		_request.body_size_limit = 8192
		_request.use_threads = true
		add_child(_request)
		_request.request_completed.connect(_complete)
	# Give the stream a moment to send its cached price on connect.
	_next_fetch = Time.get_ticks_msec() + 2500


func streaming() -> bool:
	return _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN \
		and _last_event >= 0 and Time.get_ticks_msec() - _last_event < Weather.STREAM_SECONDS * 1000


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		_asleep = true
		_disconnect()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_asleep = false
		_next_try = 0
		_next_fetch = 0


func _disconnect() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	_last_event = -1


func _retry(now: int) -> void:
	_disconnect()
	_next_try = now + _backoff + randi_range(0, 750)
	_backoff = mini(60000, _backoff * 2)


func _process(_delta: float) -> void:
	if _asleep: return
	var now := Time.get_ticks_msec()
	if _socket == null and now >= _next_try:
		_socket = WebSocketPeer.new()
		_socket.inbound_buffer_size = 16384
		_socket.max_queued_packets = 8
		_opened = now
		var url := origin.replace("https://","wss://").replace("http://","ws://") + "/island/stream"
		if _socket.connect_to_url(url) != OK:
			_retry(now)
	if _socket != null:
		_socket.poll()
		var state := _socket.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			while _socket != null and _socket.get_available_packet_count() > 0:
				var body := _socket.get_packet()
				if _socket.was_string_packet() and body.size() < 8192:
					_receive(body, true)
			if now - maxi(_last_event, _opened) > 150000:
				_retry(now)
		elif state == WebSocketPeer.STATE_CLOSED or now - _opened > 9000:
			_retry(now)
	if not native_snapshot and not streaming() and now >= _next_fetch:
		_next_fetch = now + 30000
		_request.request(origin + "/island/current", PackedStringArray(["Accept: application/json"]))


func _receive(body: PackedByteArray, stream: bool) -> void:
	var now := int(Time.get_unix_time_from_system())
	var next := parse_markets(body, now)
	if next.is_empty() or next.at < _quote.get("at", 0): return
	var duplicate: bool = next.at == _quote.get("at", 0)
	if stream:
		if next.get("source") != "CoinGecko": return
		# A replayed snapshot must not suppress the HTTP fallback.
		if (not duplicate or _last_event < 0) and now - next.at <= Weather.STREAM_SECONDS:
			_last_event = Time.get_ticks_msec()
			_backoff = 1000
	if duplicate: return
	_quote = next
	updated.emit(_quote.duplicate())


static func parse_markets(body: PackedByteArray, now: int) -> Dictionary:
	var data := JSON.new()
	if data.parse(body.get_string_from_utf8()) != OK:
		return {}
	if data.data is Dictionary and data.data.get("source") == "CoinGecko":
		return data.data if Weather.reading(data.data,now).live else {}
	if not data.data is Array:
		return {}
	for row: Variant in data.data:
		if not row is Dictionary or row.get("id") != "solana":
			continue
		if not Weather.valid_range(row.get("current_price"), row.get("high_24h"), row.get("low_24h")):
			return {}
		var stamp: Variant = row.get("last_updated")
		# CoinGecko publishes a UTC ISO timestamp, sometimes with fractional seconds.
		if not stamp is String or not RegEx.create_from_string(UTC_PATTERN).search(stamp):
			return {}
		var utc: String = stamp.left(19)
		var at := Time.get_unix_time_from_datetime_string(utc)
		if at <= 0 or at > now + Weather.CLOCK_SKEW or Time.get_datetime_string_from_unix_time(at) != utc:
			return {}
		return {"price": float(row.current_price), "at": at, "high": float(row.high_24h), "low": float(row.low_24h)}
	return {}


func _complete(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var previous: int = _quote.get("at", 0)
	if result == HTTPRequest.RESULT_SUCCESS and status == 200:
		_receive(body, false)
	# HTTP completion also reports an empty or unchanged fallback. A late
	# response cannot overwrite a newer stream price or replay an alert.
	if not streaming() and previous == int(_quote.get("at", 0)):
		updated.emit(_quote.duplicate())
