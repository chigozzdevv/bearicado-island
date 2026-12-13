extends Control

var symbol := ""
var ink := Color.WHITE


func _draw() -> void:
	var side := minf(size.x, size.y)
	draw_set_transform((size - Vector2.ONE * side) * 0.5, 0.0, Vector2.ONE * side / 24.0)
	match symbol:
		"crest":
			_line([Vector2(1,19), Vector2(7,9), Vector2(10,12), Vector2(14,4), Vector2(23,19), Vector2(1,19)], 1.55)
			_line([Vector2(10,12), Vector2(13,10), Vector2(15,12), Vector2(17,9)], 1.1)
			_line([Vector2(5,22), Vector2(19,22)], 1.0)
		"play":
			draw_colored_polygon(PackedVector2Array([Vector2(7,4), Vector2(20,12), Vector2(7,20)]), ink)
		"map":
			_line([Vector2(2,6),Vector2(9,3),Vector2(15,6),Vector2(22,3),Vector2(22,18),Vector2(15,21),Vector2(9,18),Vector2(2,21),Vector2(2,6)],1.6)
			draw_line(Vector2(9,3),Vector2(9,18),ink,1.6,true)
			draw_line(Vector2(15,6),Vector2(15,21),ink,1.6,true)
		"shop":
			_line([Vector2(4,10), Vector2(4,21), Vector2(20,21), Vector2(20,10)], 1.65)
			_line([Vector2(2,9), Vector2(5,4), Vector2(19,4), Vector2(22,9), Vector2(2,9)], 1.65)
			_line([Vector2(9,21),Vector2(9,15),Vector2(14,15),Vector2(14,21)], 1.4)
		"settings":
			for row in 3:
				var y := 5.0 + row * 7.0
				var x := [8.0, 16.0, 11.0][row] as float
				draw_line(Vector2(2,y), Vector2(x-2.8,y), ink, 1.7, true)
				draw_line(Vector2(x+2.8,y), Vector2(22,y), ink, 1.7, true)
				draw_arc(Vector2(x,y), 2.6, 0, TAU, 12, ink, 1.6, true)
		"info":
			draw_arc(Vector2(12,12), 9, 0, TAU, 40, ink, 1.6, true)
			draw_circle(Vector2(12,8), 1.2, ink)
			draw_line(Vector2(12,11),Vector2(12,17),ink,2,true)
		"back":
			_line([Vector2(13,5),Vector2(6,12),Vector2(13,19)], 1.75)
			draw_line(Vector2(6,12),Vector2(22,12),ink,1.75,true)
		"again":
			draw_arc(Vector2(12,13), 7.5, -2.3, 3.2, 24, ink, 1.7, true)
			_line([Vector2(3,2), Vector2(3.5,8.8), Vector2(10,8)], 1.6)
		"home":
			_line([Vector2(2,12), Vector2(12,3), Vector2(22,12)], 1.7)
			_line([Vector2(5,10), Vector2(5,21), Vector2(19,21), Vector2(19,10)], 1.6)
		"live":
			draw_circle(Vector2(12,12), 2.2, ink)
			for radius in [5.6,9.5]:
				draw_arc(Vector2(12,12), radius, -0.95,0.95,14,ink,1.45,true)
				draw_arc(Vector2(12,12), radius, PI-0.95,PI+0.95,14,ink,1.45,true)


func _line(points: Array, width: float) -> void:
	draw_polyline(PackedVector2Array(points), ink, width, true)
