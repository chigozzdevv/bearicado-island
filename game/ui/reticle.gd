extends Control

var target := false
var flash := 0.0
var remaining := -1.0
var ring := 0.0
var danger := 0.0
var flanked := false
var threat_angle := 0.0
var damage_angle := 0.0
var urgency := 0.0
var _gate := Vector3.INF
var _bridge := Vector3.INF

func integrity(gate: Vector3,bridge: Vector3) -> void:
	if gate==_gate and bridge==_bridge: return
	_gate = gate
	_bridge = bridge
	queue_redraw()

func _meter(value: Vector3) -> void:
	if not value.is_finite() or value.y<65. or value.y>size.y-36.: return
	if value.x<36. or value.x>size.x-36.: return
	var tone := Color("#e7694e") if value.z<=.30 else Color("#e8b563") if value.z<=.60 else Color("#89cbb9")
	var point := Vector2(value.x-34.,value.y-2.)
	draw_rect(Rect2(point-Vector2(2,2),Vector2(72,8)),Color("#17232b"))
	draw_rect(Rect2(point,Vector2(maxf(1.,roundf(68.*value.z)),4)),tone)

func _process(delta: float) -> void:
	if flash > 0 or danger > 0 or ring > 0:
		ring = maxf(0, ring - delta * 1.42)
		flash = maxf(0, flash-delta*3.3)
		danger = maxf(0, danger-delta*1.5)
		queue_redraw()

func _draw() -> void:
	_meter(_gate)
	_meter(_bridge)
	var c := size * 0.5
	draw_circle(c,3,Color(0.03,0.04,0.04,0.65),true,-1,true)
	draw_circle(c,2,Color("#eeb373") if target else Color("#e8ebde"),true,-1,true)
	if ring > 0:
		var fade := smoothstep(0.0, 0.55, ring)
		draw_arc(c,19,PI*0.23,PI*0.77,24,Color(0.04,0.06,0.08,fade*0.8),4,true)
		draw_arc(c,19,PI*0.23,PI*(0.23+0.54*remaining),24,Color(1.0,0.76,0.39,fade),2.5,true)
	if target or flash > 0:
		var finish := remaining == 0.0 and flash > 0.0
		var tone := Color("#ea784d") if finish else Color("#ffd187")
		tone.a = maxf(flash, 0.58 if target else 0.0)
		for i in 4:
			var v := Vector2.RIGHT.rotated((i+0.5)*PI/2)
			draw_line(c+v*(6+flash*4),c+v*(11+flash*8),tone,3.1 if finish else 2.1,true)
	if danger > 0:
		draw_arc(c,48,damage_angle-PI*.72,damage_angle-PI*.28,30,Color(.13,.04,.02,danger*.65),7,true)
		draw_arc(c,48,damage_angle-PI*.72,damage_angle-PI*.28,30,Color(1.,.33,.16,danger),4,true)
	if flanked:
		var radial := Vector2.UP.rotated(threat_angle)
		var radius := lerpf(83.,72.,urgency)
		var mark := c + radial * radius
		var width := .13 + .09 * urgency
		var center := threat_angle - PI/2
		var tone := Color("#ffd086").lerp(Color("#ff9354"),urgency)
		draw_arc(c,radius,center-width,center+width,16,Color(.06,.04,.03,.77),6,true)
		draw_arc(c,radius,center-width,center+width,16,tone,3,true)
		var wing := radial.orthogonal()*7.
		draw_polyline(PackedVector2Array([mark+wing,mark+radial*8.,mark-wing]),Color(.06,.04,.03,.8),5,true)
		draw_colored_polygon(PackedVector2Array([mark+wing,mark+radial*8.,mark-wing]),tone)
