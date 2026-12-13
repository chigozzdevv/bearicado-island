extends Control
## One world marker matches the gold diamond on the minimap. When the
## destination leaves the view, the marker itself points back towards it.
const INK := Color("#14202d")
const GOLD := Color("#ffc66b")
const LIGHT := Color("#fff0ba")
const HALF := 18.0
var _edge := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * HALF * 2
	hide()

func point_to(camera: Camera3D, world: Vector3, area: Vector2, notice: Control) -> void:
	var local := camera.to_local(world)
	var middle := area * 0.5
	var point: Vector2
	var edge := Vector2.ZERO
	if local.z >= -0.05:
		edge = Vector2.LEFT if local.x < 0 else Vector2.RIGHT
		point = middle + edge * area.x
	else:
		point = camera.unproject_position(world)
		if point.x < HALF or point.x > area.x - HALF:
			edge = Vector2.LEFT if point.x < middle.x else Vector2.RIGHT
		elif point.y < HALF or point.y > area.y - HALF:
			edge = Vector2.UP if point.y < middle.y else Vector2.DOWN
	# Stay clear of the controls in the corners, the aiming dot and the scroll.
	var limit := area.y - 82.0
	if point.x < 220: limit = area.y - 230.0
	if point.x > area.x - 290: limit = area.y - 340.0
	point = point.clamp(Vector2(34,120),Vector2(area.x-34,limit))
	if absf(point.x-middle.x) < 26 and absf(point.y-middle.y) < 30:
		point.y = middle.y-30
	if is_instance_valid(notice) and notice.visible:
		var paper := notice.get_rect().grow(HALF+6.0)
		if paper.has_point(point): point.y = paper.end.y
	position = (point - size*0.5).round()
	if _edge != edge:
		_edge = edge
		queue_redraw()
	show()

func _draw() -> void:
	var center := size*0.5
	if _edge != Vector2.ZERO:
		var side := _edge.orthogonal()
		var tip := PackedVector2Array([center-_edge*6+side*10,center+_edge*5,center-_edge*6-side*10])
		draw_polyline(tip, INK, 8.5, true)
		draw_polyline(tip, GOLD, 4.0, true)
		return
	var diamond := PackedVector2Array([center+Vector2.LEFT*11,center+Vector2.UP*12,
		center+Vector2.RIGHT*11,center+Vector2.DOWN*12,center+Vector2.LEFT*11])
	draw_colored_polygon(diamond.slice(0,4), INK)
	draw_polyline(diamond, INK, 7.5, true)
	draw_polyline(diamond, GOLD, 3.5, true)
	draw_polyline(diamond.slice(0,3), LIGHT, 2.5, true)
	draw_circle(center, 3.5, GOLD, true, -1, true)
