extends Node3D
signal transmission(speaker: String, message: String)
signal completed(result: Dictionary)

const Human := preload("res://characters/visuals/crew.gd")
const Sculpt := preload("res://characters/visuals/mesh.gd")
const DOCK := Vector3(-21.9, 0, 24.0)
const CLINIC := Vector3(-1.4,0,0.35)
const AMBER := Color("#cea668")
const OAK := Color("#675039")
var stage := "quay"
var history := {}
var _public := false
var _meeting := Vector3.ZERO
var _iven: Node3D
var _runa: Node3D
var _mara: Node3D
var _box: Node3D
var _badge: Node3D
var _light: OmniLight3D
var _end_time := 0.0
var _time := 0.0
var _ending := ""
var _roll := false
var _exhibit: Node3D
var _resolved := false

func configure(records: Dictionary) -> void:
	history = records
	_roll = history.get("pilot",{}).get("watch_roll",false)
	_public = history.get("signal",{}).get("disclosure","private") == "broadcast"
	_meeting = Vector3(4.65,0,5.5) if _public else Vector3(-6.1,0,-1.8)

func _person(role_name: String, at: Vector3) -> Node3D:
	var person := Human.new()
	person.role = role_name
	add_child(person)
	person.position = at
	return person

func begin() -> void:
	_iven = _person("traps",_meeting + Vector3(0.9,0,-0.3))
	_runa = _person("line_tender",_meeting + Vector3(-0.82,0,0.2))
	_mara = _person("runner",CLINIC + Vector3(0,0,-0.9))
	var sculpt := Sculpt.new()
	_box = Sculpt.joint(self,DOCK,"LastClinicDispatch")
	sculpt.box(_box,Vector3(0,0.32,0),Vector3(0.83,0.49,0.49),Color("#6d7165"))
	for x: float in [-0.29,0.29]:
		sculpt.box(_box,Vector3(x,0.33,0),Vector3(0.047,0.51,0.51),Color("#614631"))
	sculpt.box(_box,Vector3(0,0.55,0),Vector3(0.23,0.02,0.23),Color("#e5dec6"))
	sculpt.box(_box,Vector3(0,0.569,0),Vector3(0.15,0.014,0.045),Color("#944331"))
	sculpt.box(_box,Vector3(0,0.57,0),Vector3(0.045,0.014,0.15),Color("#944331"))
	_badge = Sculpt.joint(self,_meeting + Vector3(0,1.13,-0.32),"IvensWatchTag")
	sculpt.box(_badge,Vector3.ZERO,Vector3(0.32,0.19,0.035),AMBER)
	_engrave(_badge,"SOUTH WATCH",Vector3(0,0.047,0.020),0.00068,OAK)
	_engrave(_badge,"IVEN",Vector3(0,-0.025,0.020),0.0013,OAK)
	if _roll:
		_exhibit = Sculpt.joint(self,_meeting + Vector3(0.43,0.8,-0.53),"SalvagedWatchRoll")
		sculpt.box(_exhibit,Vector3(0,-0.38,0),Vector3(0.29,0.8,0.18),OAK)
		sculpt.box(_exhibit,Vector3.ZERO,Vector3(0.46,0.34,0.05),Color("#a57d50"))
		sculpt.box(_exhibit,Vector3(0,0,0.032),Vector3(0.40,0.29,0.018),Color("#d9cbb0"))
		_engrave(_exhibit,"LAST CROSSING\n8 LANDED\nI. VALE",Vector3(0,0,0.046),0.001,Color("#443f33"))
		_exhibit.hide()
	_badge.hide()
	sculpt.bake()
	_light = OmniLight3D.new()
	_light.light_color = Color("#ffc289")
	_light.light_energy = 0.0
	_light.omni_range = 7
	add_child(_light)
	_light.position = CLINIC + Vector3.UP*1.8
	if _public:
		for at: Vector3 in [Vector3(3.0,0,6.25),Vector3(6.1,0,6.15),Vector3(5.1,0,7.25)]:
			var neighbor := _person("runner" if at.x>5.5 else "wall",at)
			neighbor.look_at(Vector3(_meeting.x,at.y,_meeting.z))
	transmission.emit("MARA","One case to the clinic. Runa wants Iven there when she gives her name.")

func _engrave(owner_node: Node3D, words: String, at: Vector3, pixel: float, ink: Color) -> void:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.pixel_size = pixel
	label.font_size = 36
	label.outline_size = 0
	label.modulate = ink
	owner_node.add_child(label)

func entry_position() -> Vector3: return Vector3(-22.0,0.04,22.5)

func destination() -> Vector3:
	if stage == "quay": return DOCK
	if stage == "clinic": return CLINIC
	return _meeting

func objective() -> String:
	return {"quay":"Collect the clinic case","clinic":"Bring the case to Mara","meet":"Hear Runa's testimony","listen":"Hear Iven out","record":"Settle the watch record","done":"The watch remembers"}[stage]

func status() -> String:
	if stage == "quay": return "Western landing"
	if stage == "clinic": return "Island clinic"
	return "Village square" if _public else "Keepers’ porch"

func action(at: Vector3) -> String:
	if at.distance_to(destination()) > 2.5: return ""
	return {"quay":"LIFT CASE","clinic":"DELIVER","meet":"LISTEN","listen":"ASK IVEN"}.get(stage,"")

func interact(at: Vector3) -> bool:
	match action(at):
		"LIFT CASE":
			stage = "clinic"
			_box.hide()
		"DELIVER":
			stage = "meet"
			_box.position = CLINIC + Vector3(0.72,0,0.2)
			_box.show()
			_light.light_energy = 2.1
			_mara.set_pose("interact",0.8)
			var cases := int(history.get("ferry",{}).get("cargo",3))
			transmission.emit("MARA","All three cases. The clinic has enough for the outer cottages too." if cases == 3 else "Two cases. I'll keep the clinic open and send for the rest at daylight.")
		"LISTEN":
			stage = "listen"
			if _exhibit: _exhibit.show()
			_runa.set_pose("interact",0.8)
			transmission.emit("RUNA","The roll you brought back names all eight. That last signature is Iven’s. I cut the crossing loose." if _roll else "I cut the crossing loose. Iven stayed on the line until every bunk was empty. Put my name beside his.")
		"ASK IVEN":
			stage = "record"
			_iven.set_pose("interact",0.6)
			transmission.emit("IVEN","I kept the brass tag all these years. Where does it belong now?")
		_: return false
	return true

func choices() -> PackedStringArray:
	return PackedStringArray(["Return Iven’s watch badge","Enter both names in the village record"]) if stage == "record" else PackedStringArray()

func choose(index: int) -> void:
	if stage != "record" or index not in [0,1]: return
	stage = "done"
	_end_time = 5.2
	_badge.show()
	if index == 0:
		_badge.reparent(_iven,false)
		_badge.position = Vector3(0.16,1.35,-0.19)
		_ending = "The keeper returns"
		transmission.emit("IVEN","Then put me down for the first watch. Runa, will you take the second?")
	else:
		_badge.position = _meeting + Vector3(0,0.9,-0.3)
		for child in _badge.get_children():
			if child is Label3D: child.hide()
		_engrave(_badge,"SOUTH WATCH\nIVEN  •  RUNA",Vector3(0,0,0.022),0.00095,OAK)
		var stake := MeshInstance3D.new()
		var post := BoxMesh.new()
		post.size = Vector3(0.4,1.05,0.10)
		var wood := StandardMaterial3D.new()
		wood.albedo_color = OAK
		post.material = wood
		stake.mesh = post
		add_child(stake)
		stake.position = _badge.position + Vector3(0,-0.38,-0.06)
		_ending = "Two names on the watch"
		transmission.emit("RUNA","For whoever stands here next winter. Let them know that two people held the line.")

func advance(delta: float, player: Node3D) -> void:
	_time += delta
	for actor: Node3D in [_iven,_runa,_mara]:
		var offset := player.global_position - actor.global_position
		if offset.length_squared() < 20 and Vector2(offset.x,offset.z).length_squared()>0.01:
			actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-offset.x,-offset.z),1-exp(-delta*4))
	if stage == "done" and not _resolved:
		_end_time -= delta
		if _end_time <= 0:
			_resolved = true
			completed.emit({"ending":_ending,"public":_public,"register_recovered":_roll})
