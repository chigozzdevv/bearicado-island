extends RefCounted
## Highlight changes between fresh observations, never a polling or forecast refresh.
const UP := Color("#73f4d0")
const DOWN := Color("#ffb17a")
var _at := 0
var _price := 0.0
var _pulse: Tween

func show_tick(label: Label, reading: Dictionary) -> void:
	if not reading.get("recent", false):
		clear(label)
		return
	if reading.at <= _at: return
	var previous := _price
	_price = reading.price
	_at = reading.at
	if _pulse: _pulse.kill()
	if previous == 0.0 or previous == _price or not label.is_visible_in_tree():
		label.self_modulate = Color.WHITE
		label.accessibility_description = ""
		return
	label.self_modulate = UP if _price > previous else DOWN
	label.accessibility_description = "SOL rose" if _price > previous else "SOL fell"
	_pulse = label.create_tween()
	_pulse.tween_property(label,"self_modulate",Color.WHITE,1.3).set_delay(0.35)

func clear(label: Label) -> void:
	if _at == 0: return
	_at = 0
	_price = 0.0
	if _pulse: _pulse.kill()
	label.self_modulate = Color.WHITE
	label.accessibility_description = ""
