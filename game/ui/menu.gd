extends CanvasLayer

signal patrol_requested
signal start_requested
signal abandon_requested
signal resume_requested
signal preferences_changed
signal live_requested
signal post_chosen(post: String)
signal crew_adjusted(role: String, amount: int)
signal watch_chosen(action: String)
signal territories_requested
signal market_receipt(partner: String, receipt: String)

signal page_changed(page_name: String)
var _shade := ColorRect.new()
var _veil := ShaderMaterial.new()
var _ticker: Label
var _price_tick := preload("res://ui/price_tick.gd").new()
var _loading_label: Label
const Profile := preload("res://outpost/profile.gd")
const Graphics := preload("res://outpost/graphics.gd")
const Campaign := preload("res://story/campaign.gd")
const VillageMap := preload("res://ui/menu/village_map.gd")
const Showcase := preload("res://ui/menu/showcase.gd")
const Glyph := preload("res://ui/menu/glyph.gd")
const BACKDROP := preload("res://assets/menu/watch.jpg")
const LOADING := preload("res://assets/menu/loading.png")
const FORGE := preload("res://assets/menu/forge.jpg")
const GRADE := preload("res://ui/menu/backdrop.gdshader")
const PAPER := Color("#f1f3e9")
const MIST := Color("#b8c9ca")
const GOLD := Color("#f1ba70")
const INK := Color("#102029")
const SURFACE := Color("#13252deb")
const RULE := Color("#5a6c70")

var page := "loading"
var paused_watch := false
var from_yard := false
var _root: Control
var _page: Control
var _column: VBoxContainer
var _preview: SubViewportContainer
var _village_map: Control
var _route_info := false
var _selected := "steel"
var _focus: Button
var _scenery: TextureRect
var _grade: ShaderMaterial
var _bar: ProgressBar
var _body_font := SystemFont.new()
var _poster_font := SystemFont.new()
var _island_font := FontVariation.new()
var _live: Dictionary = {}
var _notice := ""
var _market_partner := "jupiter"
var _market_input := ""
var journal := {}
var radio_page := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_body_font.font_names = PackedStringArray(["Barlow", "Avenir Next", "Roboto", "sans-serif"])
	_body_font.font_weight = 600
	_poster_font.font_names = PackedStringArray(["DIN Condensed", "Barlow Condensed", "Roboto Condensed", "sans-serif"])
	_poster_font.font_weight = 800
	_island_font.base_font = _body_font
	_island_font.spacing_glyph = 7
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_scenery = TextureRect.new()
	_scenery.texture = BACKDROP
	_scenery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade = ShaderMaterial.new()
	_grade.shader = GRADE
	_scenery.material = _grade
	_root.add_child(_scenery)
	_scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.shader = preload("res://ui/menu/shade.gdshader")
	_shade.material = _veil
	_root.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.resized.connect(_layout)
	show_page("loading")


func show_page(next: String) -> void:
	if page != next: _route_info = false
	page = next
	if is_instance_valid(_page):
		_page.hide()
		_page.queue_free()
	_page = Control.new()
	_root.add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 11)
	_page.add_child(_column)
	_focus = null
	_preview = null
	_village_map = null
	_bar = null
	_scenery.texture = LOADING if page == "loading" else (FORGE if page in ["shop","market"] else BACKDROP)
	_scenery.visible = page in ["loading","shop","market","error"]
	_grade.set_shader_parameter("veil", 0.06 if page=="loading" else 1.2)
	_shade.visible = not _scenery.visible
	_veil.set_shader_parameter("edge", 0.59 if page == "village" else 0.73)
	_veil.set_shader_parameter("veil", 0.0 if page in ["home","village"] else 0.35)
	if is_instance_valid(_ticker): _price_tick.clear(_ticker)
	_ticker = null
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match page:
		"loading", "home", "pause":
			_front()
		"shop": _shop()
		"settings": _settings()
		"credits": _credits()
		"live": _live_page()
		"village": _village_page()
		"about": _about()
		"standings": _standings_page()
		"market": _market_page()
		"crew": _crew_page()
		"journal": _journal()
		"restart", "leave": _confirm()
		"error":
			_heading("Island unavailable")
			_column.add_child(_label("The village could not be loaded.", 18))
			_nav("Try again", "again", func(): get_tree().reload_current_scene(), true)
	page_changed.emit(page)
	_layout()
	if _focus != null:
		_focus.grab_focus()


func _layout() -> void:
	if not is_instance_valid(_column) or not is_inside_tree():
		return
	var area := _root.size
	var dims := _column.get_combined_minimum_size()
	var top := maxf(18.0, (area.y - dims.y) * (0.48 if page in ["home", "loading"] else 0.50))
	var width := minf(area.x - 60.0, 514.0 if page in ["about", "shop", "settings", "credits", "live","journal","village","crew","standings","market"] else 344.0)
	_column.position = Vector2(clampf(area.x * 0.071, 30.0, 118.0), top)
	_column.size = Vector2(width, dims.y)
	if is_instance_valid(_preview):
		var left := maxf(_column.position.x + width + 10, area.x * 0.53)
		_preview.position = Vector2(left, area.y * 0.11)
		_preview.size = Vector2(maxf(1, area.x - left - 40), area.y * 0.77)
	if is_instance_valid(_village_map):
		_column.size.x = minf(width, maxf(290,area.x*0.275))
	if page == "home" and is_instance_valid(_ticker):
		_ticker.position = Vector2(area.x - _ticker.get_combined_minimum_size().x - 32, 26)


func _front() -> void:
	var mast := VBoxContainer.new()
	mast.add_theme_constant_override("separation", -18)
	_column.add_child(mast)
	var crest := Glyph.new()
	crest.symbol = "crest"
	crest.ink = GOLD
	crest.custom_minimum_size = Vector2(46, 48)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(crest)
	_column.move_child(crest, 0)
	var title := _label("BEARICADO", 98 if page in ["home","loading"] else 68)
	title.add_theme_font_override("font", _poster_font)
	mast.add_child(title)
	var island := _label("ISLAND", 24, GOLD)
	island.add_theme_font_override("font", _island_font)
	mast.add_child(island)
	_gap(13)
	if page == "loading":
		_loading_label = _label("Loading island", 16, MIST)
		_column.add_child(_loading_label)
		_bar = ProgressBar.new()
		_bar.custom_minimum_size.y = 4
		_bar.show_percentage = false
		_bar.add_theme_stylebox_override("background", _box(Color("#466068")))
		_bar.add_theme_stylebox_override("fill", _box(GOLD))
		_column.add_child(_bar)
		return
	if page == "home":
		if _live.get("daily_menu", false):
			var continuing: bool = int(_live.get("winter_night",1)) > 1 or _live.get("in_progress",false)
			var home_action := ("Continue" if continuing else "Play") if _live.get("winter_ready",true) else ("Next season" if int(_live.get("villagers",1))>0 else "Rebuild")
			if _live.get("blocked","")!="":
				home_action = "Restore island" if _live.get("restore",false) else "Claim territory"
			_nav(home_action,"play",_continue_story,true)
			if not str(_live.get("dispatch","")).is_empty():
				var event := _label_button(str(_live.dispatch),func(): watch_chosen.emit("weather"))
				event.add_theme_color_override("font_color",GOLD)
				_column.add_child(event)
			_gap(4)
			for item: String in ["About","Settings","Credits"]:
				var link := _label_button(item, show_page.bind(item.to_lower()))
				link.add_theme_font_size_override("font_size",20 if item!="Credits" else 16)
				link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				link.custom_minimum_size = Vector2(129,36)
				link.alignment = HORIZONTAL_ALIGNMENT_LEFT
				_column.add_child(link)
			_ticker = _label(str(_live.get("price_text","")), 16, PAPER)
			_ticker.add_theme_constant_override("outline_size",4)
			_ticker.add_theme_color_override("font_outline_color",Color("#061823aa"))
			if "CoinGecko" in _ticker.text:
				_ticker.mouse_filter = Control.MOUSE_FILTER_STOP
				_ticker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				_ticker.tooltip_text = "Data provided by CoinGecko"
				_ticker.gui_input.connect(func(event: InputEvent):
					if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
						_ticker.accept_event()
						_data_source())
			_page.add_child(_ticker)
			_price_tick.show_tick(_ticker,_live.get("price_tick",{}))
			return
		else:
			_nav("Start game", "play", func(): start_requested.emit(), true)
			if not _live.get("detail", "").is_empty():
				_nav(str(_live.get("title", "Live event")), "live", func(): show_page("live"))
			_nav("Shop", "shop", func(): _open_shop())
	else:
		_nav("Resume", "play", func(): resume_requested.emit(), true)
		if _live.get("daily_menu",false):
			if _live.get("yard",false): _nav("Trading Post","shop",_open_shop)
			_nav("Island map","map",func():
				show_page("village")
				territories_requested.emit())
		else:
			_nav("Shop", "shop", func(): _open_shop())
		if not journal.is_empty(): _nav("Field journal", "live", func(): show_page("journal"))
	_nav("Settings", "settings", func(): show_page("settings"))
	if page == "pause":
		_nav("Restart", "again", func(): show_page("restart"))
		_nav("Main menu", "home", func(): show_page("leave"))
	else:
		var credits := _label_button("Credits", func(): show_page("credits"))
		credits.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_column.add_child(credits)


func _continue_story() -> void:
	watch_chosen.emit("play")


func _data_source() -> void:
	OS.shell_open("https://www.coingecko.com/en/coins/solana")


func _about() -> void:
	_heading("Bearicado Island")
	for line: String in [
		"Protect twelve villagers. Each season lasts fourteen nights.",
		"Falling SOL drains SOLdium from the river. Bears cross the ice. A rebound opens expeditions.",
		"Claim land on Devnet. Supply runs restore SOLdium and keep bears off the ice."
	]:
		var text := _label(line,19)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = minf(_root.size.x-100,460)
		_column.add_child(text)
	_gap(6)
	_column.add_child(_label_button("Data provided by CoinGecko",_data_source))

func progress(value: float) -> void:
	if is_instance_valid(_bar) and roundi(_bar.value) != roundi(value*100):
		_bar.value = value * 100.0
		_loading_label.text = "Loading island   %d%%" % roundi(value*100)


func enter_home() -> void:
	from_yard = false
	paused_watch = false
	journal = {}
	show_page("home")

func _journal() -> void:
	_heading(str(journal.get("title","Field journal")))
	_column.add_child(_label(str(journal.get("objective","")),19,GOLD))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",12)
	_column.add_child(tabs)
	for tab: String in ["Evidence","Radio"]:
		var button := _label_button(tab,func():
			radio_page = tab == "Radio"
			show_page("journal"))
		tabs.add_child(button)
		button.disabled = (tab == "Radio") == radio_page
	var contents: Variant = journal.get("lines",[]) if radio_page else journal.get("notes",[])
	if not radio_page and contents.is_empty(): contents = ["No evidence collected yet."]
	if not radio_page and journal.get("carbon",false) and _root.size.x >= 900:
		var paper := TextureRect.new()
		paper.texture = preload("res://assets/signal/carbon.jpg")
		paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_page.add_child(paper)
		paper.anchor_left = 0.56
		paper.anchor_right = 0.96
		paper.anchor_top = 0.17
		paper.anchor_bottom = 0.83
	for line: String in contents:
		var text := _label(line,16)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_column.add_child(text)


func enter_pause() -> void:
	from_yard = false
	radio_page = journal.get("notes",[]).is_empty()
	paused_watch = true
	show_page("pause")


func _back() -> void:
	if _live.get("waiting",false): return
	if _live.get("wallet_open", false):
		watch_chosen.emit("cancel_wallet")
		return
	if page == "market":
		show_page("shop")
	elif from_yard and page in ["crew","shop"]:
		from_yard = false
		resume_requested.emit()
	elif page == "standings":
		show_page("village")
	else:
		show_page("pause" if paused_watch else "home")


func _heading(value: String) -> void:
	var back := _label_button("‹  Back", _back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(back)
	var title := _label(value, 53)
	title.add_theme_font_override("font", _poster_font)
	_column.add_child(title)


func _open_shop() -> void:
	_selected = Profile.finish()
	_notice = ""
	show_page("shop")


func _shop() -> void:
	_heading("Trading Post")
	_column.add_child(_label("%d timber" % Profile.timber(), 18, GOLD))
	_gap(2)
	var selected_action := ""
	var available := false
	for item in Profile.FINISHES:
		var id := str(item.id)
		var equipped := Profile.finish() == id
		var unlocked := Profile.owned(id)
		var action := "Equipped" if equipped else ("Owned" if unlocked else "%d timber" % item.cost)
		if id in _live.get("abilities",[]): action = ("Faster repairs" if id=="ember" else "First hit shield")+"  ·  "+action
		var button := _shop_row(item.title, action, item.color, _select_item.bind(id))
		button.accessibility_name = "%s blade" % item.title
		if id == _selected:
			button.add_theme_stylebox_override("normal", _box(SURFACE, GOLD, 2))
			selected_action = "Equipped" if equipped else ("Equip" if unlocked else "Buy and equip")
			available = not equipped and (unlocked or Profile.timber() >= int(item.cost))
	var reinforced := bool(Profile.data().get_value("outpost", "gate_reinforced", false))
	var gate := _shop_row("Gate brace", "Installed" if reinforced else "6 timber", Color("#a9805e"), _select_item.bind("brace"))
	var kit_id := str(_live.get("kit_id",""))
	var stocked := kit_id!="" and Profile.stocked(kit_id)
	var kit: Button
	if kit_id!="":
		kit = _shop_row("Both fronts  +20 HP", "Ready tonight" if stocked else "%d timber" % Profile.KIT_PRICE, Color("#8ad6bf"),_select_item.bind("kit"))
	if _selected == "kit" and kit:
		kit.add_theme_stylebox_override("normal",_box(SURFACE,GOLD,2))
		available = not stocked and Profile.timber()>=Profile.KIT_PRICE
		selected_action = "Ready tonight" if stocked else ("Reinforce for tonight" if available else "Need %d more timber" % (Profile.KIT_PRICE-Profile.timber()))
	elif _selected == "brace":
		gate.add_theme_stylebox_override("normal", _box(SURFACE, GOLD, 2))
		selected_action = "Installed" if reinforced else "Reinforce gate"
		available = not reinforced and Profile.timber() >= 6
	else:
		_preview = Showcase.new()
		_page.add_child(_preview)
		_preview.call("display", _selected)
	if not available and selected_action in ["Buy and equip", "Reinforce gate"]:
		var cost := 6
		for item in Profile.FINISHES:
			if item.id == _selected:
				cost = int(item.cost)
		selected_action = "Need %d more timber" % (cost - Profile.timber())
	if available:
		_nav(selected_action,"shop",_buy.bind(_selected),true)
	elif selected_action.begins_with("Need "):
		_column.add_child(_label(selected_action,16,MIST))
	if _live.get("shared_available", false) and (_live.get("yard",false) or not paused_watch):
		_nav("DeFi rewards", "live", func():
			_market_input=""
			_market_partner="marinade" if _selected=="frost" else "jupiter"
			show_page("market"), not available)
	if not _notice.is_empty():
		_column.add_child(_label(_notice, 16, GOLD))


func _select_item(id: String) -> void:
	_selected = id
	_notice = ""
	show_page("shop")


func _buy(id: String) -> void:
	var err: Error
	match id:
		"kit": err = Profile.stock(str(_live.get("kit_id","")))
		"brace": err = Profile.reinforce()
		_: err = Profile.equip(id)
	if err == OK:
		_notice = ""
		preferences_changed.emit()
	else:
		_notice = "More timber needed." if err == ERR_UNAVAILABLE else "Could not save your purchase."
	show_page("shop")


func _shop_row(title: String, action: String, tint: Color, callback: Callable) -> Button:
	var button := _button(title, callback, false)
	button.custom_minimum_size.y = 52
	button.set_meta("item", title)
	_column.add_child(button)
	var line := HBoxContainer.new()
	button.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 15
	line.offset_right = -17
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 13)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var swatch := ColorRect.new()
	swatch.color = tint
	swatch.custom_minimum_size = Vector2(7,26)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(swatch)
	var name_label := _label(title, 19)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	line.add_child(_label(action, 17, GOLD))
	return button


func _graphics() -> void:
	_column.add_child(_label("Graphics",19))
	var row := HBoxContainer.new()
	row.name = "Graphics"
	row.add_theme_constant_override("separation",6)
	_column.add_child(row)
	var group := ButtonGroup.new()
	for i in Graphics.MODES.size():
		var title: String = Graphics.MODES[i]
		var option := _button(title,_set_graphics.bind(i),false)
		option.text = title
		option.button_group = group
		option.toggle_mode = true
		option.button_pressed = Graphics.selected()==i
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size.y = 48
		option.add_theme_stylebox_override("pressed",_box(GOLD))
		option.add_theme_stylebox_override("hover_pressed",_box(GOLD))
		option.add_theme_color_override("font_pressed_color",INK)
		option.add_theme_color_override("font_hover_pressed_color",INK)
		option.add_theme_font_override("font",_body_font)
		option.add_theme_font_size_override("font_size",18)
		row.add_child(option)


func _set_graphics(mode: int) -> void:
	if mode == Graphics.selected(): return
	Profile.data().set_value("graphics","mode",mode)
	Profile.persist()
	preferences_changed.emit()


func _settings() -> void:
	_heading("Settings")
	_graphics()
	_slider("Look sensitivity", "controls", "sensitivity", 0.4, 2.0, Profile.sensitivity(), 0.05)
	_slider("Master volume", "audio", "volume", 0.0, 1.0, Profile.volume(), 0.05)
	_gap(4)
	if _live.get("mobile_wallet",false):
		var enabled := bool(_live.get("alerts",false))
		_nav("Island alerts    " + ("On" if enabled else "Off"),"live",func(): watch_chosen.emit("alerts"))
	if _live.get("wallet_available",false):
		var suffix := str(_live.get("linked",""))
		var title := "Link wallet" if suffix == "" else ("Seeker   " if _live.get("seeker",false) else "Wallet   ") + "…" + suffix
		_nav(title,"crest",func(): watch_chosen.emit("link")).disabled = bool(_live.get("waiting",false))
		_wallet_note()
		_gap(4)
	var touch := OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	if touch:
		var guide := _label("Left stick to move     ·     Swipe right side to look", 16, MIST)
		_column.add_child(guide)
		return
	var actions := ["Move", "Look", "Attack", "Aurora", "Interact", "Pause", "Reload", "Switch"]
	var keys := ["WASD / stick", "Right-drag", "Click / F", "Q", "E", "Esc", "R", "X"]
	actions.append_array(["Sprint", "Mouse look", "Find supplies"])
	keys.append_array(["Shift", "Tab", "C"])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 5)
	_column.add_child(grid)
	for index in actions.size():
		grid.add_child(_label(actions[index], 15, MIST))
		grid.add_child(_label(keys[index], 15))


func _slider(title: String, section: String, property: String, minimum: float, maximum: float, current: float, step: float) -> void:
	var row := HBoxContainer.new()
	_column.add_child(row)
	var label := _label(title, 19)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := _label("%d%%" % roundi(current * 100), 18, GOLD)
	row.add_child(value)
	var slider := HSlider.new()
	slider.name = property.capitalize()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = current
	slider.custom_minimum_size = Vector2(0,33)
	_column.add_child(slider)
	slider.value_changed.connect(func(v):
		value.text = "%d%%" % roundi(v * 100)
		Profile.data().set_value(section, property, v)
		Profile.apply_audio()
		preferences_changed.emit()
		Profile.persist()
	)


func _credits() -> void:
	_heading("Credits")
	var credits := RichTextLabel.new()
	credits.bbcode_enabled = true
	credits.fit_content = true
	credits.scroll_active = false
	credits.custom_minimum_size = Vector2(330, 180)
	credits.add_theme_font_override("normal_font", _body_font)
	credits.add_theme_font_size_override("normal_font_size", 17)
	credits.add_theme_color_override("default_color", PAPER)
	credits.text = "Character scan by Lee Perry-Smith / Infinite-Realities. Adapted geometry and textures. [url=https://github.com/mrdoob/three.js/tree/r178/examples/models/gltf/LeePerrySmith]Scan source[/url] · [url=https://creativecommons.org/licenses/by/3.0/]CC BY 3.0[/url]\n\nCrew faces and watchkeeper gloves use [url=https://static.makehumancommunity.org/about/license.html]MakeHuman CC0 geometry[/url].\n\nHuman movement adapted from the [url=https://mocap.cs.cmu.edu/]CMU Motion Capture Database[/url] · NSF EIA-0196217.\n\nGrizzly model by [url=https://mint.gg/free-3d-models/grizzly-bear]Mint[/url] · CC0. Rig and animation by Bearicado Island.\n\nWinter panorama and surface photographs by [url=https://polyhaven.com/a/lago_disola]Poly Haven contributors[/url] · [url=https://polyhaven.com/license]CC0[/url]."
	credits.meta_clicked.connect(func(uri: Variant): OS.shell_open(str(uri)))
	_column.add_child(credits)


func update_event(event: Dictionary) -> void:
	if event == _live:
		return
	# Don't rebuild the map or drop button focus for a background price tick.
	if page in ["village","crew","standings"] and event.has("price_tick"):
		_live.price_tick = event.price_tick
		_live.price_text = event.price_text
		if event == _live: return
	var changed: bool = str(event.get("detail","")).is_empty() != str(_live.get("detail","")).is_empty() or event.get("daily_menu", false) != _live.get("daily_menu", false) or event.get("notice", "") != _live.get("notice", "")
	changed = changed or event.get("blocked","")!=_live.get("blocked","") or event.get("dispatch","") != _live.get("dispatch","")
	var price: String = event.get("price_text","")
	if page=="home" and not changed and is_instance_valid(_ticker) and price!=_ticker.text:
		if ("CoinGecko" in price)==("CoinGecko" in _ticker.text):
			_ticker.text = price
			_ticker.reset_size()
			_layout()
		else:
			changed = true
	if page=="home" and not changed and is_instance_valid(_ticker):
		_price_tick.show_tick(_ticker,event.get("price_tick",{}))
	var refresh_settings := false
	for field in ["alerts","mobile_wallet","wallet_open","waiting","notice","linked","seeker","connected","abilities"]:
		if event.get(field) != _live.get(field): refresh_settings = true
	_live = event.duplicate(true)
	if visible and ((page in ["settings","market"] and refresh_settings) or page in ["live", "village", "crew", "standings"] or (page == "home" and changed)):
		show_page("home" if page == "live" and _live.get("detail", "").is_empty() else page)


func _live_page() -> void:
	_heading(str(_live.get("title", "Live event")))
	var detail := _label(_live.get("detail", ""), 20)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(detail)
	var action: String = _live.get("action", "")
	if action.contains("Seal") or bool(_live.get("waiting", false)):
		for post in ["gate", "river"]:
			var chosen: bool = _live.get("post", "gate") == post
			var button := _shop_row("South gate" if post == "gate" else "Frozen river", "Assigned" if chosen else "Assign", GOLD, func(): post_chosen.emit(post))
			button.disabled = chosen or bool(_live.get("waiting", false))
	if not action.is_empty():
		var confirm := _nav(action, "live", func(): live_requested.emit(), true)
		confirm.disabled = bool(_live.get("waiting", false))


func _crew_rows(plan: Dictionary, pending: bool) -> void:
	var remaining := int(_live.get("remaining", 0))
	_column.add_child(_label("%d unassigned" % remaining if remaining else "6 / 6", 15, GOLD))
	var roles := {"gateCrew": "Gate   +25 HP", "riverCrew": "River   +1 trap", "runners": "Supplies   +10 timber"}
	for role: String in roles:
		var row := HBoxContainer.new()
		var caption := _label(roles[role], 16)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var count := _label(str(plan.get(role, 0)), 20, GOLD)
		count.custom_minimum_size.x = 34
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(_crew_button("−", "Remove " + role, role, -1, int(plan.get(role, 0)) == 0 or pending))
		row.add_child(count)
		row.add_child(_crew_button("+", "Assign " + role, role, 1, remaining == 0 or pending))
		_column.add_child(row)


func _crew_button(symbol: String, description: String, role: String, amount: int, blocked: bool) -> Button:
	var button := _button(description, func(): crew_adjusted.emit(role, amount), false)
	button.text = symbol
	button.custom_minimum_size = Vector2(44, 36)
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", PAPER)
	button.disabled = blocked
	return button


func _village_page() -> void:
	var id := str(_live.get("selected","river"))
	var river := id == "river"
	var earned := bool(_live.get("practice_claim",false))
	var held := bool(_live.get("practice_owned",false))
	var busy := bool(_live.get("waiting",false)) or bool(_live.get("expedition_pending",false))
	var season := int(_live.get("season",1))
	_village_map = VillageMap.new()
	_village_map.selected = id
	_village_map.season = season
	_village_map.holdings = _live.get("local_land", []) + _live.get("signed_land", [])
	_village_map.secured = _live.get("secured", [])
	_page.add_child(_village_map)
	_page.move_child(_village_map,0)
	if not _live.get("wallet_open",false) and not busy:
		_village_map.chosen.connect(func(choice: String): watch_chosen.emit("parcel/" + choice))
	# Treat the island as the screen. Keep navigation at its edge and the
	# selected place beside it. Details are available on demand.
	var back := _label_button("",_back)
	back.accessibility_name = "Back" if paused_watch else "Main menu"
	back.tooltip_text = back.accessibility_name
	_page.add_child(back)
	back.position = Vector2(26,24)
	back.size = Vector2(48,48)
	var arrow := Glyph.new()
	arrow.symbol = "back" if paused_watch else "home"
	arrow.ink = PAPER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(arrow)
	arrow.position = Vector2(12,12)
	arrow.size = Vector2(24,24)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",10)
	_column.add_child(heading)
	var title := _label(str(_live.get("parcel_title","East Bank" if river else "Pine Ridge")),44)
	title.add_theme_font_override("font",_poster_font)
	heading.add_child(title)
	var claimed := held or bool(_live.get("landing",false))
	var known := earned or claimed
	var hint := str(_live.get("parcel_hint",""))
	var closed: bool = held and preload("res://world/territories.gd").side(id) in _live.get("routes",[])
	var region := "Supply cut" if closed else ("Held" if held else ("Cleared" if earned else "Season %d" % season))
	if earned and _live.get("restore",false) and id==_live.get("blocked",""): region = "Restore deed"
	_column.add_child(_label(region+"   ·   %d m²" % int(_live.get("parcel_area",0)),17,GOLD))
	if closed: hint = "Hold the %s through dawn." % preload("res://world/territories.gd").side(id)
	if known:
		var info := _label_button("",_toggle_route_info)
		info.accessibility_name = "Territory details"
		info.tooltip_text = hint
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.custom_minimum_size = Vector2(40,44)
		heading.add_child(info)
		var symbol := Glyph.new()
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		symbol.symbol = "info"
		symbol.ink = GOLD if _route_info else MIST
		info.add_child(symbol)
		symbol.position = Vector2(7,11)
		symbol.size = Vector2(24,24)
	if closed or _route_info or not known:
		var benefit := _label(hint,16,MIST)
		benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		benefit.custom_minimum_size.x = clampf(_root.size.x*0.255,260,445)
		_column.add_child(benefit)
		if _route_info:
			_column.add_child(_label("%d m² held   ·   %d villagers" % [_live.get("secured_area",0), _live.get("villagers",12)],15,GOLD))
	_gap(2)
	if _live.get("wallet_open",false):
		_nav("Stop waiting","again",func(): watch_chosen.emit("cancel_wallet"))
		_footer_notice(false)
		return
	var blocked := str(_live.get("blocked",""))
	if earned and not held:
		if not _live.get("connected",false):
			_nav("Link wallet","crest",func():watch_chosen.emit("link"),true).disabled=busy
		elif _live.get("parent_signed",false):
			_nav("Claim territory","live",func():watch_chosen.emit("deed"),true).disabled=busy
		else:
			_nav("Claim "+str(_live.get("parent_title","East Bank")),"map",func():watch_chosen.emit("parcel/"+str(_live.parent_id)),true)
		if "Replay the route" in str(_live.get("notice","")) or "Missing watch" in str(_live.get("notice","")):
			_nav("Replay online","again",func():watch_chosen.emit("verify_route")).disabled=busy
		elif "test SOL" in str(_live.get("notice","")):
			_column.add_child(_label_button("Get Devnet test SOL  ↗",func():OS.shell_open("https://faucet.solana.com/")))
		else:
			_column.add_child(_label("Solana Devnet   ·   Test SOL",15,MIST))
	elif not busy:
		if paused_watch:
			_nav("Resume","play",func(): resume_requested.emit(),true)
		elif blocked!="":
			_nav("Return to claim","map",func():watch_chosen.emit("parcel/"+blocked),true)
		else:
			_nav("Continue" if _live.get("winter_ready",true) else "Next season","play",_continue_story,true)
	if held:
		_nav("View deed","live",func():watch_chosen.emit("proof")).disabled=busy
	if paused_watch and id in ["river","ridge"] and held and _live.get("yard",false) and not busy:
		_nav("Replay crossing" if river else "Replay Pine Ridge","again",func(): watch_chosen.emit("replay"))
	if _live.get("shared_available",false):
		_column.add_child(_label_button("Standings",func(): show_page("standings")))
	_footer_notice(busy)


func _toggle_route_info() -> void:
	_route_info = not _route_info
	show_page("village")


func _crew_page() -> void:
	_heading("Crew")
	var plan: Dictionary = _live.get("plan", {})
	var pending := bool(_live.get("waiting", false))
	_crew_rows(plan,pending)
	_footer_notice(pending)


func _standings_page() -> void:
	_heading("Standings")
	_column.add_child(_label("Your claims   %d m²" % int(_live.get("signed_area", 0)), 16, MIST))
	var entries: Array = _live.get("standings", [])
	if entries.is_empty():
		var status := str(_live.get("standings_state", ""))
		_column.add_child(_label("No claims yet." if status.is_empty() else "Standings are unavailable.", 16))
	var rank := 0
	var previous := -1
	for row in mini(entries.size(), 7):
		var claim: Dictionary = entries[row]
		var area := int(claim.get("area", 0))
		if area != previous:
			rank = row + 1
		previous = area
		_column.add_child(_label("%d    %s       %d m²" % [rank, claim.get("player", ""), area], 20))
	_nav("Refresh", "again", func(): territories_requested.emit())


func _market_page() -> void:
	_heading("DeFi rewards")
	var busy := bool(_live.get("waiting",false)) or bool(_live.get("wallet_open",false))
	for partner in ["jupiter","marinade"]:
		var is_swap: bool = partner=="jupiter"
		var title := "Jupiter" if is_swap else "Marinade"
		var choice := _shop_row(title, "Ember" if is_swap else "Frost", Color("#fca75a") if is_swap else Color("#92dce9"),func():
			if _market_partner!=partner: _market_input=""
			_market_partner=partner
			show_page("market"))
		choice.disabled = busy
		if partner==_market_partner: choice.add_theme_stylebox_override("normal",_box(SURFACE,GOLD,2))
	var swap := _market_partner=="jupiter"
	var id := "ember" if swap else "frost"
	var active: bool = id in _live.get("abilities",[])
	var provider := "Jupiter" if swap else "Marinade"
	var effect := "Repair in 40% less time" if swap else "Halve the first hit"
	var action := "Jupiter v6 swap" if swap else "Marinade liquid staking"
	_column.add_child(_label(action+"   ·   "+effect,17,GOLD))
	_preview = Showcase.new()
	_page.add_child(_preview)
	_preview.call("display",id)
	if active:
		_nav("Equipped" if Profile.finish()==id else "Equip "+id.capitalize(),"crest",func():
			if Profile.equip(id)==OK: preferences_changed.emit()
			show_page("market"),true).disabled=Profile.finish()==id
	else:
		var field := LineEdit.new()
		field.text = _market_input
		field.placeholder_text = "Paste mainnet transaction signature"
		field.max_length = 128
		field.custom_minimum_size.y = 48
		field.editable = not busy
		field.text_changed.connect(func(value:String): _market_input=value)
		_column.add_child(field)
		if _live.get("connected",false):
			_nav("Verify receipt","live",func():market_receipt.emit(_market_partner,_market_input.strip_edges().get_slice("?",0).get_file()),true).disabled = busy
		else:
			_nav("Link wallet","crest",func():watch_chosen.emit("link"),true).disabled=busy
		var url := "https://jup.ag/swap" if swap else "https://marinade.finance/"
		_column.add_child(_label_button("Open "+provider+"  ↗",func():OS.shell_open(url)))
	_wallet_note()


func _wallet_note() -> void:
	if _live.get("wallet_open",false):
		_nav("Stop waiting","again",func(): watch_chosen.emit("cancel_wallet"))
	_footer_notice(bool(_live.get("waiting",false)))


func _footer_notice(pending: bool) -> void:
	var notice := str(_live.get("notice", ""))
	if pending or not notice.is_empty():
		var note := _label("Check your wallet" if pending and notice.is_empty() else notice,16,GOLD)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = minf(300.0,_root.size.x*0.25)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_column.add_child(note)


func _confirm() -> void:
	_heading("Restart this section?" if page == "restart" else "Return to main menu?")
	_nav("Restart" if page == "restart" else "Main menu", "again" if page == "restart" else "home",
		func():
			if page == "restart":
				start_requested.emit()
			else:
				abandon_requested.emit(),
		true)


func _input(event: InputEvent) -> void:
	if not visible or page in ["home","loading","error"] or bool(_live.get("waiting", false)):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if page == "pause":
			resume_requested.emit()
		else:
			_back()


func _nav(title: String, symbol: String, callback: Callable, primary := false) -> Button:
	var button := _button(title, callback, primary)
	_column.add_child(button)
	var icon := Glyph.new()
	icon.symbol = symbol
	icon.ink = INK if primary else GOLD
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	icon.position = Vector2(17, -11)
	icon.offset_top = -11
	icon.offset_bottom = 11
	icon.offset_right = 39
	var wording := _label(title, 23 if primary else 19, INK if primary else PAPER)
	wording.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(wording)
	wording.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wording.offset_left = 54
	if primary and _focus == null:
		_focus = button
	return button


func _button(title: String, callback: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.name = title.replace(" ", "")
	button.accessibility_name = title
	button.custom_minimum_size.y = 58 if primary else 46
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	var base := GOLD if primary else SURFACE
	button.add_theme_stylebox_override("normal", _box(base, Color.TRANSPARENT if primary else RULE))
	button.add_theme_stylebox_override("hover", _box(base.lightened(0.15), GOLD))
	button.add_theme_stylebox_override("pressed", _box(base.darkened(0.12), GOLD))
	button.add_theme_stylebox_override("disabled", _box(SURFACE, RULE))
	var focus := _box(Color.TRANSPARENT, PAPER, 2)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	return button


func _label_button(title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = title
	button.flat = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _body_font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", MIST)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_focus_color", PAPER)
	button.pressed.connect(callback)
	return button


func _label(value: String, font_size: int, color := PAPER) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _body_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _box(color: Color, border := Color.TRANSPARENT, weight := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(weight if border.a > 0.0 else 0)
	box.set_corner_radius_all(3)
	return box


func _gap(height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(gap)
