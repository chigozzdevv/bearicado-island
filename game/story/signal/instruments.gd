extends Node3D
## The watch book, signal board and table receiver are physical controls in the village.
const Sculpt := preload("res://characters/visuals/mesh.gd")
const BOOK := preload("res://assets/signal/ledger.jpg")
const COPY := preload("res://assets/signal/carbon.jpg")
const CHART := preload("res://assets/signal/chart.jpg")
const RECEIVER := preload("res://assets/signal/receiver.jpg")
const SCALE := preload("res://assets/signal/scale.jpg")
const TIMBER := preload("res://assets/textures/timber.jpg")
const TIMBER_NORMAL := preload("res://assets/textures/timber-normal.jpg")
const LAMP := Color("#ebaa59")
const BRASS := Color("#ad8a53")
const GREEN := Color("#364e49")
const IRON := Color("#333d42")
const PINE := Color("#866b4e")
const PAPER := Color("#dbd5b6")
const INK := Color("#3a4139")

var desk: Node3D
var wireless: Node3D
var archive_page: Node3D
var archive_sheet: MeshInstance3D
var lamp_arm: Node3D
var lamp_light: SpotLight3D
var pointer: Node3D
var tuning_knob: Node3D
var loop: Node3D
var telltale: MeshInstance3D
var beacon: OmniLight3D
var pen_trace: Node3D
var display: Label3D
var _bulb := StandardMaterial3D.new()
var _page_lift := 0.0
var _opened := false
var _alignment := 0.0
var book_position := Vector3.ZERO
var radio_position := Vector3.ZERO

func build(archive: Vector3, station: Vector3) -> void:
	book_position = archive
	radio_position = station
	var mesh := Sculpt.new()
	desk = Sculpt.joint(self, archive, "BoathouseArchive")
	wireless = Sculpt.joint(self, station, "WirelessBench")
	_workbench(mesh, desk, 1.95)
	_workbench(mesh, wireless, 2.44)
	_weather_hood(mesh)
	_build_archive(mesh)
	_build_wireless(mesh)
	mesh.bake()

func _weather_hood(mesh: Sculpt) -> void:
	# An open-front shelter keeps the scale visible and the aerial feed dry.
	for x: float in [-1.22,1.22]:
		mesh.box(wireless,Vector3(x,1.21,-0.50),Vector3(0.083,2.42,0.09),PINE.darkened(0.2))
		_block(wireless,Vector3(x,1.21,-0.50),Vector3(0.10,2.42,0.10))
		mesh.box(wireless,Vector3(x,2.18,-0.23),Vector3(0.069,0.06,0.76),PINE)
		mesh.taper(wireless,Vector3(x,1.87,-0.50),Vector3(x,2.18,0.02),0.039,0.039,PINE.darkened(0.17),4)
	for i in 9:
		mesh.box(wireless,Vector3((i-4)*0.31,2.34,-0.24),Vector3(0.32,0.057,1.01),GREEN.darkened(0.26+(i%3)*0.025),Vector3(0.10,0,0))
		mesh.box(wireless,Vector3((i-4)*0.31-0.144,2.375,-0.24),Vector3(0.024,0.035,1.01),IRON,Vector3(0.10,0,0))
	mesh.taper(wireless,Vector3(0.51,2.20,-0.10),Vector3(0.51,2.31,-0.10),0.13,0.047,GREEN,16)
	mesh.glow(wireless,Vector3(0.51,2.19,-0.10),Vector3(0.10,0.014,0.098),Color("#ffce80"))
	var lamp:=OmniLight3D.new()
	lamp.position=Vector3(0.51,2.10,-0.08)
	lamp.light_color=Color("#ffc48b")
	lamp.light_energy=0.59
	lamp.omni_range=2.60
	wireless.add_child(lamp)
	var base:=Vector3(1.44,0,-0.68)
	mesh.taper(wireless,base,base+Vector3.UP*4.38,0.082,0.038,PINE,12)
	_block(wireless,base+Vector3.UP*2.18,Vector3(0.13,4.36,0.13))
	mesh.taper(wireless,base+Vector3(-0.38,3.88,0),base+Vector3(0.38,3.88,0),0.037,0.037,IRON,8)
	for x: float in [-0.31,0.31]:
		for i in 3:
			mesh.taper(wireless,base+Vector3(x,3.89+i*0.055,0),base+Vector3(x,3.92+i*0.055,0),0.055,0.043,PAPER,9)
	var path: Array[Vector3]=[base+Vector3(-0.31,4.03,0),Vector3(0.32,3.16,-0.50),Vector3(-1.22,2.44,-0.52)]
	mesh.strand(wireless,path,0.006,IRON)
	mesh.strand(wireless,[Vector3(-1.22,2.44,-0.52),Vector3(-1.17,1.12,-0.53),Vector3(0.34,1.11,-0.26)],0.013,IRON)

func _workbench(mesh: Sculpt, parent: Node3D, width: float) -> void:
	for z in [-0.24, 0.24]:
		for x: float in [-1,1]:
			var at := Vector3(x * (width * 0.5 - 0.09), 0.5, z)
			mesh.box(parent,at,Vector3(0.12,1.0,0.12),PINE.darkened(0.23))
			mesh.box(parent,at + Vector3.DOWN*0.40,Vector3(0.14,0.09,0.14),IRON)
		mesh.box(parent,Vector3(0,0.71,z),Vector3(width-0.1,0.16,0.072),PINE.darkened(0.15))
	for i in 5:
		var z := (i-2)*0.147
		var plank:=MeshInstance3D.new()
		var timber:=BoxMesh.new()
		timber.size=Vector3(width+0.045,0.095,0.143)
		var oil:=StandardMaterial3D.new()
		oil.albedo_texture=TIMBER
		oil.albedo_color=Color("#a8947c").darkened((i%3)*0.035)
		oil.normal_enabled=true
		oil.normal_texture=TIMBER_NORMAL
		oil.normal_scale=0.52
		oil.roughness=0.83
		oil.uv1_scale=Vector3(width/1.65,0.20,1)
		oil.uv1_offset=Vector3(0.037*i,0.135*i,0)
		timber.material=oil
		plank.mesh=timber
		plank.position=Vector3(0,1.025,z)
		parent.add_child(plank)
		for x: float in [-1,1]:
			mesh.taper(parent,Vector3(x*(width*0.5-0.11),1.069,z),Vector3(x*(width*0.5-0.11),1.075,z),0.009,0.009,IRON,5)
	_block(parent,Vector3.UP*0.54,Vector3(width,1.08,0.72))

func _block(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 4
	var bounds := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	bounds.shape = shape
	bounds.position = at
	body.add_child(bounds)
	parent.add_child(body)

func _photo(parent: Node3D, at: Vector3, size: Vector2, art: Texture2D, angle := 0.0) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = size
	var material := StandardMaterial3D.new()
	material.albedo_texture = art
	material.roughness = 0.95
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material = material
	surface.mesh = sheet
	surface.rotation.x = angle
	surface.position = at
	parent.add_child(surface)
	return surface

func _build_archive(mesh: Sculpt) -> void:
	mesh.box(desk,Vector3(-0.03,1.114,0),Vector3(1.34,0.072,0.76),Color("#4e3e35"))
	mesh.box(desk,Vector3(-0.04,1.154,0),Vector3(1.25,0.032,0.716),PAPER)
	archive_sheet = _photo(desk,Vector3(-0.04,1.178,0),Vector2(1.23,0.708),COPY)
	archive_page = Sculpt.joint(desk,Vector3(-0.66,1.181,0),"InquirySheet")
	_photo(archive_page,Vector3(0.62,0.003,0),Vector2(1.24,0.712),BOOK)
	mesh.taper(desk,Vector3(-0.68,1.175,-0.36),Vector3(-0.68,1.175,0.36),0.033,0.033,BRASS)
	lamp_arm = Sculpt.joint(desk,Vector3(0.80,1.07,-0.26),"InspectionLamp")
	mesh.taper(lamp_arm,Vector3.ZERO,Vector3.UP*0.065,0.13,0.14,IRON,16)
	mesh.strand(lamp_arm,[Vector3(0,0.05,0),Vector3(0,0.35,0),Vector3(-0.09,0.46,0),Vector3(-0.19,0.46,0)],0.016,BRASS)
	mesh.taper(lamp_arm,Vector3(-0.19,0.32,0),Vector3(-0.19,0.46,0),0.117,0.046,GREEN,16)
	mesh.glow(lamp_arm,Vector3(-0.19,0.318,0),Vector3(0.128,0.013,0.111),LAMP)
	lamp_light = SpotLight3D.new()
	lamp_arm.add_child(lamp_light)
	lamp_light.position = Vector3(-0.19,0.31,0)
	lamp_light.rotation_degrees = Vector3(-56,68,0)
	lamp_light.light_color = Color("#ffd8a9")
	lamp_light.light_energy = 1.4
	lamp_light.spot_angle = 59
	lamp_light.spot_range = 2.6
	for i in 4:
		mesh.box(desk,Vector3(-0.78,1.10+i*0.043,0),Vector3(0.23,0.033,0.43),[GREEN,IRON,PINE,BRASS][i],Vector3(0,0.04*i,0))

func _text(parent: Node3D, at: Vector3, content: String, pixel: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font_size = 36
	label.pixel_size = pixel
	label.text=content
	label.outline_size=0
	label.modulate=color
	label.position=at
	parent.add_child(label)
	return label

func _build_wireless(mesh: Sculpt) -> void:
	var board := Sculpt.joint(wireless,Vector3(-0.52,1.60,-0.22),"SignalRegister")
	board.rotation.x = -0.12
	mesh.box(board,Vector3.ZERO,Vector3(1.12,0.81,0.060),PINE.darkened(0.30))
	_photo(board,Vector3(0,0,0.034),Vector2(1.055,0.746),CHART,PI/2)
	pen_trace = Sculpt.joint(board,Vector3(-0.171,0.077,0.044),"SelectedStation")
	for i in 16:
		var a := Vector3(cos(TAU*i/16)*0.037,sin(TAU*i/16)*0.037,0)
		var b := Vector3(cos(TAU*(i+1)/16)*0.037,sin(TAU*(i+1)/16)*0.037,0)
		mesh.taper(pen_trace,a,b,0.003,0.003,Color("#b94734"),5)
	pen_trace.hide()
	var rx := Sculpt.joint(wireless,Vector3(0.54,1.08,0.06),"ValveReceiver")
	mesh.box(rx,Vector3(0,0.285,0),Vector3(0.95,0.56,0.46),GREEN)
	mesh.box(rx,Vector3(0,0.29,0.241),Vector3(0.89,0.51,0.026),IRON)
	_photo(rx,Vector3(0,0.29,0.256),Vector2(0.875,0.501),RECEIVER,PI/2)
	mesh.box(rx,Vector3(-0.027,0.35,0.263),Vector3(0.72,0.13,0.019),BRASS.darkened(0.45))
	_photo(rx,Vector3(-0.027,0.35,0.275),Vector2(0.70,0.117),SCALE,PI/2)
	pointer=Sculpt.joint(rx,Vector3(-0.32,0.35,0.285),"ScaleNeedle")
	mesh.box(pointer,Vector3.ZERO,Vector3(0.010,0.119,0.012),Color("#b33126"))
	tuning_knob = Sculpt.joint(rx,Vector3(0.235,0.155,0.26),"TuningKnob")
	mesh.taper(tuning_knob,Vector3.ZERO,Vector3.BACK*0.092,0.102,0.095,Color("#423b35"),22)
	for i in 16:
		var theta := TAU*i/16
		var shift := Vector3(cos(theta)*0.096,sin(theta)*0.096,0)
		mesh.taper(tuning_knob,shift,shift+Vector3.BACK*0.074,0.009,0.007,BRASS.darkened(0.45),5)
	mesh.box(tuning_knob,Vector3(0,0.055,0.096),Vector3(0.011,0.049,0.011),PAPER)
	for x: float in [-0.44,0.44]:
		mesh.box(rx,Vector3(x,0.017,0.13),Vector3(0.063,0.035,0.14),Color("#322d29"))
		mesh.box(rx,Vector3(x,0.017,-0.13),Vector3(0.063,0.035,0.14),Color("#322d29"))
		mesh.box(rx,Vector3(x,0.535,0.0),Vector3(0.043,0.052,0.45),IRON)
	# Enamelled receiver chassis and a leather handle anchored in two brass loops.
	for z: float in [-0.16,0.16]:
		mesh.box(rx,Vector3(0.481,0.33,z),Vector3(0.025,0.064,0.055),BRASS)
	mesh.strand(rx,[Vector3(0.489,0.33,-0.16),Vector3(0.543,0.33,-0.10),Vector3(0.549,0.33,0.10),Vector3(0.489,0.33,0.16)],0.021,Color("#74563a"))
	for i in 15:
		mesh.box(rx,Vector3(-0.31+i*0.041,0.568,-0.045),Vector3(0.012,0.007,0.147),IRON.darkened(0.44))
	display=_text(rx,Vector3(-0.023,0.155,0.276),"03",0.0017,Color("#e6ce97"))
	for x in [-0.41,0.41]:
		for y in [0.065,0.499]:
			mesh.taper(rx,Vector3(x,y,0.248),Vector3(x,y,0.272),0.012,0.012,BRASS,8)
	loop=Sculpt.joint(rx,Vector3(-0.14,0.59,-0.066),"LoopAerial")
	for ring in 4:
		var corners: Array[Vector3]=[]
		var radius:=0.31-ring*0.018
		for i in 5:
			corners.append(Vector3(sin(i*PI/2)*radius,0.35+cos(i*PI/2)*radius,0))
		mesh.strand(loop,corners,0.007,Color("#a46d45"))
	mesh.taper(loop,Vector3.ZERO,Vector3.UP*0.68,0.018,0.013,PINE)
	mesh.taper(loop,Vector3(-0.30,0.35,0),Vector3(0.30,0.35,0),0.014,0.011,PINE)
	telltale=MeshInstance3D.new()
	var glass:=SphereMesh.new()
	glass.radius=0.023
	glass.height=0.046
	telltale.mesh=glass
	_bulb.albedo_color=Color("#665542")
	_bulb.emission_enabled=true
	telltale.material_override=_bulb
	telltale.position=Vector3(0.403,0.409,0.269)
	rx.add_child(telltale)
	beacon=OmniLight3D.new()
	beacon.position=Vector3(0,0.35,0.3)
	beacon.light_color=Color("#e99b50")
	beacon.omni_range=1.6
	rx.add_child(beacon)

func opened(value: bool) -> void:
	_opened=value
	
func reveal_chart() -> void:
	pen_trace.show()

func signal_level(mark: int, strength: float, amplitude: float) -> void:
	pointer.position.x=-0.32+(mark-1)*0.052
	tuning_knob.rotation.z=-0.38*(mark-1)
	loop.rotation.y=0.13*(mark-7)
	display.text="%02d" % mark
	var wet := clampf(amplitude*strength,0,1)
	_bulb.emission=Color("#ffa847")*wet*2.5
	beacon.light_energy=wet*0.29

func advance(delta: float, alignment: float) -> void:
	_page_lift=move_toward(_page_lift,1.0 if _opened else 0.0,delta*2.0)
	archive_page.rotation.z=smoothstep(0.0,1.0,_page_lift)*1.84
	_alignment=lerpf(_alignment,alignment,1-exp(-5.0*delta))
	lamp_arm.rotation.y=-0.75+_alignment*1.13
	var print_face := archive_sheet.mesh.surface_get_material(0) as StandardMaterial3D
	print_face.albedo_color = Color("#78715c").lerp(Color.WHITE,_alignment)
