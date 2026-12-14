extends CanvasLayer

signal attack_pressed
signal attack_released
signal power_pressed
signal reload_pressed
signal switch_pressed
signal action_released
signal action_pressed
signal face_objective
signal menu_pressed
signal retry_pressed
signal moved(stick: Vector2)
signal looked(amount: Vector2)
signal story_choice(index: int)
const Action := preload("res://ui/combat_button.gd")
const Aim := preload("res://ui/reticle.gd")
const Radar := preload("res://ui/radar.gd")
const Weather := preload("res://world/weather.gd")
const Pad := preload("res://ui/touch_controls.gd")
const INK := Color("#12202a")
const WHITE := Color("#efece0")
const FROST := Color("#83dbd0")
const GOLD := Color("#e6b778")
const THREAT := Color("#e69a76")
const MIST := Color("#c2d4d8")
const HAND := Rect2(-174,-200,114,114)
const RESERVE := Rect2(-266,-151,76,76)
const SWAP := Rect2(-266,-241,76,76)
const INTERACT := Rect2(-160,-304,86,86)
const GUIDE := Rect2(-165,-191,96,96)
const TOUCH_PRIMARY := Rect2(-207,-232,148,148)
const TOUCH_RESERVE := Rect2(-326,-170,102,102)
const TOUCH_SWAP := Rect2(-326,-287,102,102)
const TOUCH_USE := Rect2(-189,-358,112,112)
const TOUCH_GUIDE := Rect2(-196,-220,126,126)
var is_touch := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
var working := false
var _hands_busy := false
var _root := Control.new()
var _play := Control.new()
var _touch_pad := Pad.new()
var _aim := Aim.new()
var _radar := Radar.new()
var _radar_due := 0
var _sword: Action
var _power: Action
var _action: Action
var _compass: Action
var _pause: Action
var _reload: Action
var _switch: Action
var _ammo: Label
var note: Control
var _market: Label
var _price_tick := preload("res://ui/price_tick.gd").new()
var _change: Label
var _strip := preload("res://ui/watch_strip.gd").new()
var _health := Control.new()
var _waypoint := preload("res://ui/waypoint.gd").new()
var _route := preload("res://outpost/navigation.gd").new()
var _turn_at := Vector2.INF
var _guided := false
var _look_revision := 0
var _route_tick := -1
var _enemy_label: Label
var _wound := ColorRect.new()
var _wound_material := ShaderMaterial.new()
var _night := false
var _player_meter: ProgressBar
var _bear_meter: ProgressBar
var _player_number: Label
var _bear_number: Label
var _enemy: PanelContainer
var _direction: Label
var _condition: Label
var _radio := PanelContainer.new()
var _speaker: Label
var _message: Label
var _radio_time := 0.0
var _next_transmission := PackedStringArray()
var _chapter_card: Label
var _chapter_time := 0.0
var _choices := VBoxContainer.new()
var _options := PackedStringArray()
var _verb: Label
var _exploring := false
var dialogue := preload("res://story/dialogue.gd").new()
var _results := ColorRect.new()
var _replay: Button
var _chapter_stamp: Label
var _outcome: Label
var _score: Label
var _font := SystemFont.new()
var _display := SystemFont.new()

func _ready() -> void:
	layer = 3
	_font.font_names = PackedStringArray(["Avenir Next", "Roboto", "Arial"])
	_font.font_weight = 680
	_display.font_names = PackedStringArray(["Georgia","Noto Serif","serif"])
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_play)
	_play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play.add_child(_touch_pad)
	_touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_pad.key_hints = not is_touch
	_touch_pad.icon_font = _font
	_touch_pad.moved.connect(func(v: Vector2): moved.emit(v))
	_touch_pad.looked.connect(func(v: Vector2): looked.emit(v))
	_play.add_child(_aim)
	_aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_vitals()
	_build_radio()
	_market = _readout(19, WHITE, Vector2(1,0), Rect2(-337,10,255,29), HORIZONTAL_ALIGNMENT_RIGHT)
	_change = _readout(16, MIST, Vector2(1,0), Rect2(-337,38,255,25), HORIZONTAL_ALIGNMENT_RIGHT)
	_strip.bind(_health,_enemy,_market)
	_play.add_child(_waypoint)
	_pause = _button("pause", "", WHITE, Vector2(1,0), Rect2(-66,15,48,48), menu_pressed)
	_sword = _button("sword","STRIKE",GOLD,Vector2.ONE,Rect2(-131,-160,102,102),attack_pressed)
	_sword.button_up.connect(func(): attack_released.emit())
	_touch_pad.aim_action = _sword
	_power = _button("power","AURORA",FROST,Vector2.ONE,Rect2(-217,-110,72,72),power_pressed)
	_action = _button("post","BRACE",WHITE,Vector2.ONE,Rect2(-116,-240,68,68),action_pressed)
	_action.button_up.connect(func(): action_released.emit())
	_action.hide()
	_compass = _button("compass", "", GOLD, Vector2.ONE, TOUCH_GUIDE if is_touch else GUIDE, face_objective)
	_compass.shortcut_key = "" if is_touch else "C"
	_compass.accessibility_name = "Face the next objective"
	_compass.hide()
	_reload = _button("reload","RELOAD",WHITE,Vector2.ONE,Rect2(-130,-237,66,66),reload_pressed)
	_switch = _button("switch","SWITCH",WHITE,Vector2.ONE,Rect2(-225,-109,67,67),switch_pressed)
	_reload.hide()
	_switch.hide()
	_ammo = _field_label(19, WHITE)
	_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_ammo,Vector2.ONE,Rect2(-174,-62,114,33))
	_wound.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wound_material.shader = preload("res://ui/wounded.gdshader")
	_wound.material = _wound_material
	_play.add_child(_wound)
	_play.move_child(_wound,0)
	_wound.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wound.hide()
	_build_chapter_controls()
	_build_results()

func _field_label(px: int, tint: Color) -> Label:
	var label := _label("", px, tint)
	label.add_theme_stylebox_override("normal", _box(Color(INK, 0.86), 9, 4))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play.add_child(label)
	label.hide()
	return label

func market(value: String, detail := "", rising := false) -> void:
	if _market.text != value:
		_market.text = value
		var px := 19
		while px > 15 and _font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > 255.0:
			px -= 1
		if _market.get_theme_font_size("font_size") != px:
			_market.add_theme_font_size_override("font_size",px)
		_strip.queue_redraw()
	_market.visible = _night and not value.is_empty()
	if _change.text != detail:
		_change.text = detail
		_change.add_theme_color_override("font_color", FROST if rising else Color("#ffda9f"))
	_change.visible = _market.visible and not detail.is_empty()

func forecast(reading: Dictionary, shift := 0, upcoming := false, count := 0) -> void:
	_price_tick.show_tick(_market,reading)
	if not reading.fresh:
		market(Weather.price_text(reading) + (" · CoinGecko" if reading.price > 0 else ""), "Last seen" if reading.price > 0 else "Offline")
		return
	var thaw: bool = reading.kind == "thaw"
	var delta := "%.1f%% above 24h low" % reading.recovery if thaw else "%.1f%% below 24h high" % reading.drop
	if not reading.snapshot:
		if upcoming:
			delta = ("+%.1f%%" % reading.recovery if thaw else "−%.1f%%" % reading.drop) + "   ·   Next watch"
		elif shift!=0:
			delta = ("+%.1f%% 24h low" % reading.recovery if thaw else "−%.1f%% 24h high" % reading.drop)
			delta += "   ·   %+d %s" % [shift,"bear" if absi(shift)==1 else "bears"]
	var source := Weather.price_text(reading)
	if reading.live and not reading.recent:
		source += " · Cached"
		if not upcoming and count > 0:
			delta = "%d bears" % count + ("  ·  %+d from SOL" % shift if shift else "")
	elif not upcoming and count > 0:
		source += " · %d bears" % count
	else:
		source += " · CoinGecko"
	if reading.recent and not upcoming and shift == 0 and reading.kind == "calm":
		delta = "Calm  ·  %.1f%% off high" % reading.drop
	market(source, ("Daily   " if reading.snapshot else "") + delta, thaw)

func guide(camera: Camera3D, world: Vector3, reached := false, approach := Vector2.INF) -> void:
	var goal := Vector2(world.x,world.z)
	_radar.goal = goal
	_turn_at = goal
	if reached:
		_radar.path = PackedVector2Array()
		_waypoint.hide()
		return
	var at := camera.global_position
	var here := Vector2(at.x,at.z)
	var marker := world
	# Stop short of solid props. Plan to a place the player can actually stand.
	if here.distance_squared_to(goal) > 12.25 and camera.is_inside_tree():
		var target := approach if approach.is_finite() else goal.move_toward(here,1.65)
		var tick := Engine.get_physics_frames()
		var elapsed := float(maxi(1,tick - _route_tick)) / Engine.physics_ticks_per_second
		_route_tick = tick
		_route.advance(elapsed,camera.get_world_3d().direct_space_state,at,Vector3(target.x,0,target.y))
		_radar.path = _route.path()
		if _radar.path.size() > 2 and _route.next_point.distance_squared_to(target)>0.36:
			_turn_at = _route.next_point
			marker = Vector3(_turn_at.x,1.10,_turn_at.y)
	else:
		_radar.path = PackedVector2Array()
	_waypoint.point_to(camera,marker,_play.size,note)

func face_route(player, follow: bool) -> void:
	var toward := _turn_at - _radar.feet
	if not toward.is_finite() or toward.is_zero_approx(): return
	_guided = follow
	_look_revision = player.look_revision
	player.turn_toward(atan2(-toward.x,-toward.y),-.11)


func follow_turn(player, reached: bool) -> void:
	if not _guided: return
	var stick: Vector2 = player.touch_input
	if reached or _look_revision!=player.look_revision or absf(stick.x)>.21 or stick.y>.1:
		_guided = false
		return
	if stick.y > -.28: return
	var toward := _turn_at-_radar.feet
	if not toward.is_finite() or toward.length_squared()<.16: return
	var yaw := atan2(-toward.x,-toward.y)
	# Keep the bend ahead under a straight thumb. Never double back to a
	# waypoint that the player chose to run past.
	var angle := absf(wrapf(yaw-player._yaw_goal,-PI,PI))
	if angle > 1.8: _guided = false
	elif angle > .04: player.turn_toward(yaw,-.11)


func clear_guide() -> void:
	_guided = false
	_turn_at = Vector2.INF
	_radar.path.clear()
	_radar.goal = Vector2.INF
	_radar.point = Vector2.INF
	_waypoint.hide()

func _in_progress(verb: String) -> String:
	if verb == "deliver and ring": return "Ringing the bell"
	var start := verb.get_slice(" ",0)
	var stem := start
	if start == "tie": stem = "ty"
	elif start in ["slip","trip","fit","set"]: stem += start.right(1)
	elif start.ends_with("e") and not start.ends_with("ee"): stem = start.left(-1)
	return stem.capitalize() + "ing" + verb.substr(start.length())

# Replace the task with the action in the same line once in reach.
func hold_prompt(verb: String, progress: float, kind := "use") -> String:
	var prompt := ("Tap to " if is_touch else "E · ") + verb
	if working:
		prompt = verb.left(1).to_upper()+verb.substr(1) if _hands_busy else _in_progress(verb)
	context_action(kind, prompt)
	_action.legend = ""
	_action.disabled = false
	_action.fill = progress
	_verb.hide()
	return prompt

func objective(task: String, tint := WHITE) -> void:
	if _condition.text != task: _condition.text = task
	if _condition.get_theme_color("font_color") != tint:
		_condition.add_theme_color_override("font_color", tint)

func crossing(state, convoy, camera: Camera3D, feet: Vector3) -> void:
	if state.delivered:
		var bridge := Vector3(12.6,2.95,2.03)
		guide(camera, bridge, feet.distance_to(Vector3(bridge.x,0,bridge.z)) < 3.0)
		_condition.text = "Protect the bridge" if state.health.river > 0 else "Clear the bank"
		if state.health.river > 0 and state.health.river < state.max_health.river:
			_condition.text += "   ·   %d%%" % ceili(100.0 * state.health.river / state.max_health.river)
	elif convoy.needs_ramp() or convoy.can_lower(feet):
		var at_lever: bool = convoy.near_latch(feet)
		guide(camera,convoy.hand_position(feet,true) + Vector3.UP*0.45,at_lever)
		if at_lever:
			_condition.text = hold_prompt("lower the ramp", convoy.progress())
		else:
			_condition.text = "Lower the ramp"
			context_action("")
	elif convoy.on_approach():
		var bank := Vector3(12.6,0,2.03)
		guide(camera,bank + Vector3.UP*2.35,feet.distance_to(bank)<3.0)
		_condition.text = "Cover Mara at the bridge"
	elif state.sled_freed:
		var walking: bool = convoy.beside(feet) and not convoy.blocked
		guide(camera,convoy.escort_point(feet) + Vector3.UP*1.2,walking)
		_condition.text = "Walk beside Mara" if convoy.blocked else ("Escort Mara home" if walking else "Return to Mara")
	else:
		var near: bool = convoy.near_sled(feet)
		# Point at the frozen front runner, clear of the nearby log rack.
		var runner: Vector3 = convoy.hand_position(feet,false)
		guide(camera,runner + Vector3.UP*1.1,near)
		var task := hold_prompt("free Mara’s sled",convoy.progress()) if near else "Reach Mara’s sled"
		_condition.text = "%s   ·   %ds" % [task,ceili(state.rescue_time)]

# Apply after the danger prompt so an attack or a lever never hides a
# damaged sled. Keep the readout in the current objective line.
func sled_status(state) -> void:
	if state.delivered or state.sled_health>=state.sled_capacity or state.sled_health<=0: return
	var percent:=ceili(100.0*state.sled_health/state.sled_capacity)
	if "sled" in _condition.text:
		_condition.text = _condition.text.replace("sled", "sled (%d%%)" % percent)
	else:
		_condition.text += "   ·   Sled %d%%" % percent
	if percent<=30: _condition.add_theme_color_override("font_color",THREAT)

func _build_chapter_controls() -> void:
	_chapter_card = _label("",36)
	_chapter_card.add_theme_font_override("font",_display)
	_chapter_card.add_theme_constant_override("outline_size",4)
	_chapter_card.add_theme_color_override("font_outline_color",Color("#14212ae0"))
	_play.add_child(_chapter_card)
	_place(_chapter_card,Vector2(0,0.5),Rect2(32,-112,490,52))
	_chapter_card.hide()
	_play.add_child(_choices)
	_place(_choices,Vector2(0.5,0.5),Rect2(-200,35,400,0))
	_choices.add_theme_constant_override("separation",4)
	_choices.hide()
	_verb = _label("",16,WHITE)
	_verb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_verb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_verb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_verb.add_theme_stylebox_override("normal",_box(Color("#0b1a23df"),14,6,4))
	_play.add_child(_verb)
	_place(_verb,Vector2(0.5,1),Rect2(-132,-116,264,36))
	_verb.hide()

func chapter_mode(exploring: bool) -> void:
	_exploring = exploring
	_sword.visible = not exploring
	_compass.visible = _night and exploring and not _action.visible
	_power.visible = _sword.visible and not _night
	_health.visible = not exploring or _night
	if exploring and _night:
		_player_meter.value = 100
		_player_number.text = "100"
	_enemy.visible = false
	_aim.integrity(Vector3.INF,Vector3.INF)
	_aim.target = false
	_aim.danger = 0
	_aim.flanked = false
	_aim.queue_redraw()
	mark_bear(Vector3.ZERO,false)
	_show_action_position(exploring)
	show_choices(PackedStringArray())
	_verb.hide()

func _show_action_position(exploring: bool) -> void:
	_action.tint = GOLD if _night else WHITE
	if _night:
		var area := TOUCH_GUIDE if exploring else TOUCH_USE
		_place(_action,Vector2.ONE,area if is_touch else (GUIDE if exploring else INTERACT))
	else:
		_place(_action,Vector2.ONE,Rect2(-128,-145,87,87) if exploring else Rect2(-116,-240,68,68))

func chapter_title(value: String) -> void:
	_chapter_card.text = value
	_chapter_time = 3.8
	_chapter_card.modulate.a = 1
	_chapter_card.show()

func explore(task: String, bearing: float, distance: float, readout: String) -> void:
	var arrow: String = ["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(bearing/(PI/4)),8)]
	_direction.text = task if distance < 2.5 else "%s   %s   ·   %d m" % [arrow,task,ceili(distance)]
	_condition.text = readout
	_condition.add_theme_color_override("font_color",GOLD)

func show_choices(options: PackedStringArray) -> void:
	if options == _options: return
	_options = options.duplicate()
	_aim.visible = options.is_empty()
	_choices.offset_top = 35 - 22 * maxi(0,options.size()-3)
	for child in _choices.get_children():
		_touch_pad.actions.erase(child)
		_choices.remove_child(child)
		child.queue_free()
	for i in options.size():
		var button := Button.new()
		var index := i
		button.text = options[i] if is_touch else "%d    %s" % [i+1,options[i]]
		button.custom_minimum_size.y = 41
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font",_font)
		button.add_theme_stylebox_override("normal",_box(Color("#10232ef0"),12,5))
		button.add_theme_stylebox_override("hover",_box(Color("#395057"),12,5))
		button.button_down.connect(func(): story_choice.emit(index))
		_choices.add_child(button)
		_touch_pad.actions.push_front(button)
	_choices.visible = not options.is_empty()

func _button(mark: String, caption: String, color: Color, anchor: Vector2, rect: Rect2, event: Signal) -> Action:
	var button := Action.new()
	button.glyph = mark
	button.legend = caption
	button.tint = color
	button.icon_font = _font
	if not is_touch:
		button.shortcut_key = {"sword":"F","power":"Q","post":"E","reload":"R","switch":"X"}.get(mark,"")
	button.accessibility_name = {"sword":"Strike","power":"Aurora power","pause":"Pause","post":"Use post"}.get(mark,caption)
	_play.add_child(button)
	_place(button,anchor,rect)
	button.button_down.connect(func(): event.emit())
	_touch_pad.actions.append(button)
	return button

func _label(value: String, px: int, color: Color = WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _box(color: Color, margin_x: int, margin_y: int, radius: int = 5) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box

func _place(node: Control, anchor: Vector2, rect: Rect2) -> void:
	node.set_anchor(SIDE_LEFT,anchor.x)
	node.set_anchor(SIDE_RIGHT,anchor.x)
	node.set_anchor(SIDE_TOP,anchor.y)
	node.set_anchor(SIDE_BOTTOM,anchor.y)
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y

func _readout(px: int, ink: Color, anchor: Vector2, rect: Rect2, align := HORIZONTAL_ALIGNMENT_CENTER, parent: Control = null) -> Label:
	var item := _label("",px,ink)
	item.horizontal_alignment = align
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_shadow_color",Color("#05131cbb"))
	item.add_theme_constant_override("shadow_offset_x",0)
	item.add_theme_constant_override("shadow_offset_y",1)
	if parent == null: parent = _play
	parent.add_child(item)
	_place(item,anchor,rect)
	return item

func _gauge(parent: Control, rect: Rect2, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.value = 100
	bar.add_theme_stylebox_override("background",_box(Color("#586977a8"),0,0,2))
	bar.add_theme_stylebox_override("fill",_box(tint,0,0,2))
	parent.add_child(bar)
	_place(bar,Vector2.ZERO,rect)
	return bar

func _build_vitals() -> void:
	_play.add_child(_strip)
	_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_strip.offset_bottom = 112
	_play.add_child(_radar)
	_place(_radar,Vector2.ZERO,Rect2(15,8,86,86))
	_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play.add_child(_health)
	_place(_health,Vector2.ZERO,Rect2(139,19,162,26))
	_player_meter = _gauge(_health,Rect2(0,11,104,6),FROST)
	_player_number = _readout(17,WHITE,Vector2.ZERO,Rect2(113,0,45,26),HORIZONTAL_ALIGNMENT_LEFT,_health)
	_player_number.text = "100"
	_enemy = PanelContainer.new()
	_enemy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_play.add_child(_enemy)
	_place(_enemy,Vector2.ZERO,Rect2(139,48,173,26))
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy.add_child(row)
	_bear_meter = _gauge(row,Rect2(0,22,104,4),GOLD)
	_bear_number = _readout(16,Color("#ffdb9f"),Vector2.ZERO,Rect2(0,0,22,24),HORIZONTAL_ALIGNMENT_LEFT,row)
	_enemy_label = _readout(14,WHITE,Vector2.ZERO,Rect2(22,0,127,24),HORIZONTAL_ALIGNMENT_LEFT,row)
	_direction = _readout(14,Color("#ffda9f"),Vector2(0.5,0),Rect2(-267,12,534,23))
	_condition = _readout(20,WHITE,Vector2(0.5,0),Rect2(-287,34,574,32))

func battle() -> void:
	night_controls(false)
	_radar.sea_marks.clear()
	_results.hide()
	_play.show()
	_touch_pad.enabled = true
	_aim.flash = 0
	_aim.ring = 0
	_aim.danger = 0
	_aim.queue_redraw()
	_radio.hide()
	_next_transmission.clear()
	_radio_time = 0.0
	chapter_mode(false)
	_chapter_card.hide()
	_chapter_time = 0

func _build_radio() -> void:
	_play.add_child(_radio)
	_radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.add_theme_stylebox_override("panel", _box(Color("#101e25df"), 14, 8))
	_place(_radio, Vector2(0.5, 1), Rect2(-205,-104,410,68))
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.add_child(copy)
	_speaker = _label("", 11, GOLD)
	copy.add_child(_speaker)
	_message = _label("", 16)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(_message)
	_radio.hide()

func after_current_line(speaker: String, message: String) -> void:
	if _night: return
	if _radio_time > 0.15:
		_next_transmission = PackedStringArray([speaker,message])
	else:
		transmit(speaker,message)

func transmit(speaker: String, message: String) -> void:
	if _night: return
	_next_transmission.clear()
	dialogue.deliver(speaker,message)
	_speaker.text = speaker
	_message.text = message
	_radio_time = clampf(1.7 + message.length() * 0.052, 2.7, 5.8)
	_radio.modulate.a = 1.0
	_radio.show()

func advance_radio(delta: float) -> void:
	if _chapter_time > 0:
		_chapter_time = maxf(0,_chapter_time-delta)
		_chapter_card.modulate.a = minf(1.0,_chapter_time*1.8)
		_chapter_card.visible = _chapter_time>0
	if _radio_time > 0:
		_radio_time = maxf(0, _radio_time - delta)
		_radio.modulate.a = minf(1.0, _radio_time * 3.0)
		_radio.visible = _radio_time > 0
		if _radio_time == 0.0 and not _next_transmission.is_empty():
			transmit(_next_transmission[0],_next_transmission[1])

func story_objective(task: String, bearing: float, distance: float, seconds: float) -> void:
	var arrow: String = ["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(bearing/(PI/4)),8)]
	_direction.text = "%s  %s  ·  %d m" % [arrow, task, ceili(distance)]
	var left := ceili(seconds)
	_condition.text = "LOW TIDE    %d:%02d" % [floori(left / 60.0), left % 60]
	_condition.add_theme_color_override("font_color", THREAT if left <= 25 else WHITE)

func night_controls(on: bool) -> void:
	_route.reset()
	_hands_busy = false
	_night = on
	_waypoint.self_modulate.a = 1.0
	if not on: _price_tick.clear(_market)
	if on:
		dialogue.stop()
		dialogue.lines.clear()
		_radio_time = 0.0
		_next_transmission.clear()
		_radio.hide()
		_speaker.text = ""
		_message.text = ""
		_chapter_time = 0.0
		_chapter_card.hide()
	clear_guide()
	_direction.visible = not on
	if on: _direction.text = ""
	_place(_condition, Vector2(0.5,0),Rect2(-287,21 if on else 34,574,32))
	_market.visible = on and not _market.text.is_empty()
	_change.visible = _market.visible and not _change.text.is_empty()
	_ammo.visible = on
	_reload.visible = on
	_reload.alert = false
	_switch.alert = false
	_switch.visible = on
	_sword.show()
	_compass.hide()
	_power.visible = not on
	_wound.hide()
	_radar.bears.clear()
	_enemy_label.text = "bears left" if on else "bear health"
	_bear_meter.visible = not on
	_action.disabled = false
	_action.fill = 1.0
	_action.hide()
	_verb.hide()
	if on:
		_place(_verb,Vector2(0.5,1),Rect2(-132,-116,264,36))
	else:
		_place(_verb,Vector2(0.5,0.5),Rect2(-132,18,264,36))
	_show_action_position(_exploring)
	mark_bear(Vector3.ZERO,false)
	_health.visible = true
	if on:
		_place(_sword,Vector2.ONE,TOUCH_PRIMARY if is_touch else HAND)
		_place(_switch,Vector2.ONE,TOUCH_SWAP if is_touch else SWAP)
		_place(_reload,Vector2.ONE,TOUCH_RESERVE if is_touch else RESERVE)
		_place(_power,Vector2.ONE,TOUCH_RESERVE if is_touch else RESERVE)
		_place(_ammo,Vector2.ONE,Rect2(-190,-62,114,33) if is_touch else Rect2(-174,-62,114,33))
		_switch.legend = ""
		_reload.legend = ""
		_power.legend = ""
	else:
		_place(_sword,Vector2.ONE,Rect2(-131,-160,102,102))
		_place(_power,Vector2.ONE,Rect2(-217,-110,72,72))
		_power.legend = "AURORA"
		_sword.glyph = "sword"
		_sword.legend = "STRIKE"
		_sword.accessibility_name = "Strike"
		_sword.shortcut_key = "" if is_touch else "F"

func update_night(round, rifle:bool, rounds:int, reserve:int, reload_left:float, lockout:float, aurora:int, power_left:float, aim:bool, basic_task:=true) -> void:
	_player_meter.value = round.player_health
	_player_number.text = str(round.player_health)
	if basic_task:
		match round.phase:
			"build": objective("Bears arrive in %ds" % ceili(round.remaining))
			"repair": objective("Village clear" if round.wave_number == round.wave_count else "Repair defenses   ·   %ds" % ceili(round.remaining))
			_: objective("Defend the village")
	elif _condition.get_theme_color("font_color")!=WHITE:
		_condition.add_theme_color_override("font_color",WHITE)
	_ammo_status(rifle, rounds, reserve, reload_left, aurora, power_left)
	_hands_busy = reload_left>0. or lockout>0.
	_reload.disabled = not rifle or rounds>=5 or reserve<=0 or reload_left>0
	_reload.fill = 1.0-reload_left/1.5
	_reload.loads = ceili(reserve / 5.0)
	var empty := rifle and rounds == 0 and reload_left <= 0
	_reload.alert = empty and reserve > 0
	_switch.alert = empty and reserve == 0
	_sword.glyph = "fire" if rifle else "sword"
	_sword.legend = ""
	_sword.accessibility_name = "Fire" if rifle else "Strike"
	_sword.fill = clampf(1.0-lockout/(.26 if rifle else .54),0,1)
	_power.visible = not rifle
	_reload.visible = rifle
	_power.disabled = rifle or aurora < 3 or power_left>0
	_power.fill = power_left/8.0 if power_left>0 else float(aurora)/3.0
	if _aim.target != aim:
		_aim.target = aim
		_aim.queue_redraw()

func _ammo_status(rifle: bool, rounds: int, reserve: int, reload_left: float, aurora: int, power_left: float) -> void:
	var description: String
	var ammo_color := WHITE
	if rifle:
		description = "%02d   /   %02d" % [rounds,reserve]
		if reload_left > 0:
			description = "RELOADING  %.1f" % reload_left
		elif rounds == 0:
			ammo_color = GOLD
			if reserve > 0:
				description = "00   /   %02d" % reserve if is_touch else "R   RELOAD   /   %02d" % reserve
			else:
				description = "EMPTY" if is_touch else "X   SWITCH"
	else:
		ammo_color = FROST if aurora >= 3 or power_left > 0 else WHITE
		description = "AURORA   %d / 3" % aurora
		if power_left > 0:
			description = "AURORA   %.1f s" % power_left
		elif aurora >= 3:
			description = "AURORA" if is_touch else "Q   AURORA"
	if _ammo.text != description:
		_ammo.text = description
		_ammo.add_theme_color_override("font_color",ammo_color)
		_ammo.offset_left = _ammo.offset_right - maxf(114.0,_ammo.get_combined_minimum_size().x)

func low_health(health:int,time:float) -> void:
	_wound.visible = _night and health < 30
	if _wound.visible:
		_wound_material.set_shader_parameter("distress",.42+.58*(30-health)/30.0)
		_wound_material.set_shader_parameter("pulse",pow(maxf(0.0,cos(time*TAU*1.27)),5))

func show_pack(positions:Array[Vector3],player_position:Vector3,look:Vector3) -> void:
	_radar.feet = Vector2(player_position.x,player_position.z)
	_radar.heading = atan2(look.x,-look.z)
	_radar.bears.clear()
	_enemy.visible = not positions.is_empty()
	_bear_number.text = str(positions.size())
	_enemy_label.text = "attacking"
	for at in positions: _radar.bears.append(Vector2(at.x,at.z))
	_refresh_radar()

func _refresh_radar() -> void:
	if is_touch:
		var now := Time.get_ticks_msec()
		if now < _radar_due: return
		_radar_due = now + 48
	_radar.queue_redraw()

func mark_bear(at: Vector3, active: bool) -> void:
	_radar.show_bear = active
	_radar.bear = Vector2(at.x, at.z)

func set_threat_direction(angle: float, near: bool, urgency := 0.0, damage_angle := INF) -> void:
	_aim.threat_angle = angle
	_aim.urgency = urgency
	if _aim.danger > 0 and is_finite(damage_angle): _aim.damage_angle = damage_angle
	var indicate := near and absf(angle) > 0.8
	if indicate or _aim.flanked:
		_aim.flanked = indicate
		_aim.queue_redraw()

func update_battle(raid, bearing: float, distance: float, targeted: bool, recovery: float, winding: bool) -> void:
	_player_meter.value = raid.player_health
	_player_number.text = str(raid.player_health)
	_enemy.visible = raid.phase not in ["prep","waiting","complete","dark_pier","harbor"]
	_bear_meter.max_value = raid.bear_max_health
	_bear_meter.value = raid.bear_health
	_bear_number.text = str(raid.bear_health)
	var index := mini(raid.wave,raid.waves.size()-1)
	var crossing := "RIVER" if raid.waves[index] == "river" else "SOUTH GATE"
	var arrow: String = ["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(bearing/(PI/4)),8)]
	if raid.phase in ["fallen","retreat","stagger"]:
		_direction.text = crossing + "   ·   CLEAR"
	else:
		_direction.text = "%s   %s   ·   %d m" % [arrow,crossing,ceili(distance)]
	_condition.text = "%d / %d" % [index+1,raid.waves.size()]
	if raid.integrity < 100:
		_condition.text += "    ·    VILLAGE  %d" % raid.integrity
	_power.disabled = raid.power < 100 or raid.power_left > 0
	_power.fill = raid.power_left/raid.POWER_SECONDS if raid.power_left > 0 else float(raid.power)/100.0
	_power.queue_redraw()
	_sword.fill = clampf(1.0-recovery/raid.SWING_TIME,0,1)
	_sword.queue_redraw()
	if _aim.target != targeted:
		_aim.target = targeted
		_aim.queue_redraw()
	if winding:
		_aim.danger = 0.74
		_aim.queue_redraw()

func situate(feet: Vector3, forward: Vector3, target: Vector3, threat: bool, path: PackedVector2Array) -> void:
	_radar.feet = Vector2(feet.x,feet.z)
	_radar.heading = atan2(forward.x,-forward.z)
	_radar.point = Vector2(target.x,target.z)
	_radar.threat = threat
	_radar.path = path
	_refresh_radar()

func context_action(kind: String, caption: String = "") -> void:
	_action.visible = not kind.is_empty()
	_compass.visible = _night and _exploring and kind.is_empty() and _radar.goal.is_finite()
	if _compass.visible:
		var to_station := (_turn_at if _turn_at.is_finite() else _radar.goal) - _radar.feet
		_compass.bearing = atan2(to_station.x, -to_station.y) - _radar.heading
	_action.glyph = kind
	_action.legend = ("REPAIR" if kind == "post" else "USE") if _night else ("USE" if _exploring else caption)
	_verb.text = caption
	_verb.visible = (_exploring or _night) and _action.visible and not caption.is_empty() and not _choices.visible
	if _night and kind == "post" and not is_touch and caption == "Repair": _verb.text = "E · Repair"
	_action.accessibility_name = caption.capitalize()
	if _action.visible and _action.legend!="": _action.queue_redraw()

func contact(remaining := -1.0) -> void:
	_aim.remaining = remaining
	_aim.ring = 1.0 if remaining > 0 else 0.0
	_aim.flash = 1
	_aim.queue_redraw()

func hurt() -> void:
	_aim.damage_angle = _aim.threat_angle
	_aim.danger = 1
	_aim.queue_redraw()

func reflect_key(key: Key, held: bool) -> void:
	if is_touch: return
	var button: Action
	match key:
		KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT:
			if held and _touch_pad.key_hints:
				_touch_pad.key_hints = false
				_touch_pad.queue_redraw()
			return
		KEY_C: button = _compass
		KEY_E: button = _action
		KEY_F: button = _sword
		KEY_R: button = _reload
		KEY_X, KEY_1, KEY_2: button = _switch
		KEY_Q: button = _power
		_: return
	button.key_held = held and button.visible
	if held and button.visible: button.learned = true

func reset_navigation() -> void:
	_guided = false
	_touch_pad.reset_input()
	for button: Action in [_compass, _action, _sword, _reload, _switch, _power]:
		button.key_held = false

func _build_results() -> void:
	_root.add_child(_results)
	_results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results.color = Color(0.035,0.065,0.085,0.77)
	var center := CenterContainer.new()
	_results.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	center.add_child(column)
	column.add_theme_constant_override("separation",14)
	_chapter_stamp = _label("",15,GOLD)
	_chapter_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_chapter_stamp)
	_outcome = _label("",50)
	_outcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome.add_theme_font_override("font",_display)
	column.add_child(_outcome)
	_score = _label("",17)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_score)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",12)
	column.add_child(row)
	for title: String in ["Play again","Main menu"]:
		var button := Button.new()
		button.text = title
		button.add_theme_font_override("font",_font)
		var primary := title == "Play again"
		button.add_theme_font_size_override("font_size", 18)
		for state: String in ["normal", "pressed", "hover", "focus", "hover_pressed"]:
			var key := "font_color" if state == "normal" else "font_" + state + "_color"
			button.add_theme_color_override(key, INK if primary else WHITE)
		var base := Color("#f3bd71") if primary else Color("#223742")
		button.add_theme_stylebox_override("normal",_box(base,24,14))
		button.add_theme_stylebox_override("hover",_box(base.lightened(0.11),24,14))
		button.add_theme_stylebox_override("pressed",_box(base.darkened(0.13),24,14))
		row.add_child(button)
		if title == "Play again":
			_replay = button
			button.pressed.connect(func(): retry_pressed.emit())
		else:
			button.pressed.connect(func(): menu_pressed.emit())
	_results.hide()

func show_result(held: bool, health: int, kills: int, timber: int, title := "", detail := "", next := "Play again", stamp := "") -> void:
	_chapter_stamp.text = stamp
	_chapter_stamp.visible = not stamp.is_empty()
	_replay.text = next
	reset_navigation()
	_play.hide()
	_results.show()
	_replay.grab_focus()
	_outcome.text = "Village held" if held else ("You fell" if health == 0 else "Village breached")
	_score.text = "%d bears defeated    ·    +%d timber" % [kills,timber]
	if not title.is_empty():
		_outcome.text = title
	if not detail.is_empty():
		_score.text = detail
