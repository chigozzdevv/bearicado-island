extends RefCounted
## Dock hardware lives on the fixed edge of the pier. The boarding ramp
## pivots over the gap to the moving deck.
const Batch := preload("res://world/scenery/batch.gd")
const HINGE := Vector3(-29.955,.118,9.045)
const CATCH := Vector3(-29.666,.092,7.011)
const POST := Vector3(-29.779,.091,4.228)
const WHEEL := Vector3(.142,.895,0)
const PIN := Vector3(0,.248,.085)
const SPAN := 2.691
const TAR := Color("#373d42")
const ROPE := Color("#d0b680")
const SCALE := Color("#e6d3ac")
const GLASS := Color("#e79539")
const COPPER := Color("#b6753b")
const RED := Color("#ac3b27")
const GREEN := Color("#426255")


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"DockRamp",ramp)
	Batch.mount(parent,palette,"RampLatch",lever)
	Batch.mount(parent,palette,"SlipRope",loop)


static func install(w,site: Node3D) -> void:
	Batch.mount(site,w._materials,"BoardingPost",pier)
	w._solid(site,CATCH+Vector3.UP*.527,Vector3(.32,1.08,.41))
	w._solid(site,POST+Vector3.UP*.427,Vector3(.31,.875,.31))
	# A waist rail blocks the unwalkable edge, with space for the latch.
	w._solid(site,Vector3(-29.971,.392,6.34),Vector3(.15,.83,4.21))


static func pier(g: Batch) -> void:
	for s in [-1,1]:
		var pin := HINGE+Vector3(0,0,.711*s)
		g.pole(pin-Vector3.UP*2.761,pin+Vector3.UP*.136,.165,.141,TAR,9,Batch.WOOD)
		g.pole(pin+Vector3.UP*.133,pin+Vector3.UP*.178,.144,.147,SCALE,9,Batch.SNOW)
		g.board(pin+Vector3.UP*.091,Vector3(.27,.118,.121),"iron")
	for z in [4.26,5.575,6.986,8.35]:
		var stud := Vector3(-30.02,.08,z)
		g.pole(stud,stud+Vector3.UP*.81,.067,.054,TAR,7)
		if z<8.: g.cable(stud+Vector3.UP*.695,stud+Vector3(0,.695,1.36),.065,.024,ROPE,6)
	g.board(CATCH+Vector3.UP*.494,Vector3(.268,.99,.317),"dark")
	g.board(CATCH+Vector3.UP*.962,Vector3(.33,.171,.46),"blue_boards")
	g.board(CATCH+Vector3.UP*1.086,Vector3(.337,.086,.491),"snow")
	for y in [.11,.72]:
		g.board(CATCH+Vector3.UP*y,Vector3(.294,.084,.359),"iron")
	for s in [-1,1]:
		var yoke := CATCH+WHEEL+Vector3(0,0,s*.139)
		g.board(yoke,Vector3(.201,.164,.063),"red_boards")
		g.pole(yoke-Vector3.BACK*.06,yoke+Vector3.BACK*.06,.047,.046,ROPE,6)
	for i in 6:
		var x := HINGE+Vector3(.151,.003,.55-.219*i)
		g.board(x,Vector3(.264,.014,.134),"cloth")
	g.pole(POST,POST+Vector3.UP*.923,.132,.111,TAR,12)
	g.pole(POST+Vector3.UP*.702,POST+Vector3.UP*.831,.116,.118,RED,12)
	g.pole(POST+Vector3.UP*.91,POST+Vector3.UP*.98,.155,.164,TAR,12)
	g.pole(POST+Vector3.UP*.981,POST+Vector3.UP*1.042,.149,.143,COPPER,12)
	g.ring(POST+Vector3.UP*.184,Vector3.UP,.176,.039,ROPE)
	g.ring(POST+Vector3.UP*.26,Vector3.UP,.176,.039,ROPE)


static func ramp(g: Batch) -> void:
	var length := SPAN/14
	for i in 14:
		g.board(Vector3(-(i+.5)*length,-.038,0),Vector3(length-.009,.107,1.29),"pale" if i%4==0 else "wood")
	for s in [-1,1]:
		var root := Vector3(0,.014,s*.659)
		g.board(root+Vector3.LEFT*SPAN*.5,Vector3(SPAN,.146,.086),"red_boards")
		var top := root+Vector3.UP*.864
		g.pole(top,top+Vector3.LEFT*SPAN,.035,.035,TAR,8)
		for j in 4:
			var foot := root+Vector3.LEFT*j*SPAN/3.
			g.pole(foot,foot+Vector3.UP*.87,.033,.031,GREEN,7)
			g.pole(foot+Vector3.UP*.81,foot+Vector3.UP*.89,.042,.045,COPPER,7)
			if j<3:
				g.cable(foot+Vector3.UP*.483,foot+Vector3.LEFT*(SPAN/3.)+Vector3.UP*.483,.082,.021,ROPE,6)
		for x in [.246,.512,2.184,2.45]:
			g.board(Vector3(-x,.026,.55*s),Vector3(.117,.017,.19),"cloth")
	g.pole(Vector3(0,0,-.766),Vector3(0,0,.766),.052,.052,TAR,9)


static func lever(g: Batch) -> void:
	g.pole(Vector3.ZERO,Vector3.UP*.248,.054,.037,TAR)
	g.pole(Vector3(0,.248,-.061),Vector3(0,.248,.189),.057,.05,RED,9,Batch.WOOD)
	g.pole(Vector3(0,.248,.182),Vector3(0,.248,.205),.06,.062,COPPER)


static func loop(g: Batch) -> void:
	for i in 4:
		g.ring(Vector3.UP*i*.048,Vector3.UP,.212,.032,ROPE if i%2 else SCALE)
	g.cable(Vector3(.207,.124,.03),Vector3(.207,.138,-.198),.05,.037,COPPER,6)
	g.cable(Vector3(.208,.018,-.015),Vector3(.182,-.287,.073),.042,.029,ROPE,5)
