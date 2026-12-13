extends Control
## A heading-up view of the gate, river and current threat, clipped to the watch radius.
const Art := preload("res://ui/instruments.gd")
const FENCES := [
	[Vector2(-11.6,10),Vector2(11.6,10)],[Vector2(-11.6,10),Vector2(-11.6,-1.3)],
	[Vector2(-11.6,-6.4),Vector2(-11.6,-10.3)],[Vector2(11.6,10),Vector2(11.6,3.65)],
	[Vector2(11.6,0.35),Vector2(11.6,-10.3)],[Vector2(-11.6,-10.3),Vector2(-5.75,-10.3)],
	[Vector2(-2.85,-10.3),Vector2(11.6,-10.3)]
]
const SHOALS := [Vector2(-48,74),Vector2(-93,128),Vector2(-151,124),Vector2(-109,78)]
const CABINS := [Rect2(-5.4,-10,10.8,6.5),Rect2(6.4,-8,4.7,5.2),Rect2(-11,-9.4,4,5.2),Rect2(2.6,2.1,3.1,2.2)]
var vessel_yaw := 0.0
var sea_marks := PackedVector2Array()
var goal := Vector2.INF
var feet := Vector2.ZERO
var heading := 0.0
var point := Vector2.ZERO
var threat := false
var show_bear := false
var bear := Vector2.ZERO
var bears := PackedVector2Array()
var path := PackedVector2Array()
var center: Vector2
var radius: float
var _lines := PackedVector2Array()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _local(v: Vector2) -> Vector2:
	return (v-feet).rotated(-heading)*(radius/(115.0 if not sea_marks.is_empty() else 28.0))

func _segment(a: Vector2,b: Vector2) -> void:
	var p := _local(a)
	var q := _local(b)
	var v := q-p
	var length := v.length_squared()
	if length < 0.0001:
		return
	var proj := -p.dot(v)/length
	var radicand := (radius-3)*(radius-3) - (p+v*proj).length_squared()
	if radicand <= 0:
		return
	var extent := sqrt(radicand/length)
	var lo := maxf(0,proj-extent)
	var hi := minf(1,proj+extent)
	if hi>lo:
		_lines.append(center+p+v*lo)
		_lines.append(center+p+v*hi)

func _stroke(color: Color, width: float) -> void:
	if _lines.is_empty(): return
	draw_multiline(_lines, color, width, true)
	_lines.clear()

func _draw() -> void:
	center = size*0.5
	radius = size.x*0.48
	Art.paint(self, Art.RADAR, center, Color.WHITE, radius / 41.28, -heading)
	if sea_marks.is_empty():
		for house: Rect2 in CABINS:
			var corners := PackedVector2Array()
			for v in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var p := _local(house.position + house.size*v)
				if p.length() > radius-4: break
				corners.append(center+p)
			if corners.size() == 4:
				draw_colored_polygon(corners,Color("#657a7c"))
		_segment(Vector2(-8,2),Vector2(11,2))
		_segment(Vector2(0,-3),Vector2(0,11))
		_stroke(Color("#cbdecd46"),1.4)
	_segment(Vector2(17,-44),Vector2(17,45))
	_stroke(Color("#336576"),radius*0.22)
	_segment(Vector2(13.1,2),Vector2(22.2,2))
	_stroke(Color("#b8af90"),2)
	for fence: Array in FENCES:
		_segment(fence[0],fence[1])
	_stroke(Color("#a9afa4"),1.6)
	if not sea_marks.is_empty():
		for rock: Vector2 in SHOALS:
			var hazard := _local(rock)
			if hazard.length() < radius-6:
				var tip := center + hazard
				draw_polyline(PackedVector2Array([tip+Vector2(-2,2),tip+Vector2(0,-2),tip+Vector2(2,2),tip+Vector2(-2,2)]),Color("#dc9a81"),1,true)
	for mark in sea_marks:
		var spot := _local(mark)
		if spot.length() < radius - 6:
			draw_arc(center + spot,3,0,TAU,14,Color("#83c9c8"),1.3,true)
	for i in range(1,path.size()):
		_segment(feet if i == 1 else path[i-1],path[i])
	_stroke(Color("#ffd48ec7"),2.0)
	if goal.is_finite():
		var ray := _local(goal)
		var at := center + ray.normalized() * clampf(ray.length(),10.0,radius-6)
		Art.paint(self, Art.GOAL, at)
	elif bears.is_empty() and point.is_finite():
		var marker := center + _local(point).limit_length(radius-5)
		draw_circle(marker,4.5,Color("#1b1820"),true,-1,true)
		draw_circle(marker,3.2,Color("#ff906c") if threat else Color("#f2c477"),true,-1,true)
	for threat_at in bears:
		var blip := center+_local(threat_at).limit_length(radius-5)
		Art.paint(self, Art.BEAR, blip)
	if show_bear:
		var animal := center + _local(bear).limit_length(radius-5)
		Art.paint(self, Art.TARGET, animal)
	var angle := -vessel_yaw-heading if not sea_marks.is_empty() else 0.0
	Art.paint(self, Art.HEADING, center, Color.WHITE, 1.0, angle)
