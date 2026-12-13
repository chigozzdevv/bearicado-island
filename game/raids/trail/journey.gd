extends RefCounted
## The offline story has its own checkpoints. Signed expeditions keep their server-issued layout.
const Profile := preload("res://outpost/profile.gd")
const LEGS := {
	"river": ["crossing", "winch", "gate"],
	"ridge": ["lamps", "guide", "last"],
}
const TITLES := {
	"crossing": "The river crossing", "winch": "The broken line", "gate": "South gate",
	"lamps": "The lost patrol", "guide": "The long way home", "last": "Old Red",
}

static func record(id: String) -> Dictionary:
	return Profile.data().get_value("trail", id, {}).duplicate(true)

static func index(id: String) -> int:
	return clampi(int(record(id).get("leg", 0)), 0, LEGS[id].size() - 1)

static func remember(id: String, data: Dictionary) -> Error:
	var save := Profile.data()
	var before := record(id)
	save.set_value("trail", id, data.duplicate(true))
	var status := Profile.persist()
	if status != OK:
		save.set_value("trail", id, before)
	return status

static func prepare(base: Dictionary, replay: bool) -> Dictionary:
	var parcel: String = base.territory
	var progress := record(parcel)
	var step := index(parcel)
	var leg: String = LEGS[parcel][step]
	base.merge({"journey":leg, "leg":step, "replay":replay, "label":TITLES[leg],
		"cargo":int(progress.get("cargo", 12)), "rescued":bool(progress.get("rescued", false)),
		"trail_kills":int(progress.get("kills", 0)), "old_red":false}, true)
	match leg:
		"crossing":
			base.wave_sizes = [3, 4, 3, 4, 4]
			base["river_brace"] = 30 if Profile.data().get_value("landing_practice", "river_brace", false) else 0
		"winch":
			base.wave_sizes = [2, 3, 3, 4]
		"gate":
			base.hunt = false
			base.wave_sizes = [3, 4, 5, 5]
			base.fronts = "both"
			base["gate_brace"] = base.cargo * 5
			base["plan"] = {"gateCrew": 1, "riverCrew": 1, "runners": 0}
			base.timber = 5
		"lamps":
			base.wave_sizes = [3, 4, 4]
		"guide":
			base.wave_sizes = [3, 3, 4, 4]
		"last":
			base.wave_sizes = [3, 4, 3, 3]
			base.old_red = true
	return base

static func checkpoint(spec: Dictionary, result) -> Error:
	return remember(spec.territory, {
		"leg": spec.leg + 1, "kills": spec.trail_kills + result.bears_stopped,
		"cargo": result.cargo_reward if spec.journey == "crossing" else spec.cargo,
		"rescued": spec.journey == "winch" or spec.rescued,
		"stores": spec.get("stores", {}), "conditions": spec.get("conditions", "offline"),
	})

static func stamp(id: String, stage: int) -> String:
	return ("THE CROSSING" if id == "river" else "PINE RIDGE") + "    /    %02d OF %02d" % [stage+1, LEGS[id].size()]
