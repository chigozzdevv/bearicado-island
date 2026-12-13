extends RefCounted

const RIVER := "river"
const RIDGE := "ridge"
const HARBOUR := "harbour"
const PASS := "pass"

# Winter sites keep the same identities as the wallet's route registry.
const WINTER_ROUTES := [HARBOUR, PASS]
const FRONTIER := ["pine","cove","flats","wharf"]

static func relief_task(id: String) -> String:
	return {"harbour":"Rescue the stranded fisher", "pass":"Restart the forge",
		"ridge":"Light the ridge fires", "river":"Bring medicine across"}.get(id,plot(id).get("objective",""))

static func waves(id: String, returning := false) -> Array:
	if returning and id in WINTER_ROUTES: return [3,3,4]
	match id:
		HARBOUR: return [2,3,3,4]
		PASS: return [3,3,4,4]
		"pine": return [2,3,4]
		"cove": return [2,2,3,3]
		"flats": return [2,3,3,4]
		"wharf": return [2,3,4,3]
	return [3,4,5,4]

static func side(id: String) -> String:
	return str(plot(id).get("side","river" if id==RIVER else "gate"))

const BENEFITS := {
	RIVER: "Bridge held   ·   +12 timber at dawn",
	RIDGE: "Gate held   ·   +8 timber at dawn",
	HARBOUR: "+3 repair timber each night",
	PASS: "+25 gate strength each night",
	"pine":"+4 timber from the woodcutters",
	"cove":"+4 timber from the fish trade",
	"flats":"+4 timber from the salt trade",
	"wharf":"+4 timber from the wharf",
}

const CATALOG_KEY := &"bearicado_territories"


static func catalog() -> Dictionary:
	var session := Engine.get_main_loop()
	if not session.has_meta(CATALOG_KEY):
		var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/territories.json"))
		entries.merge(JSON.parse_string(FileAccess.get_file_as_string("res://world/winter_routes.json")))
		session.set_meta(CATALOG_KEY, entries)
	return session.get_meta(CATALOG_KEY)


static func plot(id: String) -> Dictionary:
	return catalog().get(id, {})


static func title(id: String) -> String:
	# Preserve the original on-chain metadata for the first parcel.
	return "East Bank" if id == RIVER else str(plot(id).get("name", ""))


static func hint(id: String, secured: bool) -> String:
	if secured:
		return BENEFITS.get(id, "")
	if id in FRONTIER: return "Season %d  ·  %s" % [plot(id).season,plot(id).objective]
	if id in WINTER_ROUTES:
		var route := plot(id)
		return "Night %d+   ·   %s" % [route.night, route.objective]
	return "Bring the timber home" if id == RIVER else "Bring the patrol home"


static func area(id: String) -> int:
	var bounds: Array = plot(id).get("bounds", [0, 0, 0, 0])
	return int(bounds[2]) * int(bounds[3])


static func combined_area(owned: Array) -> int:
	var total := 0
	for id: String in catalog():
		if id in owned:
			total += area(id)
	return total


static func position_of(id: String, property: String) -> Vector3:
	var values: Array = plot(id).get(property, [0, 0, 0])
	return Vector3(float(values[0]), float(values[1]), float(values[2]))
