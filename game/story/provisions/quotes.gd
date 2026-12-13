extends Node
## Anonymous, read-only mainnet quotes for one fictional SOL of island stores.
## Neither endpoint is given a wallet address. A quote never moves funds.
const SOL := "So11111111111111111111111111111111111111112"
const USDC := "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v"
const INPUT := "1000000000"
const QUERY := "inputMint=" + SOL + "&outputMint=" + USDC + "&amount=" + INPUT
const URLS := {
	"Jupiter": "https://api.jup.ag/swap/v2/order?" + QUERY,
	"Raydium": "https://transaction-v1.raydium.io/compute/swap-base-in?" + QUERY + "&slippageBps=50&txVersion=V0"
}
const VALID_MS := 30000
const HARBOR := "Harbor tariff"
const TARIFF := 48_000_000
var _rates: Dictionary = {}
var _pending: Dictionary = {}
var _asked_at := -60000

func request_rates() -> void:
	var now := Time.get_ticks_msec()
	if now - _asked_at < 8000:
		return
	_asked_at = now
	for provider: String in URLS:
		if _pending.has(provider) or amount(provider) > 0:
			continue
		var request := HTTPRequest.new()
		request.timeout = 6.0
		request.body_size_limit = 96 * 1024
		request.max_redirects = 0
		add_child(request)
		_pending[provider] = request
		request.request_completed.connect(_received.bind(provider,request), CONNECT_ONE_SHOT)
		if request.request(URLS[provider], PackedStringArray(["Accept: application/json"])) != OK:
			_pending.erase(provider)
			request.queue_free()

func amount(provider: String) -> int:
	if provider == HARBOR:
		return TARIFF
	var rate: Dictionary = _rates.get(provider,{})
	if not rate.is_empty() and Time.get_ticks_msec() - int(rate.received) < VALID_MS:
		return int(rate.micros)
	return 0

func pending(provider: String) -> bool:
	return _pending.has(provider)

func _received(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, provider: String, request: HTTPRequest) -> void:
	_pending.erase(provider)
	request.queue_free()
	if code != 200 or result != HTTPRequest.RESULT_SUCCESS:
		return
	var value := parse_output(provider,JSON.parse_string(body.get_string_from_utf8()))
	if value > 0:
		_rates[provider] = {"micros": value, "received": Time.get_ticks_msec()}

static func parse_output(provider: String, payload: Variant) -> int:
	if not payload is Dictionary or not provider in URLS:
		return 0
	var quote: Dictionary = payload
	var output_key := "outAmount"
	var input_key := "inAmount"
	if provider == "Raydium":
		if payload.get("success") != true or not payload.get("data") is Dictionary:
			return 0
		quote = payload.data
		if quote.get("swapType") != "BaseIn":
			return 0
		output_key = "outputAmount"
		input_key = "inputAmount"
	elif quote.get("swapMode") != "ExactIn":
		return 0
	if quote.get("inputMint") != SOL or quote.get("outputMint") != USDC or quote.get(input_key) != INPUT:
		return 0
	var out: Variant = quote.get(output_key)
	var route: Variant = quote.get("routePlan")
	if not route is Array or route.is_empty() or not out is String or out.length() > 15 or not out.is_valid_int():
		return 0
	return maxi(int(out),0)
