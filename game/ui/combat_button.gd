extends Button
## Clicks, keyboard input and touch share the same action ring and hold feedback.
const Art := preload("res://ui/instruments.gd")
var glyph := "sword":
	set(value):
		if glyph == value: return
		glyph = value
		queue_redraw()
var legend := ""
var shortcut_key := ""
var learned := false
var tint := Color("#f4e5c6")
var fill := 1.0:
	set(value):
		var next := clampf(value, 0.0, 1.0)
		if next != fill:
			fill = next
			queue_redraw()
var icon_font: Font = ThemeDB.fallback_font
var bearing := 0.0:
	set(value):
		if is_equal_approx(bearing,value): return
		bearing = value
		queue_redraw()
var loads := -1:
	set(value):
		if loads == value: return
		loads = value
		accessibility_name = "Reload · %d remaining" % value
		queue_redraw()
var alert := false:
	set(value):
		if alert == value: return
		alert = value
		_pulse = 0.0
		set_process(value and is_visible_in_tree())
		queue_redraw()
var _pulse := 0.0
var _held := false
var key_held := false:
	set(value):
		if key_held == value: return
		key_held = value
		queue_redraw()

func _ready() -> void:
	set_process(false)
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(_set_held.bind(true))
	button_up.connect(_set_held.bind(false))
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	visibility_changed.connect(func():
		set_process(alert and is_visible_in_tree())
		if not is_visible_in_tree():
			_set_held(false)
			key_held = false)
	for style in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())

func _process(delta: float) -> void:
	var frame := floori(_pulse * 18)
	_pulse += delta
	if floori(_pulse * 18) != frame: queue_redraw()

func _set_held(value: bool) -> void:
	_held = value
	queue_redraw()

func _draw() -> void:
	var primary := glyph in ["fire","sword","compass","use","post"]
	var active := (_held or key_held) and not disabled
	var hover := is_hovered() and not disabled and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	var c := size * 0.5
	if glyph == "pause":
		var face := Art.PRESSED if active else (Art.HOVER if hover else Art.PAUSE)
		Art.paint(self, face, c, Color.WHITE, (minf(c.x, c.y) - 3.0) / 21.0)
		return
	var r := minf(c.x, c.y) - (6.0 if active else 3.0)
	var ink := Color(tint, 0.58 if disabled else 1.0)
	var shade := Color("#091822bc") if primary else Color("#091822a8")
	if alert:
		var glow := 0.74 + 0.26 * cos(_pulse * 5.1)
		ink = Color("#ffce76")
		shade = Color("#4c3018e3").lerp(Color("#975c21e8"),glow)
		for band in 3:
			draw_arc(c,r+2.0+band*2,0,TAU,48,Color(ink,glow*(0.54-band*0.16)),3.1,true)
	if active or hover: shade = shade.lerp(Color(tint, 0.94), 0.31 if active else 0.13)
	Art.paint(self, Art.DISC, c, shade, r / 71.0)
	if primary:
		Art.paint(self, Art.PRIMARY, c, Color(ink, 1.0), r / 71.0)
	else:
		Art.paint(self, Art.RING, c, Color(ink, 0.92 if hover else 0.54), r / 48.0)
	if fill > 0 and (fill < 1 or glyph == "power" or legend == "HOLD"):
		draw_arc(c, r - 3.4, -PI * 0.5, -PI * 0.5 + TAU * fill, 64, tint, 3.1, true)
	var s := r * (0.52 if legend else 0.62)
	if legend:
		c.y -= r * 0.18
	if Art.GLYPHS.has(glyph):
		var factor := r * 0.61 / 22.0 if glyph == "reload" else s / 26.0
		Art.paint(self, Art.GLYPHS[glyph], c, ink, factor)
	match glyph:
		"compass":
			Art.paint(self, Art.NEEDLE, c, ink, s / 26.0, bearing)
		"reload":
			if loads >= 0:
				var px := roundi(r * 0.52)
				draw_string(icon_font,Vector2(0,c.y+px*0.34),str(loads),HORIZONTAL_ALIGNMENT_CENTER,size.x,px,ink)

	if legend:
		var font_size := 12 if r >= 38 else 10
		draw_string(icon_font,Vector2(0,size.y*(0.75 if shortcut_key.is_empty() else 0.69)),legend,HORIZONTAL_ALIGNMENT_CENTER,size.x,font_size,ink)
	if not shortcut_key.is_empty() and (not learned or hover):
		var badge := Vector2(size.x*0.5,size.y - 9)
		var badge_color := ink if active else Color("#0a1924fa")
		Art.paint(self, Art.BADGE, badge, badge_color)
		Art.paint(self, Art.BORDER, badge, Color(ink, 0.70))
		draw_string(icon_font,badge + Vector2(-9,4),shortcut_key,HORIZONTAL_ALIGNMENT_CENTER,18,12,Color("#0a1924") if active else ink)
