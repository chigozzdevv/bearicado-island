extends Node
## Short-lived loopback page for the browser wallet. Verify finalized accounts again inside the game.
signal completed(id: String, receipt: Dictionary, error: String)
const Territories := preload("res://world/territories.gd")
const RPC := "https://api.devnet.solana.com"
const TOKEN_PROGRAM := "TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb"
const ISSUER_HEX := "483062e35010ea4f577cbb19f6b9aad20a89271ab0243c19b398fc3b6d80252d"
const ALPHABET := "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
const MAX_REQUEST := 8192
var _server := TCPServer.new()
var _peers := {}
var _deadline := 0
var _path := ""
var _host := ""
var _parcel := {}
var _receipt := {}
var _http: HTTPRequest

func _ready() -> void:
	set_process(false)

func begin(id: String, owner: String, partner := "", receipt := "", plan := {}) -> Error:
	var message := id in ["link","reward"]
	if (not message and not Territories.catalog().has(id)) or _server.is_listening() or _http:
		return ERR_UNAVAILABLE
	if not message and (owner.is_empty() or plan.get("owner") != owner or plan.get("parcel") != id):
		return ERR_INVALID_DATA
	var error := _server.listen(0, "127.0.0.1")
	if error != OK:
		return error
	_host = "127.0.0.1:%d" % _server.get_local_port()
	_path = "/" + Crypto.new().generate_random_bytes(24).hex_encode()
	_parcel = {"id":id, "owner":owner, "partner":partner, "receipt":receipt}
	if not message:
		_parcel.merge({"area":Territories.area(id),"name":Territories.plot(id).name})
		# Only the fixed claim fields belong in the short-lived browser page.
		var approval := {}
		for field in ["parcel","owner","rent","account","block","lastValidBlockHeight","signature"]:
			approval[field] = plan.get(field)
		_parcel["plan"] = approval
	_deadline = Time.get_ticks_msec() + 300000
	set_process(true)
	error = OS.shell_open("http://" + _host + _path)
	if error != OK:
		_close()
	return error

func _close() -> void:
	set_process(false)
	_server.stop()
	for peer: StreamPeerTCP in _peers:
		peer.disconnect_from_host()
	_peers.clear()
	if _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null

func cancel() -> void:
	_close()
	_receipt.clear()

func _finish(message: String) -> void:
	_close()
	completed.emit(_parcel.id, _receipt.duplicate() if message.is_empty() else {}, message)
	_receipt.clear()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _deadline:
		_finish("Wallet timed out. Reopen the claim to resume.")
		return
	while _server.is_connection_available() and _peers.size() < 6:
		var peer := _server.take_connection()
		_peers[peer] = {"buffer": PackedByteArray(), "until": Time.get_ticks_msec() + 7000}
	for peer: StreamPeerTCP in _peers.keys():
		peer.poll()
		var data: Dictionary = _peers[peer]
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() > data.until:
			_peers.erase(peer)
			continue
		var count := peer.get_available_bytes()
		if count == 0:
			continue
		if data.buffer.size() + count > MAX_REQUEST:
			peer.disconnect_from_host()
			_peers.erase(peer)
			continue
		var chunk := peer.get_data(count)
		if chunk[0] != OK:
			_peers.erase(peer)
			continue
		data.buffer.append_array(chunk[1])
		var request: String = data.buffer.get_string_from_ascii()
		var end := request.find("\r\n\r\n")
		if end < 0:
			continue
		var lines := request.left(end).split("\r\n")
		var headers := {}
		for line in lines:
			if ":" in line:
				headers[line.get_slice(":", 0).to_lower()] = line.substr(line.find(":") + 1).strip_edges()
		var body := request.substr(end + 4)
		if body.length() < int(headers.get("content-length", 0)):
			continue
		_serve(peer, lines[0], headers, body)
		_peers.erase(peer)
		if not _receipt.is_empty():
			_close()
			if _parcel.id in ["link","reward"]:
				_finish("")
			else:
				_verify()
			return

func _serve(peer: StreamPeerTCP, line: String, headers: Dictionary, body: String) -> void:
	var kind := "text/plain"
	var content := "Not found"
	var status := "404 Not Found"
	if headers.get("host") == _host:
		if line == "GET " + _path + " HTTP/1.1":
			status = "200 OK"
			kind = "text/html"
			content = FileAccess.get_file_as_string("res://platform/claim.html")
			var message: bool = _parcel.id in ["link","reward"]
			var title := "Link wallet" if _parcel.id=="link" else ("Trading Post" if message else Territories.title(_parcel.id))
			var caption := str(_parcel.get("area",0))+" m²"
			if message: caption = "Restore deeds" if _parcel.id=="link" else str(_parcel.partner).capitalize()+" receipt"
			var details := "Sign one message. No funds move." if message else "The island co-signs your non-transferable deed. Choose Devnet in Phantom or Solflare. Rent and fees use test SOL."
			content = content.replace("{{title}}",title).replace("{{net}}","SIGN MESSAGE" if message else "SOLANA DEVNET")
			content = content.replace("{{caption}}",caption.xml_escape()).replace("{{details}}",details)
			content = content.replace("{{parcel}}", JSON.stringify(_parcel).replace("<","\\u003c")).replace("{{path}}", _path)
		elif line == "GET " + _path + "/claim.js HTTP/1.1":
			status = "200 OK"
			kind = "application/javascript"
			content = FileAccess.get_file_as_string("res://platform/claim.js")
		elif line == "POST " + _path + "/complete HTTP/1.1" and headers.get("origin") == "http://" + _host and headers.get("content-type") == "application/json":
			var record: Variant = JSON.parse_string(body)
			if record is Dictionary and _accept(record):
				status = "200 OK"
				content = "Checking finalized accounts"
	var policy := "default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; connect-src 'self' https://bearicado.termbook.xyz https://api.devnet.solana.com wss://api.devnet.solana.com; frame-ancestors 'none'; base-uri 'none'"
	var response := "HTTP/1.1 %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nContent-Security-Policy: %s\r\nConnection: close\r\n\r\n" % [status, kind, content.to_utf8_buffer().size(), policy]
	peer.put_data((response + content).to_utf8_buffer())
	peer.disconnect_from_host()

static func _base58(raw: PackedByteArray) -> String:
	var digits: Array[int] = []
	var zeros := 0
	for byte in raw:
		if byte == 0 and digits.is_empty():
			zeros += 1
		var carry: int = byte
		for index in digits.size():
			carry += digits[index] * 256
			digits[index] = carry % 58
			carry = carry / 58
		while carry > 0:
			digits.append(carry % 58)
			carry = carry / 58
	var value := "1".repeat(zeros)
	digits.reverse()
	for digit in digits:
		value += ALPHABET[digit]
	return value

func _accept(record: Dictionary) -> bool:
	if _parcel.id in ["link","reward"]:
		if str(record.get("challengeId","")).length()!=36 or str(record.get("signature","")).length()!=88: return false
		if _parcel.owner!="" and record.get("playerId")!=_parcel.owner: return false
		_receipt = {"challengeId":record.challengeId,"signature":record.signature}
		return true
	var key := str(record.get("owner", ""))
	if key.length() != 64 or not key.is_valid_hex_number(false):
		return false
	var owner := _base58(key.hex_decode())
	if not _parcel.owner.is_empty() and owner != _parcel.owner:
		return false
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(("bearicado-v2-" + str(_parcel.id) + ":").to_utf8_buffer())
	digest.update(key.hex_decode())
	var seed := digest.finish().hex_encode().left(32)
	digest.start(HashingContext.HASH_SHA256)
	digest.update(ISSUER_HEX.hex_decode())
	digest.update(seed.to_ascii_buffer())
	# Raw Token-2022 program bytes in the system program’s create-with-seed hash.
	digest.update("06ddf6e1ee758fde18425dbce46ccddab61afc4d83b90d27febdf928d8a18bfc".hex_decode())
	var mint := _base58(digest.finish())
	var account := str(record.get("account", ""))
	var expected := Marshalls.base64_to_raw(str(_parcel.plan.account))
	if record.get("mint") != mint or expected.size() != 32 or account != _base58(expected):
		return false
	_receipt = {"owner": owner, "mint": mint, "account": account}
	return true

func _verify() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 16
	_http.body_size_limit = 32768
	add_child(_http)
	_http.request_completed.connect(_checked)
	var request := {"jsonrpc": "2.0", "id": 1, "method": "getMultipleAccounts",
		"params": [[_receipt.mint, _receipt.account], {"encoding": "jsonParsed", "commitment": "finalized"}]}
	if _http.request(RPC, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(request)) != OK:
		_finish("Devnet unavailable. Reopen the claim to recover it.")

func _checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var reply: Variant = JSON.parse_string(body.get_string_from_utf8())
		if reply is Dictionary and reply.get("result") is Dictionary and _valid_accounts(reply.result.get("value", [])):
			_finish("")
			return
	_finish("Could not confirm the deed. Reopen the claim to check again.")

func _valid_accounts(accounts: Array) -> bool:
	if accounts.size() != 2:
		return false
	for record in accounts:
		if not record is Dictionary or record.get("owner") != TOKEN_PROGRAM:
			return false
	var mint: Dictionary = accounts[0].get("data", {}).get("parsed", {}).get("info", {})
	var token: Dictionary = accounts[1].get("data", {}).get("parsed", {}).get("info", {})
	if mint.get("supply") != "1" or mint.get("decimals") != 0 or mint.get("mintAuthority") != null or mint.get("freezeAuthority") != null:
		return false
	if token.get("owner") != _receipt.owner or token.get("mint") != _receipt.mint or token.get("tokenAmount", {}).get("amount") != "1":
		return false
	var fixed := false
	var named := false
	for extension in mint.get("extensions", []):
		if extension.extension == "nonTransferable":
			fixed = true
		if extension.extension == "tokenMetadata":
			var meta: Dictionary = extension.state
			var nameplate := "Bearicado · %s · %d m²" % [_parcel.name, _parcel.area]
			named = meta.name == nameplate and meta.mint == _receipt.mint and meta.updateAuthority == null
	return fixed and named
