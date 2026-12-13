extends CanvasLayer
## Full-screen entry chart. The outpost owns the world-loading and resume decisions.

signal entered
signal dismissed

const Chart = preload("res://assets/map/chart.gd")
const INK := Color("#10212a")
const PANEL := Color("#162933")
const RULE := Color("#35505a")
const PAPER := Color("#f1e5ce")
const TEXT := Color("#c4cec8")
const MUTED := Color("#acbcb7")
const COPPER := Color("#e0a673")
const LANDMARKS := [
	{
		"title": "Village",
		"detail": "Speak to the watch crew in the yard, then choose which crossing Tova should hold.",
		"kind": "SETTLEMENT",
		"world": Vector2(-1.35, -5.0),
		"offset": Vector2(-44.0, -83.0),
		"icon": "village",
	},
	{
		"title": "South Gate",
		"detail": "The main land approach. Brace the timbers from inside the palisade when a bear charges.",
		"kind": "LAND APPROACH",
		"world": Vector2(0.0, 10.0),
		"offset": Vector2(-37.0, 45.0),
		"icon": "gate",
	},
	{
		"title": "River Crossing",
		"detail": "Bears can cross on the frozen river. The trap winch is on the village side, just west of the bridge.",
		"kind": "ICE APPROACH",
		"world": Vector2(17.7, 2.0),
		"offset": Vector2(68.0, -43.0),
		"icon": "river",
	},
	{
		"title": "West Pier",
		"detail": "Follow the path west from the village to reach the shore and the timber pier.",
		"kind": "SHORE ROUTE",
		"world": Vector2(-22.65, 22.0),
		"offset": Vector2(-106.0, 29.0),
		"icon": "shore",
	},
]

class MarkerLines extends Control:
	var marks: Array[Vector2] = []
	var labels: Array[Rect2] = []
	var selected := 0
	var show_defender := false
	var defender_point := Vector2.ZERO
	var heading := Vector2.UP

	func _draw() -> void:
		for index in marks.size():
			var point := marks[index]
			var label := labels[index]
			var edge := label.get_center()
			edge.y = label.end.y if edge.y < point.y else label.position.y
			var ink := Color("#e4ab74") if selected == index else Color("#24454c")
			var backing := Color("#10232b") if selected == index else Color("#e1dfcd")
			draw_line(point, edge, backing, 3.4, true)
			draw_line(point, edge, ink, 1.1, true)
			draw_circle(point, 7.0, backing, true, -1.0, true)
			draw_arc(point, 6.1, 0.0, TAU, 24, ink, 1.45, true)
			draw_circle(point, 2.3, ink, true, -1.0, true)

		if show_defender:
			var side := heading.orthogonal()
			var arrow := PackedVector2Array([defender_point + heading * 10, defender_point - heading * 6 + side * 6, defender_point - heading * 3, defender_point - heading * 6 - side * 6])
			draw_circle(defender_point, 11, Color("#163136"), true, -1, true)
			draw_colored_polygon(arrow, Color("#9ff7ed"))


class Insignia extends Control:
	var icon := "village"

	func _draw() -> void:
		var center := size * 0.5
		var width := 1.5
		var ink := Color("#e5b17e")
		draw_arc(center, center.y - 0.6, 0.0, TAU, 28, Color("#765947"), 1.0, true)
		match icon:
			"gate":
				_path(center, [Vector2(-8, 8), Vector2(-8, -6), Vector2(-3, -8), Vector2(-3, 8),
					Vector2(-3, -3), Vector2(3, -3), Vector2(3, 8), Vector2(3, -8), Vector2(8, -6), Vector2(8, 8)], ink, width)
			"river":
				for row in [-5.0, 1.0, 7.0]:
					_path(center, [Vector2(-9, row), Vector2(-5, row - 3), Vector2(-1, row),
						Vector2(3, row - 3), Vector2(8, row)], ink, width)
			"shore":
				draw_arc(center + Vector2(0, -6), 2, 0, TAU, 14, ink, width, true)
				_path(center, [Vector2(0, -4), Vector2(0, 9), Vector2(-7, 5), Vector2(-8, 1)], ink, width)
				_path(center, [Vector2(-5, -1), Vector2(5, -1)], ink, width)
				_path(center, [Vector2(0, 9), Vector2(7, 5), Vector2(8, 1)], ink, width)
			_:
				_path(center, [Vector2(-9, 0), Vector2(0, -8), Vector2(9, 0), Vector2(7, 0), Vector2(7, 7),
					Vector2(2, 7), Vector2(2, 2), Vector2(-2, 2), Vector2(-2, 7), Vector2(-7, 7), Vector2(-7, 0)], ink, width)

	func _path(center: Vector2, steps: Array, ink: Color, width: float) -> void:
		var path := PackedVector2Array()
		for at: Vector2 in steps:
			path.append(center + at)
		draw_polyline(path, ink, width, true)


var _root: Control
var _chart: Control
var _lines: MarkerLines
var _entry: Button
var _marker_buttons: Array[Button] = []
var _brief_box: Panel
var _credits_button: Button
var _credits: AcceptDialog
var _chart_label: Label
var _title: Label
var _intro: Label
var _kind: Label
var _landmark_title: Label
var _landmark_body: Label
var _caption: Label
var _detail_icon: Insignia
var _divider: ColorRect
var _serif: SystemFont
var _sans: SystemFont
var _defender_world := Vector2.ZERO
var _dismissible := false
var _loading := false
var _selected := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Georgia", "Noto Serif", "Droid Serif", "DejaVu Serif", "serif"])
	_sans = SystemFont.new()
	_sans.font_names = PackedStringArray(["Roboto", "Noto Sans", "Arial", "DejaVu Sans", "sans-serif"])
	for font in [_serif, _sans]:
		font.multichannel_signed_distance_field = true
	_root = Control.new()
	_root.name = "IslandChart"
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.resized.connect(_layout)
	get_window().size_changed.connect(_layout)
	var ground := ColorRect.new()
	ground.color = INK
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_divider = ColorRect.new()
	_divider.color = RULE
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_divider)
	_credits_button = _button("Credits", 13)
	_credits_button.flat = true
	_credits_button.pressed.connect(_show_credits)
	_credits = AcceptDialog.new()
	_credits.title = "Bearicado Island"
	_credits.ok_button_text = "Back to chart"
	_credits.exclusive = true
	_root.add_child(_credits)
	var credits_text := RichTextLabel.new()
	credits_text.bbcode_enabled = true
	credits_text.fit_content = true
	credits_text.custom_minimum_size.x = 285
	credits_text.text = "[b]Bearicado Island[/b]\n\nDefender head scan by Lee Perry-Smith / Infinite-Realities. Adapted geometry and textures. [url=https://github.com/mrdoob/three.js/tree/r178/examples/models/gltf/LeePerrySmith]Scan source[/url] · [url=https://creativecommons.org/licenses/by/3.0/]CC BY 3.0[/url]\n\nCrew faces use MakeHuman assets. [url=https://static.makehumancommunity.org/about/license.html]MakeHuman license[/url]\n\nWinter panorama and surface photographs by Poly Haven contributors. [url=https://polyhaven.com/a/lago_disola]Lago d’Isola[/url] · [url=https://polyhaven.com/license]CC0[/url]"
	credits_text.meta_clicked.connect(func(link: Variant) -> void: OS.shell_open(str(link)))
	_credits.add_child(credits_text)
	_chart_label = _label("ISLAND CHART", 13, MUTED)
	_chart_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title = _label("Bearicado Island", 60, PAPER, true)
	_intro = _label("Your lantern can turn a bear. Your crew holds the crossing when you can’t.", 18, TEXT)
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro.clip_text = true
	_brief_box = Panel.new()
	_brief_box.add_theme_stylebox_override("panel", _box(PANEL, RULE, 6))
	_brief_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_brief_box)
	_detail_icon = Insignia.new()
	_detail_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_detail_icon)
	_kind = _label("", 12, COPPER)
	_landmark_title = _label("", 23, PAPER, true)
	_landmark_body = _label("", 15, TEXT)
	_landmark_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_landmark_body.clip_text = true
	_entry = _button("Enter village", 18)
	_entry.name = "EnterVillage"
	_entry.add_theme_color_override("font_color", INK)
	_entry.add_theme_color_override("font_hover_color", INK)
	_entry.add_theme_color_override("font_pressed_color", INK)
	_entry.add_theme_color_override("font_focus_color", INK)
	_entry.add_theme_color_override("font_disabled_color", TEXT)
	_entry.add_theme_stylebox_override("normal", _box(COPPER, COPPER, 5))
	_entry.add_theme_stylebox_override("hover", _box(Color("#efbd8f"), Color("#efbd8f"), 5))
	_entry.add_theme_stylebox_override("pressed", _box(Color("#c78b60"), Color("#c78b60"), 5))
	_entry.add_theme_stylebox_override("disabled", _box(PANEL, RULE, 5))
	_entry.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, PAPER, 5, 2))
	_entry.pressed.connect(_entry_pressed)
	_caption = _label("Choose a landmark to explore the island.", 13, MUTED)
	_chart = Chart.new()
	_chart.name = "Geography"
	_root.add_child(_chart)
	_lines = MarkerLines.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lines)
	for index in LANDMARKS.size():
		var site: Dictionary = LANDMARKS[index]
		var pin := _button(site.title, 14)
		pin.name = String(site.icon).capitalize() + "Pin"
		pin.tooltip_text = site.kind.capitalize()
		pin.pressed.connect(_select.bind(index))
		_marker_buttons.append(pin)
	_configure_focus()
	hide()
	_select(0)
	_layout()


func set_defender(pose: Transform3D) -> void:
	_defender_world = Vector2(pose.origin.x, pose.origin.z)
	var direction := -pose.basis.z
	_lines.heading = Vector2(direction.x, direction.z).normalized()
	_layout_markers()


func open(allow_dismiss: bool = false) -> void:
	_dismissible = allow_dismiss
	_lines.show_defender = allow_dismiss
	_caption.text = "The blue arrow marks your position." if allow_dismiss else "Choose a landmark to explore the island."
	_lines.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_loading(false)
	show()
	_entry.grab_focus.call_deferred()


func reveal_village() -> void:
	var fade := create_tween()
	fade.tween_property(_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	await fade.finished


func close() -> void:
	hide()
	_root.modulate.a = 1.0


func set_loading(loading: bool = true) -> void:
	_loading = loading
	_entry.disabled = loading
	_entry.text = "Entering village…" if loading else ("Return to village" if _dismissible else "Enter village")
	for pin in _marker_buttons:
		pin.disabled = loading


func _show_credits() -> void:
	_credits.popup_centered(Vector2i(mini(520, get_window().size.x - 32), 290))


func _input(event: InputEvent) -> void:
	if not visible or _credits.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		var focused := get_viewport().gui_get_focus_owner()
		if not focused or focused == _entry:
			get_viewport().set_input_as_handled()
			_entry_pressed()
			return
	var map_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M
	if event.is_action_pressed("ui_cancel") or map_key:
		get_viewport().set_input_as_handled()
		if _dismissible and not _loading:
			_dismiss()


func _entry_pressed() -> void:
	if _loading:
		return
	if _dismissible:
		_dismiss()
		return
	set_loading()
	entered.emit()


func _dismiss() -> void:
	close()
	dismissed.emit()


func _configure_focus() -> void:
	_entry.focus_next = _entry.get_path_to(_marker_buttons[0])
	_entry.focus_previous = _entry.get_path_to(_marker_buttons[-1])
	for index in _marker_buttons.size():
		var pin := _marker_buttons[index]
		pin.focus_next = pin.get_path_to(_entry if index == _marker_buttons.size() - 1 else _marker_buttons[index + 1])
		pin.focus_previous = pin.get_path_to(_entry if index == 0 else _marker_buttons[index - 1])


func _select(index: int) -> void:
	_selected = index
	var site: Dictionary = LANDMARKS[index]
	_kind.text = site.kind
	_landmark_title.text = site.title
	_landmark_body.text = site.detail
	_detail_icon.icon = site.icon
	_detail_icon.queue_redraw()
	for number in _marker_buttons.size():
		var pin := _marker_buttons[number]
		var active := number == _selected
		var fill := COPPER if active else Color("#19303b")
		var edge := COPPER if active else Color("#6c8b8b")
		var ink := INK if active else PAPER
		pin.add_theme_color_override("font_color", ink)
		pin.add_theme_color_override("font_focus_color", ink)
		pin.add_theme_color_override("font_hover_color", ink)
		pin.add_theme_color_override("font_pressed_color", ink)
		pin.add_theme_color_override("font_disabled_color", ink)
		pin.add_theme_stylebox_override("normal", _box(fill, edge, 4))
		pin.add_theme_stylebox_override("hover", _box(fill.lightened(0.11), edge, 4))
		pin.add_theme_stylebox_override("pressed", _box(fill.darkened(0.07), edge, 4))
		pin.add_theme_stylebox_override("disabled", _box(fill, edge, 4))
		pin.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, PAPER, 4, 2))
	_lines.selected = index
	_lines.queue_redraw()


func _layout() -> void:
	if not is_instance_valid(_chart):
		return
	var area := _root.size
	if area.x <= 0 or area.y <= 0:
		return
	var physical := Vector2(get_window().size)
	var portrait := physical.x / maxf(1.0, physical.y) < 1.18
	var logical_pixel := physical.x / area.x
	var minimum_pixel := 0.93 if portrait else 0.72
	var zoom := maxf(1.0, minimum_pixel / maxf(0.25, logical_pixel))
	_root.scale = Vector2.ONE * zoom
	area /= zoom
	var compact := area.x < 740.0 or area.x / area.y < 1.18
	var margin := clampf(area.x * 0.039, 16.0, 68.0)
	var top := clampf(area.y * 0.034, 15.0, 44.0)
	var width := area.x - margin * 2.0
	_place(_chart_label, margin, top, width * 0.55, 25.0)
	_place(_credits_button, area.x - margin - 76, top - 6.0, 76.0, 36.0)
	_place(_divider, margin, top + 37.0, width, 1.0)
	if compact:
		_layout_compact(area, margin, width, top + 52.0)
	else:
		_layout_wide(area, margin, width, top + 56.0)
	_layout_markers()


func _layout_wide(area: Vector2, margin: float, outer_width: float, top: float) -> void:
	var column := clampf(outer_width * 0.275, 265.0, 353.0)
	var gap := clampf(area.x * 0.032, 27.0, 60.0)
	var chart_left := margin + column + gap
	var chart_width := area.x - margin - chart_left
	var chart_height := area.y - top - margin
	var condensed := chart_height < 500.0
	var title_size := mini(52 if condensed else 56, floori(column / 7.0))
	var title_y := top + (7.0 if condensed else clampf((chart_height - 440.0) * 0.34, 8.0, 62.0))
	_title.add_theme_font_size_override("font_size", title_size)
	_intro.add_theme_font_size_override("font_size", 18)
	_place(_title, margin - 2.0, title_y, column + 9.0, title_size * 1.25)
	_place(_intro, margin, title_y + title_size * 1.28, column - 5.0, 76.0)
	var detail_y := title_y + title_size * 1.28 + (77.0 if condensed else 96.0)
	var details_height := 146.0 if condensed else 160.0
	_place_details(Rect2(margin, detail_y, column, details_height), false)
	_place(_entry, margin, detail_y + details_height + 17.0, column, 49.0)
	_place(_caption, margin, detail_y + details_height + 73.0, column, 25.0)
	_caption.visible = detail_y + details_height + 95.0 <= area.y - 5.0
	_place(_chart, chart_left, top, chart_width, chart_height)


func _layout_compact(area: Vector2, margin: float, width: float, top: float) -> void:
	_title.add_theme_font_size_override("font_size", mini(43, floori(width / 7.0)))
	_place(_title, margin - 1.0, top, width, 52.0)
	_intro.add_theme_font_size_override("font_size", 15)
	_place(_intro, margin, top + 52.0, width, 46.0)
	var chart_top := top + 101.0
	var chart_height := maxf(183.0, minf(area.y - chart_top - 226.0, width * 0.84))
	_place(_chart, margin, chart_top, width, chart_height)
	var detail_y := chart_top + chart_height + 12.0
	_place_details(Rect2(margin, detail_y, width, 130.0), true)
	_place(_entry, margin, detail_y + 141.0, width, 48.0)
	_caption.visible = false


func _place_details(bounds: Rect2, compact: bool) -> void:
	var left := bounds.position.x + 15.0
	var top := bounds.position.y + 14.0
	var width := bounds.size.x - 30.0
	_place(_brief_box, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	_place(_detail_icon, left, top + 4.0, 38.0, 38.0)
	_place(_kind, left + 51.0, top, width - 51.0, 20.0)
	_place(_landmark_title, left + 51.0, top + 18.0, width - 51.0, 29.0)
	_landmark_body.add_theme_font_size_override("font_size", 14 if compact else 15)
	_place(_landmark_body, left, top + 53.0, width, bounds.size.y - 70.0)


func _layout_markers() -> void:
	var tiny := _chart.size.x < 550.0
	var scale_value: float = _chart.art_scale()
	var marks: Array[Vector2] = []
	var labels: Array[Rect2] = []
	var chart_end: Vector2 = _chart.position + _chart.size
	for index in _marker_buttons.size():
		var data: Dictionary = LANDMARKS[index]
		var pin := _marker_buttons[index]
		var pin_size := Vector2(maxf(83.0, pin.text.length() * (6.35 if tiny else 7.45) + 19.0), 44.0 if tiny else 40.0)
		var anchor: Vector2 = _chart.position + _chart.point(data.world)
		var offset: Vector2 = data.offset * maxf(scale_value, 0.50)
		if tiny and offset.y < 0:
			offset.y = minf(offset.y, -pin_size.y - 10.0)
		var at := anchor + offset
		at.x = clampf(at.x, _chart.position.x + 5.0, chart_end.x - pin_size.x - 5.0)
		at.y = clampf(at.y, _chart.position.y + 5.0, chart_end.y - pin_size.y - 5.0)
		pin.add_theme_font_size_override("font_size", 12 if tiny else 14)
		_place(pin, at.x, at.y, pin_size.x, pin_size.y)
		marks.append(anchor)
		labels.append(Rect2(at, pin_size))
	_lines.position = Vector2.ZERO
	_lines.size = _root.size
	_lines.defender_point = _chart.position + _chart.point(_defender_world)
	_lines.marks = marks
	_lines.labels = labels
	_lines.queue_redraw()


func _place(node: Control, x: float, y: float, width: float, height: float) -> void:
	node.position = Vector2(x, y)
	node.size = Vector2(width, height)


func _label(label_text: String, text_size: int, color: Color, serif: bool = false) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_font_override("font", _serif if serif else _sans)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(label)
	return label


func _button(label_text: String, text_size: int) -> Button:
	var button := Button.new()
	button.text = label_text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _sans)
	button.add_theme_font_size_override("font_size", text_size)
	_root.add_child(button)
	return button


func _box(color: Color, border: Color, radius: int, thickness: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(radius)
	return style
