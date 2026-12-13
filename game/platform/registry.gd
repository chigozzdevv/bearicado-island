extends Node
## Only data returned from the live Devnet verifier reaches the land economy.
const HOST := "https://bearicado.termbook.xyz"
var _reading := false

func request(path: String, payload := {}) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 18.0
	http.max_redirects = 0
	http.body_size_limit = 65536
	add_child(http)
	var read: bool = payload.is_empty()
	var started := http.request(HOST+path,["Content-Type: application/json"],
		HTTPClient.METHOD_GET if read else HTTPClient.METHOD_POST,"" if read else JSON.stringify(payload))
	var problem := {"error":"Island offline. Try again."}
	if started != OK:
		http.queue_free()
		return problem
	var reply: Array = await http.request_completed
	http.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS: return problem
	var body: PackedByteArray = reply[3]
	var json: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not json is Dictionary: return problem
	if reply[1]!=200:
		return {"error":str(json.get("error","Try again.")),"expired":reply[1]==401}
	json["success"] = true
	return json

func confirm(land, parcel: String) -> Dictionary:
	var token: String = land.session
	for attempt in 15:
		if attempt>0: await get_tree().create_timer(2.5).timeout
		if token=="" or token!=land.session: return {"error":"Link wallet again."}
		var result := await request("/island/sync",{"session":token})
		if result.has("error"): return result
		for item in result.get("claims",[]):
			if item.parcel==parcel:
				result["requested"] = parcel
				return result
	return {"error":"Awaiting Devnet. Relink to check."}

func ranking(land) -> void:
	if _reading: return
	_reading = true
	var reply := await request("/island/standings")
	land.council = reply.get("entries",[])
	land.standings_state = reply.get("error","")
	_reading = false
