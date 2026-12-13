extends Node3D
## The co-op's covered weighhouse, freight sledge and berth markings.
const Sculpt := preload("res://characters/visuals/mesh.gd")
const Human := preload("res://characters/visuals/human.gd")
const WOOD := Color("#937751")
const PALE := Color("#cdb387")
const STEEL := Color("#48565d")
const TEAL := Color("#365955")
const OXIDE := Color("#863e36")
const SNOW := Color("#dfe8e7")
const BRASS := Color("#bb9866")
const BASE := Vector3(-12.85,0.0,12.45)
const COUNTER := BASE + Vector3(0,0,1.72)
const BAY := Vector3(-14.85,0,15.35)
const LANDING := Vector3(-20.05,0,24.05)
var sled := CharacterBody3D.new()
var tow := MeshInstance3D.new()
var oil: Node3D
var sling: Node3D
var shelves: Label3D
var keeper := Human.new()
var _needle: Node3D
var _sound := AudioStreamPlayer3D.new()
var _scrape := 0.0

func _ready() -> void:
	var s := Sculpt.new()
	var shop := Sculpt.joint(self,BASE,"WestCooperative")
	var wood := Sculpt.joint(shop,Vector3.ZERO,"Boardwork")
	for x: float in [-1.94,1.94]:
		for z: float in [-1.06,0.94]:
			s.box(wood,Vector3(x,1.19,z),Vector3(0.15,2.38,0.16),WOOD)
			s.box(shop,Vector3(x,0.21,z),Vector3(0.175,0.20,0.18),STEEL)
		s.taper(wood,Vector3(x,1.78,0.90),Vector3(x,2.38,0.28),0.07,0.07,PALE,4)
		for y: float in [0.35,1.96]:
			s.taper(shop,Vector3(x,y,1.028),Vector3(x,y,1.05),0.026,0.023,STEEL,8)
	for i in 23:
		s.box(wood,Vector3(-1.90+i*0.173,1.1,-1.04),Vector3(0.166,2.15,0.10),WOOD.lightened(0.035*(i%4)))
	for i in 8:
		s.box(wood,Vector3(0,0.79,0.22+i*0.098),Vector3(3.87,0.09,0.094),PALE)
	for y: float in [0.15,0.35,0.55,0.70]:
		s.box(wood,Vector3(0,y,0.93),Vector3(3.76,0.17,0.09),TEAL)
	s.box(shop,Vector3(0,2.47,0.0),Vector3(4.26,0.105,2.56),OXIDE,Vector3(-0.17,0,0))
	for i in 17:
		s.box(shop,Vector3(-2+i*0.25,2.53,0),Vector3(0.032,0.045,2.54),OXIDE.lightened(0.12),Vector3(-0.17,0,0))
	s.box(shop,Vector3(0,2.57,-0.6),Vector3(4.16,0.08,1.22),SNOW,Vector3(-0.17,0,0))
	s.box(wood,Vector3(0,2.29,1.035),Vector3(3.90,0.31,0.12),TEAL)
	_label(shop,"WESTERN  CO-OP",Vector3(0,2.29,1.11),0.0063,Color("#e5d4a8"))
	# A brass weigh scale and a ruled, cloth-bound freight ledger.
	s.box(shop,Vector3(-1.08,0.91,0.6),Vector3(0.61,0.14,0.45),TEAL)
	s.oval(shop,Vector3(-1.08,1.22,0.59),Vector3(0.34,0.34,0.13),BRASS)
	s.oval(shop,Vector3(-1.08,1.22,0.669),Vector3(0.29,0.29,0.025),Color("#ede4cd"))
	for i in 9:
		var a := lerpf(-1.1,1.1,float(i)/8.0)
		s.box(shop,Vector3(-1.08+sin(a)*0.108,1.22+cos(a)*0.108,0.689),Vector3(0.007,0.02,0.009),STEEL,Vector3(0,0,-a))
	_needle = Sculpt.joint(shop,Vector3(-1.08,1.22,0.703),"ScaleNeedle")
	s.box(_needle,Vector3(0,0.053,0),Vector3(0.012,0.108,0.01),OXIDE)
	s.taper(shop,Vector3(-1.08,1.36,0.45),Vector3(-1.08,1.40,0.45),0.22,0.24,STEEL,20)
	s.box(shop,Vector3(0.10,0.86,0.67),Vector3(0.66,0.035,0.35),Color("#402f29"))
	for side: float in [-1,1]:
		s.box(shop,Vector3(0.1+side*0.157,0.886,0.67),Vector3(0.308,0.026,0.33),Color("#e8d7b0"),Vector3(0,0,side*0.035))
		for row in 6:
			s.box(shop,Vector3(0.1+side*0.157,0.904,0.55+row*0.044),Vector3(0.237,0.006,0.004),STEEL)
	s.box(shop,Vector3(1.08,1.35,-0.97),Vector3(1.34,0.70,0.08),STEEL)
	shelves = _label(shop,"FREIGHT\n1 SOL",Vector3(1.08,1.35,-0.90),0.0045,SNOW)
	for index in 3:
		var x := -1.26+0.27*index
		s.taper(shop,Vector3(x,1.32,-0.71),Vector3(x,1.59,-0.71),0.095,0.092,OXIDE.lightened(index*0.05),14)
		s.taper(shop,Vector3(x,1.57,-0.71),Vector3(x,1.61,-0.71),0.096,0.096,BRASS,14)
	s.box(wood,Vector3(-0.99,1.29,-0.69),Vector3(1.63,0.063,0.38),PALE)
	keeper.role = "runner"
	keeper.name = "CoopClerk"
	shop.add_child(keeper)
	keeper.position = Vector3(0.16,0,-0.31)
	keeper.rotation.y = PI
	var warm := OmniLight3D.new()
	shop.add_child(warm)
	warm.position = Vector3(-1.30,1.98,0.69)
	warm.light_color = Color("#ffc388")
	warm.light_energy = 1.7
	warm.omni_range = 4.4
	s.taper(shop,warm.position+Vector3.UP*0.11,warm.position+Vector3.UP*0.19,0.13,0.058,STEEL,12)
	s.taper(shop,warm.position-Vector3.UP*0.13,warm.position-Vector3.UP*0.10,0.10,0.13,STEEL,12)
	for i in 6:
		var rim := Vector3(cos(i*TAU/6)*0.089,0,sin(i*TAU/6)*0.089)
		s.taper(shop,warm.position+rim-Vector3.UP*0.11,warm.position+rim+Vector3.UP*0.115,0.008,0.008,STEEL,5)
	s.glow(shop,warm.position,Vector3(0.115,0.185,0.115),Color("#ffc58b"))
	_solid(shop,Vector3(0,0.40,0.60),Vector3(3.87,0.80,0.74))
	_solid(shop,Vector3(0,1.10,-1.07),Vector3(4.0,2.2,0.12))
	_solid(shop,Vector3(-1.94,1.17,0.0),Vector3(0.16,2.34,2.10))
	_solid(shop,Vector3(1.94,1.17,0.0),Vector3(0.16,2.34,2.10))
	_build_sled(s)
	_build_berth(s)
	s.bake()
	var grain := StandardMaterial3D.new()
	grain.vertex_color_use_as_albedo = true
	grain.albedo_color = Color(1.32,1.32,1.32)
	grain.albedo_texture = preload("res://assets/textures/timber.jpg")
	grain.normal_enabled = true
	grain.normal_texture = preload("res://assets/textures/timber-normal.jpg")
	grain.normal_scale = 0.32
	grain.uv1_triplanar = true
	grain.uv1_scale = Vector3.ONE * 0.6
	grain.roughness = 0.89
	wood.get_node("Mesh").material_override = grain
	sled.get_node("SledgeBoards/Mesh").material_override = grain
	show_load("standard")

func _label(parent: Node3D, value: String, at: Vector3, scale_px: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.font_size = 30
	label.pixel_size = scale_px
	label.outline_size = 0
	label.modulate = color
	label.position = at
	parent.add_child(label)
	return label

func _solid(parent: Node3D, at: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 4
	body.collision_mask = 0
	parent.add_child(body)
	_box_shape(body,dimensions,Vector3.ZERO)

func _box_shape(body: CollisionObject3D, dimensions: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	body.add_child(col)

func _build_sled(s: Sculpt) -> void:
	sled.name = "FreightSledge"
	sled.collision_layer = 4
	sled.collision_mask = 1 | 4
	sled.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(sled)
	sled.position = BAY
	var boards := Sculpt.joint(sled, Vector3.ZERO, "SledgeBoards")
	_box_shape(sled,Vector3(0.84,0.55,1.45),Vector3.UP*0.36)
	for side: float in [-1,1]:
		s.box(sled,Vector3(side*0.36,0.082,0),Vector3(0.075,0.085,1.65),STEEL)
		s.taper(sled,Vector3(side*0.36,0.09,-0.80),Vector3(side*0.36,0.25,-1.02),0.045,0.040,STEEL)
		for z: float in [-0.52,0.48]:
			s.box(sled,Vector3(side*0.36,0.23,z),Vector3(0.08,0.25,0.12),WOOD)
	for i in 8:
		s.box(boards,Vector3(0,0.32,-0.72+i*0.2),Vector3(0.99,0.09,0.18),PALE)
	for i in 4:
		s.box(boards,Vector3(0,0.406+i*0.094,0.20),Vector3(0.83,0.091,0.80),PALE.lightened((i%2)*0.11))
	for i in 5:
		s.box(boards,Vector3(-0.33+i*0.165,0.753,0.20),Vector3(0.156,0.055,0.81),PALE)
	for x in [-0.29,0.29]:
		s.box(sled,Vector3(x,0.574,0.20),Vector3(0.048,0.428,0.82),STEEL)
		for z in [-0.212,0.612]:
			for y in [0.414,0.718]:
				s.oval(sled,Vector3(x,y,z),Vector3(0.025,0.025,0.014),BRASS)
	s.box(sled,Vector3(0,0.599,0.61),Vector3(0.48,0.12,0.012),Color("#516460"))
	_label(sled,"K E S T R E L",Vector3(0,0.60,0.625),0.0018,SNOW)
	oil = Sculpt.joint(sled,Vector3.ZERO,"OilTins")
	for x in [-0.24,0.0,0.24]:
		var tin := Sculpt.joint(oil,Vector3(x,0,0),"OilTin")
		s.box(tin,Vector3(0,0.55,-0.43),Vector3(0.204,0.359,0.313),OXIDE)
		s.box(tin,Vector3(0,0.748,-0.41),Vector3(0.105,0.036,0.06),STEEL)
	sling = Sculpt.joint(sled,Vector3.ZERO,"SlingRolls")
	for i in 3:
		s.taper(sling,Vector3(-0.345,0.44+i*0.09,-0.40),Vector3(0.345,0.44+i*0.09,-0.40),0.104,0.104,TEAL.lightened(i*0.08),14)
	for x in [-0.21,0.21]:
		s.box(sling,Vector3(x,0.57,-0.40),Vector3(0.043,0.365,0.225),BRASS)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.017
	rope.bottom_radius = 0.017
	rope.radial_segments = 6
	rope.rings = 0
	rope.height = 1.0
	var fiber := StandardMaterial3D.new()
	fiber.albedo_color = PALE
	rope.material = fiber
	tow.mesh = rope
	add_child(tow)
	tow.hide()
	sled.add_child(_sound)
	_sound.stream = preload("res://assets/audio/snow_step_a.wav")
	_sound.volume_db = -17.0
	_sound.max_distance = 12.0

func _build_berth(s: Sculpt) -> void:
	var berth := Sculpt.joint(self,LANDING,"FreightMark")
	for x: float in [-1.1,1.1]:
		s.box(berth,Vector3(x,0.023,0),Vector3(0.13,0.039,2.65),PALE)
		for z: float in [-1.23,1.23]:
			s.taper(berth,Vector3(x,-0.06,z),Vector3(x,0.38,z),0.056,0.065,OXIDE)
			s.taper(berth,Vector3(x,0.28,z),Vector3(x,0.34,z),0.065,0.066,SNOW)
	for i in 4:
		s.box(berth,Vector3(0,0.02,-0.84+i*0.56),Vector3(1.81,0.033,0.17),WOOD)

func show_load(kind: String, units := 0) -> void:
	for i in oil.get_child_count():
		oil.get_child(i).visible = i < units
	oil.visible = kind == "lamp_oil"
	sling.visible = kind == "cargo_sling"
	_needle.rotation.z = -0.68 if kind == "lamp_oil" else (0.42 if kind == "cargo_sling" else 0.92)
	keeper.set_pose("work" if kind != "standard" else "idle",0.48)

func rope_to(end: Vector3) -> void:
	var start := sled.to_global(Vector3(0,0.26,-0.76))
	var axis := end-start
	if axis.length_squared() < 0.001:
		tow.hide()
		return
	tow.show()
	tow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(1,axis.length(),1)),(start+end)*0.5)

func runner_noise(distance: float) -> void:
	_scrape += distance
	if _scrape > 1.25:
		_scrape = 0.0
		_sound.pitch_scale = 0.78
		_sound.play()
