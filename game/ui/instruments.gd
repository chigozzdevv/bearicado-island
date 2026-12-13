extends RefCounted
## Source rectangles use the SVG viewBox. The imported texture is twice that size.
const SHEET := preload("res://ui/instruments.svg")

const PAD := Rect2(0,0,176,176)
const KNOB := Rect2(0,176,72,72)
const ENGAGED := Rect2(72,176,72,72)
const ARROWS := [Rect2(448,160,16,16), Rect2(464,160,16,16), Rect2(480,160,16,16), Rect2(496,160,16,16)]
const CROSS := Rect2(144,176,24,24)
const PAW := Rect2(144,200,24,24)
const SOL := Rect2(144,224,24,24)

const RADAR := Rect2(332,108,100,100)
const BEAR := Rect2(448,184,16,16)
const TARGET := Rect2(464,184,16,16)
const GOAL := Rect2(480,184,16,16)
const HEADING := Rect2(496,184,16,16)

const PAUSE := Rect2(444,0,52,52)
const HOVER := Rect2(444,52,52,52)
const PRESSED := Rect2(444,104,52,52)
const DISC := Rect2(176,152,152,152)
const PRIMARY := Rect2(176,0,152,152)
const RING := Rect2(328,0,108,108)
const BADGE := Rect2(128,248,32,32)
const BORDER := Rect2(128,280,32,32)
const NEEDLE := Rect2(320,320,64,64)
const GLYPHS := {
	"sword": Rect2(0,320,64,64), "fire": Rect2(64,320,64,64),
	"reload": Rect2(128,320,64,64), "switch": Rect2(192,320,64,64),
	"compass": Rect2(256,320,64,64), "use": Rect2(384,320,64,64),
	"supply": Rect2(384,320,64,64), "post": Rect2(448,320,64,64),
	"power": Rect2(0,248,64,64), "heal": Rect2(64,248,64,64),
	"lens": Rect2(328,208,64,64), "bell": Rect2(392,208,64,64),
	"line": Rect2(456,208,48,48)
}


static func paint(canvas: CanvasItem, region: Rect2, center: Vector2, tint := Color.WHITE,
		scale := 1.0, angle := 0.0) -> void:
	var size := region.size * scale
	if angle != 0.0:
		canvas.draw_set_transform(center, angle)
		center = Vector2.ZERO
	canvas.draw_texture_rect_region(SHEET, Rect2(center - size * 0.5, size),
		Rect2(region.position * 2.0, region.size * 2.0), tint)
	if angle != 0.0:
		canvas.draw_set_transform(Vector2.ZERO)
