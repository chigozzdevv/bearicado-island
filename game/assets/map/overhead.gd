extends RefCounted
## Orthographic metres about the centre of the island, shared with the atlas baker.
const SIZE := Vector2i(80,70)
const SCALE := 16
const CENTRE := Vector3(2,0,1.5)
const TILT := Vector3(0,57,27)
const ORIGIN := Vector2i(-38,-35)
const AREAS := {
	"pass": Rect2i(-17,-28,15,17),
	"pine": Rect2i(-24,-16,11,14),
	"cove": Rect2i(21,-16,14,13),
	"river": Rect2i(22,-3,13,12),
	"wharf": Rect2i(-35,-5,15,14),
	"ridge": Rect2i(-16,10,12,15),
	"harbour": Rect2i(-26,9,10,15),
	"flats": Rect2i(-3,13,16,14),
}


static func tiles() -> Dictionary:
	var source := {}
	var x := 0
	var y := SIZE.y
	var height := 0
	for id: String in AREAS:
		var region: Rect2i = AREAS[id]
		if x+region.size.x>SIZE.x:
			y += height
			height = 0
			x = 0
		source[id] = Rect2i(Vector2i(x,y)*SCALE,region.size*SCALE)
		x += region.size.x
		height = maxi(height,region.size.y)
	return source
