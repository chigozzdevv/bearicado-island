extends Control

signal moved(stick: Vector2)
signal looked(amount: Vector2)

var enabled := true
var tap_target: Callable
var key_hints := false
var icon_font: Font = ThemeDB.fallback_font
var actions: Array[Button] = []
var aim_action: Button
var _action_fingers := {}
var _mouse_down := false
var _move_index := -1
var _look_index := -1
var _origin := Vector2.ZERO
var _offset := Vector2.ZERO

const RADIUS := 62.0
const TRAVEL := 52.0
const HOME_X := 119.0
const HOME_BOTTOM := 128.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _home().distance_to(event.position) <= RADIUS * 1.18:
			_mouse_down = true
			_origin = _home()
			_move(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _mouse_down:
			reset_input()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse_down:
		_move(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_begin_touch(event)
		elif _action_fingers.has(event.index):
			var button: Button = _action_fingers[event.index]
			_action_fingers.erase(event.index)
			if is_instance_valid(button): button.button_up.emit()
			get_viewport().set_input_as_handled()
		elif event.index == _move_index:
			_move_index = -1
			_offset = Vector2.ZERO
			moved.emit(Vector2.ZERO)
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif event.index == _look_index:
			_look_index = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _move_index:
			_move(event.position)
			get_viewport().set_input_as_handled()
		elif event.index == _look_index:
			looked.emit(event.relative)
			get_viewport().set_input_as_handled()
		elif _action_fingers.has(event.index):
			# A right thumb can keep adjusting the view after tapping the main action.
			if _look_index < 0 and aim_action != null and _action_fingers[event.index] == aim_action:
				looked.emit(event.relative)
			get_viewport().set_input_as_handled()


func _begin_touch(event: InputEventScreenTouch) -> void:
	for button in actions:
		if button.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			if button.disabled or _action_fingers.values().has(button):
				return
			_action_fingers[event.index] = button
			button.button_down.emit()
			return
	if tap_target.is_valid() and event.position.distance_to(_home()) > RADIUS*1.18 and tap_target.call(event.position):
		get_viewport().set_input_as_handled()
		return
	if _move_index < 0 and event.position.x < size.x * 0.43 and event.position.y > size.y * 0.54:
		_move_index = event.index
		var home := _home()
		# Touching the visible pad moves right away. Nearby open space supports a floating pad.
		_origin = home if home.distance_to(event.position) <= RADIUS * 1.18 else event.position
		_move(event.position)
	elif _look_index < 0 and event.position.x > size.x * 0.49 and event.position.y > size.y * 0.09:
		_look_index = event.index
	else:
		return
	get_viewport().set_input_as_handled()


func _move(position: Vector2) -> void:
	_offset = (position - _origin).limit_length(RADIUS)
	# Reach full speed just inside the ring so a thumb can stay on the pad.
	var amount := smoothstep(3.0, TRAVEL, _offset.length())
	moved.emit(_offset.normalized() * amount)
	queue_redraw()


func _home() -> Vector2:
	return Vector2(HOME_X, size.y - HOME_BOTTOM)

## Mirror the character's movement input without feeding the preview back to the player.
func preview_stick(stick: Vector2) -> void:
	if _mouse_down or _move_index >= 0: return
	var next := stick.limit_length() * RADIUS
	if _offset.is_equal_approx(next): return
	_offset = next
	queue_redraw()


func reset_input() -> void:
	_mouse_down = false
	for button: Button in _action_fingers.values():
		if is_instance_valid(button): button.button_up.emit()
	_action_fingers.clear()
	_move_index = -1
	_look_index = -1
	_offset = Vector2.ZERO
	moved.emit(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	if not enabled:
		return
	var center := _origin if _move_index >= 0 or _mouse_down else _home()
	var active := _move_index >= 0 or _mouse_down or not _offset.is_zero_approx()
	var gold := Color("#f6c57c")
	var ivory := Color("#f9f4df")
	draw_circle(center, RADIUS, Color("#0a1924a6"), true, -1, true)
	draw_arc(center, RADIUS, 0, TAU, 72, Color(ivory,0.58), 1.3, true)
	draw_arc(center, RADIUS - 6, 0, TAU, 72, Color(ivory,0.15), 1.0, true)
	var axes := _offset.normalized()
	for index in 4:
		var direction := Vector2.UP.rotated(index * PI * 0.5)
		var lit := gold if axes.dot(direction)>0.45 else Color(ivory,0.85)
		var at := center + direction * (RADIUS - 18)
		if key_hints:
			draw_string(icon_font,at + Vector2(-10,5),"WDSA"[index], HORIZONTAL_ALIGNMENT_CENTER,20,13,lit)
		else:
			var tip := at + direction * 3
			var back := tip - direction * 6
			draw_polyline(PackedVector2Array([back - direction.orthogonal() * 6, tip, back + direction.orthogonal() * 6]), lit, 2, true)
	var knob := center + _offset * 0.65
	if not _offset.is_zero_approx():
		var angle := _offset.angle()
		draw_arc(center, RADIUS, angle-0.47, angle+0.47, 24, gold, 3.3, true)
	draw_circle(knob, 24.0, Color("#07121dc9"), true, -1, true)
	draw_circle(knob, 21.0, Color(gold,0.82) if active else Color(ivory,0.32), true, -1, true)
	draw_arc(knob,21.0,0,TAU,48,gold if active else Color(ivory,0.9),1.4,true)
	draw_circle(knob,3.0,Color(ivory,0.9),true,-1,true)
