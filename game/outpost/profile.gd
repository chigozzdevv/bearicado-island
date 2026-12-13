extends RefCounted
## One local profile is shared by the shop, settings, and all active village sessions.

const SAVE_PATH := "user://outpost.cfg"
const FINISHES := [
	{"id": "steel", "title": "Steel", "cost": 0, "color": Color("#bacbd0")},
	{"id": "frost", "title": "Frost", "cost": 8, "color": Color("#79cae5")},
	{"id": "ember", "title": "Ember", "cost": 12, "color": Color("#f19a61")},
]
const PROFILE_KEY := &"bearicado_profile"


static func data() -> ConfigFile:
	var session := Engine.get_main_loop()
	if session.has_meta(PROFILE_KEY):
		return session.get_meta(PROFILE_KEY)
	var config := ConfigFile.new()
	session.set_meta(PROFILE_KEY, config)
	if OS.get_environment("BEARRICADE_NO_SAVE") == "1":
		return config
	var filename := SAVE_PATH
	if not FileAccess.file_exists(filename) and OS.get_name() == "macOS":
		filename = OS.get_user_data_dir().get_base_dir().path_join("Bearricade/outpost.cfg")
	if FileAccess.file_exists(filename):
		config.load(filename)
	return config


static func persist() -> Error:
	if OS.get_environment("BEARRICADE_NO_SAVE") == "1":
		return OK
	var temporary := SAVE_PATH + ".tmp"
	var saved := data().save(temporary)
	if saved != OK:
		return saved
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(SAVE_PATH))


static func timber() -> int:
	return maxi(0, int(data().get_value("outpost", "timber", 0)))


static func owned(id: String) -> bool:
	return id == "steel" or bool(data().get_value("finishes", id, false))


static func finish() -> String:
	var id := str(data().get_value("equipment", "finish", "steel"))
	for item in FINISHES:
		if item.id == id and owned(id):
			return id
	return "steel"


static func equip(id: String) -> Error:
	for item in FINISHES:
		if item.id != id:
			continue
		var balance := timber()
		var had_finish := owned(id)
		var price: int = 0 if had_finish else item.cost
		if price > balance:
			return ERR_UNAVAILABLE
		var previous := finish()
		data().set_value("outpost", "timber", balance - price)
		data().set_value("finishes", id, true)
		data().set_value("equipment", "finish", id)
		var error := persist()
		if error != OK:
			data().set_value("outpost", "timber", balance)
			data().set_value("finishes", id, had_finish)
			data().set_value("equipment", "finish", previous)
		return error
	return ERR_INVALID_PARAMETER


static func sensitivity() -> float:
	return clampf(float(data().get_value("controls", "sensitivity", 1.0)), 0.4, 2.0)


static func volume() -> float:
	return clampf(float(data().get_value("audio", "volume", 0.85)), 0.0, 1.0)


static func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, volume())))
	AudioServer.set_bus_mute(0, volume() <= 0.0)


const KIT_PRICE := 18

static func kit_id(spec: Dictionary) -> String:
	if spec.get("mode")!="winter" or spec.has("relief") or spec.has("sortie") or spec.has("journey") or not spec.get("island",false):
		return ""
	return "%d/%d" % [spec.get("season",1),spec.get("winter_night",1)]

static func stocked(id: String) -> bool:
	return id!="" and data().get_value("outpost","stocked","")==id

static func stock(id: String) -> Error:
	if id=="": return ERR_INVALID_PARAMETER
	if stocked(id): return OK
	var balance := timber()
	if balance<KIT_PRICE: return ERR_UNAVAILABLE
	var old := str(data().get_value("outpost","stocked",""))
	data().set_value("outpost","stocked",id)
	data().set_value("outpost","timber",balance-KIT_PRICE)
	var result := persist()
	if result!=OK:
		data().set_value("outpost","stocked",old)
		data().set_value("outpost","timber",balance)
	return result


static func reinforce() -> Error:
	if bool(data().get_value("outpost", "gate_reinforced", false)):
		return OK
	var balance := timber()
	if balance < 6:
		return ERR_UNAVAILABLE
	data().set_value("outpost", "timber", balance - 6)
	data().set_value("outpost", "gate_reinforced", true)
	var error := persist()
	if error != OK:
		data().set_value("outpost", "timber", balance)
		data().set_value("outpost", "gate_reinforced", false)
	return error
