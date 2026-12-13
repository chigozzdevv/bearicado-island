extends Node3D
## The ice road links the blue loading gantry to the village's amber timber chute.
## Everything here, including the tackle, leaves with the escort encounter.
var _lift: MeshInstance3D
var _arm: Node3D
var _wheel: Node3D
var _eye: Vector3

func build(winter: Node3D, start: Vector3, bank: Vector3) -> void:
	name = "IceRoad"
	# Mark the actual lane as ice underfoot. The tapered ends keep the
	# character controller from hitting the lip of a flat box edge.
	var ice: StaticBody3D = winter._solid(self, Vector3(19.94,0.007,start.z), Vector3(11.22,0.103,4.90))
	ice.set_meta("footing","ice")
	for side: float in [-1,1]:
		var lip: StaticBody3D = winter._solid(self, Vector3(19.94 + side*5.82,0.012,start.z), Vector3(0.54,0.049,4.90))
		lip.rotation.z = -side * 0.13
		lip.set_meta("footing","ice")
	# Village receiving bay. The latch arm only unlocks the final span.
	var bay: Node3D = winter._branch(self,"ReceivingBay",Vector3(bank.x-1.52,0,bank.z))
	for i in 10:
		var plank: MeshInstance3D = winter._box(bay,Vector3(0,0.028,-1.35+0.30*i),Vector3(2.38,0.15,0.284),"pale" if i%3==0 else "wood")
		plank.rotation.y = 0.009 * sin(i*2.4)
	(winter._solid(bay,Vector3(0,0.028,0),Vector3(2.38,0.15,2.97)) as StaticBody3D).set_meta("footing","boards")
	for side: float in [-1,1]:
		var edge := Vector3(0.7,0,side*1.40)
		winter._box(bay,edge+Vector3.UP*1.50,Vector3(0.21,3.14,0.21),"wood")
		winter._solid(bay,edge+Vector3.UP*1.50,Vector3(0.21,3.14,0.21))
		winter._beam(bay,edge+Vector3.UP*1.95,Vector3(0.70,2.96,side*0.52),0.086,"dark")
		winter._box(bay,edge+Vector3.UP*0.26,Vector3(0.25,0.29,0.25),"iron")
		winter._beam(bay,Vector3(0.74,3.05,side*1.84),Vector3(0.74,3.86,0),0.12,"log")
		for finish: String in ["slate","snow"]:
			var roof: MeshInstance3D = winter._box(bay,Vector3(-0.06,3.47+float(finish=="snow")*0.086,side*0.92),
				Vector3(2.68,0.102,2.04),finish)
			roof.rotation.x = side*0.416
	winter._box(bay,Vector3(0.71,3.03,0),Vector3(0.21,0.16,3.52),"wood")
	_light(winter,bay,Vector3(0.72,2.67,0),Color("#ffab61"))
	# Logging bank. The cable, pulley and hook hang over a separate pile,
	# leaving both the sled and the escort's path free.
	var yard: Node3D = winter._branch(self,"Hoist",Vector3(start.x+1.78,0,start.z-2.44))
	for side: float in [-1,1]:
		var foot := Vector3(side*1.68,0,0)
		winter._box(yard,foot+Vector3.UP*2.03,Vector3(0.2,4.07,0.23),"blue_boards")
		winter._solid(yard,foot+Vector3.UP*2.03,Vector3(0.2,4.07,0.23))
		winter._beam(yard,foot+Vector3.UP*2.54,Vector3(side*0.82,3.89,0),0.09,"log")
		winter._beam(yard,foot+Vector3.UP*3.7,Vector3(side*1.68,0,-1.38),0.084,"log")
		winter._box(yard,foot+Vector3.UP*3.76,Vector3(0.25,0.16,0.26),"iron")
		winter._box(yard,foot+Vector3.UP*4.16,Vector3(0.26,0.08,0.3),"snow")
	winter._box(yard,Vector3(0,4,0),Vector3(4.65,0.23,0.28),"blue_boards")
	winter._box(yard,Vector3(0,4.15,0),Vector3(4.73,0.09,0.31),"snow")
	winter._beam(yard,Vector3(0.55,4.12,0.17),Vector3(0.55,2.76,0.17),0.026,"cut")
	winter._beam(yard,Vector3(0.79,4.12,0.17),Vector3(0.79,2.76,0.17),0.026,"cut")
	var pulley: MeshInstance3D = winter._cylinder(yard,Vector3(0.67,2.76,0.17),0.16,0.16,0.13,"iron",16)
	pulley.rotation.x = PI*0.5
	for side: float in [-1,1]:
		winter._beam(yard,Vector3(0.67,2.76,0.17),Vector3(0.67+side*0.72,1.96,0.17),0.024,"cut")
	_light(winter,yard,Vector3(-1.21,3.46,0.22),Color("#a4d9ff"))
	# Broken pressure ridges flank a clear walkable ribbon.
	for i in 21:
		var x := 15.34 + 0.48*i
		var side := -1.0 if i%2 else 1.0
		var z := start.z+side*(2.94+0.56*cos(i*2.37))
		if side > 0 and x<17.2: continue
		var floe: MeshInstance3D = winter._cylinder(self,Vector3(x,0.038,z),0.31,0.39,0.22,"ice",5)
		floe.scale = Vector3(1.0+0.33*sin(i),0.92+0.41*sin(i*1.24),0.76)
		floe.rotation = Vector3(side*0.43,i*2.13,0.24*cos(i))
	# Two painted ice gauges make the changing banks readable in blowing snow.
	for x: float in [17.52,23.61]:
		var post := Vector3(x,0.0,start.z-2.26)
		winter._beam(self,post,post+Vector3.UP*1.32,0.057,"wood")
		for h: float in [0.88,1.11]:
			winter._cylinder(self,post+Vector3.UP*h,0.061,0.061,0.107,"cloth")
		winter._cylinder(self,post+Vector3.UP*1.33,0.065,0.066,0.06,"snow")
		winter._solid(self,post+Vector3.UP*0.66,Vector3(0.11,1.32,0.11))


func _light(winter: Node3D,parent: Node3D,at: Vector3,tint: Color) -> void:
	winter._beam(parent,at+Vector3.UP*0.14,at+Vector3.UP*0.49,0.02,"iron")
	winter._cylinder(parent,at,0.091,0.113,0.29,"core",10)
	for side: float in [-1,1]:
		winter._cylinder(parent,at+Vector3.UP*side*0.166,0.12,0.14,0.058,"iron")
	var glow := OmniLight3D.new()
	glow.position = at
	glow.light_color = tint
	glow.light_energy = 3.6
	glow.omni_range = 5.3
	parent.add_child(glow)


func rig(winter: Node3D, arm: Node3D, control: Node3D) -> void:
	_arm = arm
	# Attach the wheel to the moving control, run cable to a fixed sheave
	# and pay it out to the corner of the ramp as it falls.
	var base := Vector3(14.12,0,-5.11)
	_eye = base + Vector3.UP * 2.72
	winter._beam(self,base,_eye,0.083,"wood")
	winter._solid(self,base+Vector3.UP*1.35,Vector3(0.16,2.7,0.16))
	# Route the cable over the walker's head, then down the guide pole so
	# no chest-high line crosses the only way onto the ice.
	var right := Vector3(14.12,2.72,control.position.z)
	winter._beam(self,right,Vector3(right.x,0,right.z),0.074,"wood")
	winter._solid(self,right*Vector3(1,0.5,1),Vector3(0.15,2.72,0.15))
	winter._beam(self,_eye,right,0.019,"cut")
	winter._beam(self,right,control.position+Vector3.UP*0.76,0.019,"cut")
	for pin: Vector3 in [_eye,right]:
		var sheave: MeshInstance3D = winter._cylinder(self,pin,0.095,0.095,0.06,"iron",12)
		sheave.rotation.z = PI/2
	_wheel = winter._branch(control,"Drum",Vector3.UP*0.76)
	for i in 5:
		var coil: MeshInstance3D = winter._cylinder(_wheel,Vector3(0,0,-0.208+0.083*i),0.184,0.184,0.077,"cut",12)
		coil.rotation.x = PI*0.5
	winter._beam(_wheel,Vector3(-0.21,0,0.18),Vector3(0.21,0,0.18),0.03,"iron")
	_lift = winter._cylinder(self,Vector3.ZERO,0.023,0.023,1.0,"cut")
	lower(0.0)


func lower(weight: float) -> void:
	var anchor := _arm.position+_arm.basis*Vector3(1.47,0.02,0.84)
	_lift.position = 0.5*(_eye+anchor)
	_lift.scale.y = _eye.distance_to(anchor)
	_lift.quaternion = Quaternion(Vector3.UP,_eye.direction_to(anchor))
	_wheel.rotation.z = -TAU*1.24*smoothstep(0.0,1.0,weight)
