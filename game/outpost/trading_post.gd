extends RefCounted
## The counter is also the timber pickup. Keep the centre clear for the bundle
## and both approaches open so the player's hand still meets the binding.

static func dress(world, bench: Node3D) -> void:
	var stall: Node3D = world._branch(bench, "TradingPost")
	for side: float in [-1.0,1.0]:
		var x := 0.97*side
		world._box(stall,Vector3(x,1.52,-0.39),Vector3(0.119,2.35,0.14),"wood")
		world._beam(stall,Vector3(x,2.02,-0.39),Vector3(x,2.58,0.55),0.052,"dark")
		world._beam(stall,Vector3(x,2.22,-0.39),Vector3(x*0.51,2.62,-0.39),0.066,"wood")
		for level: float in [1.03,1.92,2.4]:
			world._box(stall,Vector3(x,level,-0.39),Vector3(0.134,0.052,0.152),"iron")
		world._box(stall,Vector3(x,2.64,0),Vector3(0.13,0.12,1.63),"dark")
		world._beam(stall,Vector3(x,2.57,0.15),Vector3(x,2.02,0.15),0.011,"iron")
		world._lantern(stall,Vector3(x,1.84,0.15))
	for n in 7:
		world._box(stall,Vector3(0,2.74,-0.765+0.255*n),Vector3(2.74,0.087,0.254),"dark")
	world._box(stall,Vector3(0,2.837,0),Vector3(2.75,0.14,1.825),"snow")
	for i in 11:
		world._sphere(stall,Vector3(-1.23+i*0.245,2.794,0.875),Vector3(0.23,0.095+0.035*sin(i*1.9),0.052),"snow")
	var sign: Node3D = world._branch(stall,"Sign",Vector3(0,2.36,0.624))
	for side: float in [-1.0,1.0]:
		world._box(sign,Vector3(0,side*0.201,0.026),Vector3(2.36,0.034,0.13),"cut")
		world._box(sign,Vector3(side*1.142,0,0.026),Vector3(0.033,0.383,0.131),"cut")
		for y: float in [-0.123,0.123]:
			world._sphere(sign,Vector3(side*1.052,y,0.074),Vector3.ONE*0.021,"iron")
	world._box(sign,Vector3.ZERO,Vector3(2.361,0.386,0.136),"blue_boards")
	var nameplate := Label3D.new()
	nameplate.text = "TRADING POST"
	nameplate.font_size = 82
	nameplate.pixel_size = 0.00358
	nameplate.modulate = Color("#ffe1a6")
	nameplate.outline_modulate = Color("#1c1814")
	nameplate.outline_size = 9
	nameplate.position = Vector3(0,0,0.078)
	nameplate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sign.add_child(nameplate)
