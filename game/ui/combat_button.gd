extends Button
## Clicks, keyboard input and touch share the same action ring and hold feedback.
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
		_draw_wood_pause(c, minf(c.x, c.y) - 3.0, active, hover)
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
	draw_circle(c, r, shade, true, -1, true)
	draw_arc(c, r, 0, TAU, 64, Color(ink, 0.92 if primary or hover else 0.54), 1.9 if primary else 1.3, true)
	if primary:
		draw_arc(c, r-6, 0, TAU, 64, Color(ink,0.24), 1.0, true)
	if fill > 0 and (fill < 1 or glyph == "power" or legend == "HOLD"):
		draw_arc(c, r - 3.4, -PI * 0.5, -PI * 0.5 + TAU * fill, 64, tint, 3.1, true)
	var s := r * (0.52 if legend else 0.62)
	if legend:
		c.y -= r * 0.18
	match glyph:
		"compass":
			var axis := Vector2.UP.rotated(bearing)
			var side := axis.orthogonal()
			draw_arc(c,s*0.88,0,TAU,52,Color(ink,0.56),1.1,true)
			for i in 8:
				var tick := Vector2.UP.rotated(i * TAU / 8)
				_line(c,s,tick*0.88,tick*(1.07 if i%2==0 else 0.98),ink,1.6)
			_polygon(c,s,[axis*0.78, side*0.32, Vector2.ZERO, -side*0.32],ink)
			_polygon(c,s,[-axis*0.78, side*0.32, Vector2.ZERO, -side*0.32],Color(ink,0.35))
			draw_circle(c,2.2,Color("#101d28"),true,-1,true)
		"use","supply":
			# A mitten for lifting and carrying, with a separate ribbed cuff.
			var palm := PackedVector2Array()
			for point in [Vector2(-0.33,0.55),Vector2(-0.75,0.0),Vector2(-0.77,-0.20),Vector2(-0.66,-0.28),Vector2(-0.51,-0.23),Vector2(-0.36,-0.06),Vector2(-0.37,-0.52),Vector2(-0.32,-0.7),Vector2(-0.17,-0.82),Vector2(0.08,-0.86),Vector2(0.32,-0.81),Vector2(0.49,-0.66),Vector2(0.54,-0.44),Vector2(0.54,0.16),Vector2(0.36,0.55),Vector2(-0.33,0.55)]:
				palm.append(c+point*s)
			draw_polyline(palm,ink,2.2,true)
			_line(c,s,Vector2(-0.35,0.75),Vector2(0.38,0.75),ink,2.7)
		"sword":
			_polygon(c, s, [Vector2(-0.18,0.24),Vector2(0.51,-0.74),Vector2(0.85,-0.9),Vector2(0.76,-0.45),Vector2(-0.02,0.38)], ink)
			_line(c,s,Vector2(-0.49,0.05),Vector2(0.24,0.64),ink,2.6)
			_line(c,s,Vector2(-0.12,0.33),Vector2(-0.54,0.87),ink,3.7)
		"fire":
			draw_arc(c,s*.52,0,TAU,28,ink,2,true)
			for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				_line(c,s,axis*.36,axis*.95,ink,2.4)
			draw_circle(c,2.2,ink,true,-1,true)
		"reload":
			var ring := r*0.61
			draw_arc(c,ring,-PI*.34,PI*1.42,42,ink,2.5,true)
			_polygon(c,ring,[Vector2(.28,-1.31),Vector2(-.41,-.98),Vector2(.22,-.66)],ink)
			if loads >= 0:
				var px := roundi(r * 0.52)
				draw_string(icon_font,Vector2(0,c.y+px*0.34),str(loads),HORIZONTAL_ALIGNMENT_CENTER,size.x,px,ink)
		"switch":
			for side: float in [1,-1]:
				_line(c,s,Vector2(-.7,side*.34),Vector2(.7,side*.34),ink,2.4)
				var tip := Vector2(side*.75,side*.34)
				_polygon(c,s,[tip,tip-Vector2(side*.39,.27),tip-Vector2(side*.39,-.27)],ink)
		"power":
			_polygon(c,s,[Vector2(0.19,-1.0),Vector2(-0.72,0.14),Vector2(-0.10,0.14),Vector2(-0.30,0.99),Vector2(0.77,-0.22),Vector2(0.12,-0.22)],ink)
		"heal":
			_line(c,s,Vector2(-0.65,0),Vector2(0.65,0),ink,5)
			_line(c,s,Vector2(0,-0.65),Vector2(0,0.65),ink,5)
		"lens":
			draw_arc(c, s*0.64, 0, TAU, 24, ink, 2.2,true)
			draw_arc(c, s*0.42, 0, TAU, 24, ink, 1.2,true)
			_line(c,s,Vector2(-0.2,0.27),Vector2(0.25,-0.30),ink,2)
		"bell":
			draw_arc(c, s*0.51, PI, TAU, 20, ink, 2,true)
			for side: float in [-1,1]:
				_line(c,s,Vector2(side*0.5,0),Vector2(side*0.68,0.45),ink,2)
			_line(c,s,Vector2(-0.68,0.45),Vector2(0.68,0.45),ink,2)
			draw_circle(c+Vector2.DOWN*s*0.62,s*0.12,ink)
		"line":
			draw_arc(c, s*0.42, PI*0.18, TAU+PI*0.10,22,ink,2,true)
			_line(c,s,Vector2(0.35,0.2),Vector2(-0.58,0.82),ink,2)
		"post":
			for x: float in [-0.52,0,0.52]:
				_line(c,s,Vector2(x,-0.65),Vector2(x,0.65),ink,3.5)
			_line(c,s,Vector2(-0.68,0.48),Vector2(0.68,-0.35),ink,3.0)
	if legend:
		var font_size := 12 if r >= 38 else 10
		draw_string(icon_font,Vector2(0,size.y*(0.75 if shortcut_key.is_empty() else 0.69)),legend,HORIZONTAL_ALIGNMENT_CENTER,size.x,font_size,ink)
	if not shortcut_key.is_empty() and (not learned or hover):
		var badge := Vector2(size.x*0.5,size.y - 9)
		var badge_color := ink if active else Color("#0a1924fa")
		draw_circle(badge,10.5,badge_color,true,-1,true)
		draw_arc(badge,10.5,0,TAU,28,Color(ink,0.70),1,true)
		draw_string(icon_font,badge + Vector2(-9,4),shortcut_key,HORIZONTAL_ALIGNMENT_CENTER,18,12,Color("#0a1924") if active else ink)

func _draw_wood_pause(c: Vector2, r: float, pressed: bool, hover: bool) -> void:
	# The rim stays fixed while the wooden face sinks into it.
	draw_circle(c + Vector2.DOWN, r + 1.0, Color("#201611dc"), true, -1, true)
	draw_circle(c, r, Color("#713d23"), true, -1, true)
	var face := c + Vector2.DOWN * (1.0 if pressed else -1.0)
	var rim := Color("#ffde9d") if hover else Color("#dda060")
	draw_circle(face, r - 0.6, rim, true, -1, true)
	draw_arc(face, r - 1.2, PI, TAU - 0.5, 32, Color("#ffe7ba"), 1.15, true)
	draw_circle(face, r - 2.3, Color("#60351e"), true, -1, true)
	var radius := r - 3.2
	draw_circle(face, radius, Color("#ad6032") if hover else Color("#92502b"), true, -1, true)

	# Follow a small knot in the grain. Fade each bend out at the circular edge.
	for row in range(-5, 6):
		var y := row * 0.17
		var span := sqrt(1.0 - y * y)
		var strand := PackedVector2Array()
		for i in 21:
			var t := i * 0.1 - 1.0
			var x := t * span
			var bend := (y + 0.2) * exp(-6.0 * Vector2(x + 0.42, y + 0.2).length_squared())
			var drift := (1.0 - t*t) * (bend + 0.06 * sin(4.0*x + row*0.6))
			strand.append(face + Vector2(x, y + drift) * radius)
		draw_polyline(strand, Color("#ffc17d55") if row % 2 else Color("#42200e66"), 1.1, true)
	if pressed:
		draw_circle(face, radius, Color("#230f0040"), true, -1, true)
	for side: float in [-1, 1]:
		var bar := face + Vector2.RIGHT * side * r * 0.23
		var half := Vector2.UP * r * 0.42
		draw_line(bar + half, bar - half + Vector2.DOWN, Color("#412315"), r * 0.32, true)
		draw_line(bar + half, bar - half, Color("#fff4db"), r * 0.235, true)

func _line(c: Vector2,s: float,a: Vector2,b: Vector2,color: Color,width: float) -> void:
	draw_line(c+a*s,c+b*s,color,width,true)

func _polygon(c: Vector2,s: float, points: Array, color: Color) -> void:
	var vertices := PackedVector2Array()
	for point: Vector2 in points:
		vertices.append(c+point*s)
	draw_colored_polygon(vertices,color)
