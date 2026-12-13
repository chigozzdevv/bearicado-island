extends AcceptDialog
## An optional, transient receipt reader. Nothing is saved to the voyage log.
const Receipt := preload("res://story/provisions/receipt.gd")
var address := LineEdit.new()
var detail := Label.new()
var lookup: Button
var _provider := ""
var _request: HTTPRequest
var _signature := ""

func _ready() -> void:
	title = "Public swap receipt"
	exclusive = true
	transient = true
	dialog_close_on_escape = true
	theme = Theme.new()
	var body := SystemFont.new()
	body.font_names = PackedStringArray(["Avenir Next","Roboto","sans-serif"])
	body.font_weight = 580
	theme.default_font = body
	theme.set_stylebox("panel","AcceptDialog",_panel(Color("#162630"),16))
	theme.set_stylebox("normal","Button",_panel(Color("#304750"),9))
	theme.set_stylebox("hover","Button",_panel(Color("#466069"),9))
	theme.set_stylebox("normal","LineEdit",_panel(Color("#0a1821"),9))
	get_ok_button().text = "Return to freight"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	add_child(column)
	var label := Label.new()
	label.text = "Public transaction link from Solscan or Solana Explorer"
	column.add_child(label)
	address.placeholder_text = "https://explorer.solana.com/tx/…"
	address.max_length = 160
	address.select_all_on_focus = true
	address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	column.add_child(address)
	lookup = Button.new()
	lookup.text = "Look up on Solana mainnet"
	column.add_child(lookup)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(425,52)
	detail.add_theme_color_override("font_color",Color("#e2cfab"))
	column.add_child(detail)
	address.text_submitted.connect(func(_value: String): _lookup())
	lookup.pressed.connect(_lookup)
	visibility_changed.connect(_visibility_changed)

func _panel(color: Color, inset: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	for side: Side in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		box.set_content_margin(side,inset)
	return box

func open(provider: String) -> void:
	_provider = provider
	address.clear()
	detail.text = "View a finalized %s SOL → USDC swap. Anyone can look up a public receipt. Island credit stays in the freight book." % provider
	var viewport_size := get_parent().get_viewport().get_visible_rect().size
	popup_centered(Vector2i(mini(510,int(viewport_size.x)-20),220))
	address.grab_focus()

func _visibility_changed() -> void:
	if not visible: _clear()

func _clear() -> void:
	if is_instance_valid(_request):
		_request.cancel_request()
		_request.queue_free()
		_request = null
	_signature = ""
	address.clear()
	lookup.disabled = false

func _lookup() -> void:
	if is_instance_valid(_request): return
	_signature = Receipt.signature_from_link(address.text)
	if _signature.is_empty():
		detail.text = "Paste the full mainnet transaction link from Solscan or Solana Explorer."
		return
	_request = HTTPRequest.new()
	_request.timeout = 9.0
	_request.max_redirects = 0
	_request.body_size_limit = 512*1024
	add_child(_request)
	_request.request_completed.connect(_read,CONNECT_ONE_SHOT)
	var body := {"jsonrpc":"2.0","id":1,"method":"getTransaction","params":[_signature,
		{"encoding":"jsonParsed","commitment":"finalized","maxSupportedTransactionVersion":1}]}
	lookup.disabled = true
	detail.text = "Reading finalized mainnet receipt…"
	if _request.request(Receipt.RPC,PackedStringArray(["Content-Type: application/json"]),HTTPClient.METHOD_POST,JSON.stringify(body))!=OK:
		_read(-1,0,PackedStringArray(),PackedByteArray())

func _read(result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
	if not is_instance_valid(_request): return
	_request.queue_free()
	_request = null
	lookup.disabled = false
	if code!=200 or result!=HTTPRequest.RESULT_SUCCESS:
		detail.text = "Mainnet lookup unavailable. Try again later."
		return
	var response: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not response is Dictionary or response.has("error"):
		detail.text = "The public node could not look up this receipt."
		return
	if not response.get("result") is Dictionary:
		detail.text = "No finalized transaction found in this node's history."
		return
	var proof := Receipt.verify(response.result,_signature,_provider)
	if proof.is_empty():
		detail.text = "Could not verify a supported, successful %s SOL → USDC swap for one signer." % _provider
		return
	detail.text = "%s • Finalized in slot %d\n%s SOL → %s USDC · public receipt" % [
		_provider,proof.slot,_units(proof.lamports,9),_units(proof.micros,6)]

static func _units(quantity: int, places: int) -> String:
	var digits := str(quantity).pad_zeros(places+1)
	var whole := digits.left(digits.length()-places)
	var fraction := digits.right(places).rstrip("0")
	return whole if fraction.is_empty() else whole+"."+fraction
