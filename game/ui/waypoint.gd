extends Control
## One world marker matches the gold diamond on the minimap. When the
## destination leaves the view, the marker itself points back towards it.
const INK := Color("#14202d")
const GOLD := Color("#ffc66b")
const LIGHT := Color("#fff0ba")
const HALF := 24.0
var _edge := Vector2.ZERO
var _range := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * HALF * 2
	hide()

func point_to(camera: Camera3D, world: Vector3, area: Vector2, notice: Control) -> void:
	var local := camera.to_local(world)
	_range = local.length()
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
	# Keep the turn cue in peripheral vision, clear of either thumb.
	var limit := area.y - 84.0
	if point.x < 260: limit = area.y - 264.0
	if point.x > area.x - 365: limit = area.y - 395.0
	if edge.x != 0.0: point.y = area.y * 0.40
	point = point.clamp(Vector2(40,120),Vector2(area.x-40,limit))
	if absf(point.x-middle.x) < 34 and absf(point.y-middle.y) < 44:
		point.y = middle.y-48
	if is_instance_valid(notice) and notice.visible:
		var paper := notice.get_rect().grow(HALF+6.0)
		if paper.has_point(point): point.y = paper.end.y
	position = (point - size*0.5).round()
	if _edge != edge:
		_edge = edge
		queue_redraw()
	show()

# Keep the marker off a nearby animal. The map and edge cue stay readable
# even when the direct path to the destination is blocked.
func clear_foreground(camera: Camera3D, pack: Node3D, delta: float) -> void:
	if not visible or not _edge.is_zero_approx():
		self_modulate.a = 1.0
		return
	var ray := camera.project_ray_normal(get_global_rect().get_center())
	var covered: bool = pack.on_target(camera.global_position,ray,minf(_range,5.0),false)
	self_modulate.a = move_toward(self_modulate.a,0. if covered else 1.,delta*(15. if covered else 6.))


func _draw() -> void:
	var center := size*0.5
	if _edge != Vector2.ZERO:
		var angle := _edge.angle()
		for layer in 2:
			var width := 7.0 if layer==0 else 3.4
			draw_arc(center-_edge*13,26,angle-0.65,angle+0.65,20,INK if layer==0 else GOLD,width,true)
		draw_circle(center-_edge*2,6,INK,true,-1,true)
		draw_circle(center-_edge*2,3.5,LIGHT,true,-1,true)
		return
	var diamond := PackedVector2Array([center+Vector2.LEFT*11,center+Vector2.UP*12,
		center+Vector2.RIGHT*11,center+Vector2.DOWN*12,center+Vector2.LEFT*11])
	draw_colored_polygon(diamond.slice(0,4), INK)
	draw_polyline(diamond, INK, 7.5, true)
	draw_polyline(diamond, GOLD, 3.5, true)
	draw_polyline(diamond.slice(0,3), LIGHT, 2.5, true)
	draw_circle(center, 3.5, GOLD, true, -1, true)
