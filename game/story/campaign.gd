extends Node3D

signal chapter_entered(id: String, restoring: bool)
signal transmission(speaker: String, message: String)
signal concluded
const Profile := preload("res://outpost/profile.gd")
const ORDER := ["signal", "crossing", "provisions", "pilot", "ferry", "hearing"]
const TITLES := ["The Second Light", "North Cut", "The Harbor Tender", "The Pilots’ Lights", "The Night Ferry", "The Names on the Wall"]
const SCRIPTS := {
	"patrol":"res://story/patrol/patrol.gd",
	"signal":"res://story/signal/signal.gd", "crossing":"res://story/crossing/crossing.gd",
	"pilot":"res://story/pilot/pilot.gd", "provisions":"res://story/provisions/provisions.gd", "hearing":"res://story/hearing/hearing.gd"
}
var relief_patrol := false
var id := ""
var active_chapter
var history := {}
var _next := ""
var _started := false
var entering := false

static func saved_chapter() -> String:
	var saved := str(Profile.data().get_value("campaign","chapter",""))
	return saved if saved in ORDER else ""

static func patrol_unlocked() -> bool:
	return not str(Profile.data().get_value("campaign","ending","")).is_empty()

static func title(which: String) -> String:
	if which == "patrol": return "Relief Patrol"
	var index := ORDER.find(which)
	return TITLES[index] if index >= 0 else ""

func begin() -> void:
	if _started: return
	_started = true
	if relief_patrol:
		var profile := Profile.data()
		history = profile.get_value("patrol","origin",profile.get_value("campaign","history",{})).duplicate(true)
		history.serial = maxi(0,int(profile.get_value("patrol","completed",0)))
		history.dispatch = int(history.serial) + 1
		_enter("patrol",true)
		return
	var saved := saved_chapter()
	var records: Variant = Profile.data().get_value("campaign","history",{})
	history = records.duplicate(true) if not saved.is_empty() and records is Dictionary else {}
	if not saved.is_empty():
		for index in ORDER.find(saved):
			var previous: String = ORDER[index]
			if not history.has(previous) or not SCRIPTS.has(previous): continue
			var scenery = load(SCRIPTS[previous]).new()
			add_child(scenery)
			if scenery.has_method("restore_scene"):
				scenery.restore_scene(history[previous])
			elif scenery.has_method("retire"):
				scenery.retire()
	_enter(saved if not saved.is_empty() else "signal", true)

func _enter(which: String, restoring: bool) -> void:
	id = which
	_next = ""
	active_chapter = null
	if SCRIPTS.has(id):
		var resource := load(SCRIPTS[id]) as Script
		active_chapter = resource.new()
		add_child(active_chapter)
		if active_chapter.has_method("configure"):
			active_chapter.configure(history.duplicate(true))
		active_chapter.transmission.connect(func(who: String,line: String): transmission.emit(who,line))
		active_chapter.completed.connect(finish_chapter, CONNECT_ONE_SHOT)
	_save(id)
	entering = true
	if is_instance_valid(active_chapter):
		active_chapter.begin()
	chapter_entered.emit(id, restoring)
	entering = false

func finish_chapter(result: Dictionary) -> void:
	if not _next.is_empty() or id.is_empty(): return
	history[id] = result.duplicate(true)
	if relief_patrol:
		_next = "complete"
		return
	var index := ORDER.find(id)
	_next = str(ORDER[index+1]) if index+1 < ORDER.size() else "complete"

func advance(delta: float, player: Node3D) -> void:
	if not _next.is_empty():
		if is_instance_valid(active_chapter):
			if active_chapter.has_method("retire"):
				active_chapter.retire()
			else:
				remove_child(active_chapter)
				active_chapter.queue_free()
			active_chapter = null
		if _next == "complete":
			id = "complete"
			_next = ""
			_save("")
			concluded.emit()
		else:
			_enter(_next, false)
		return
	if is_instance_valid(active_chapter):
		active_chapter.advance(delta,player)

func _save(checkpoint: String) -> void:
	var profile := Profile.data()
	if relief_patrol:
		if id != "complete": return
		var result: Dictionary = history.get("patrol",{})
		profile.set_value("patrol","completed",history.dispatch)
		profile.set_value("patrol","last",result.duplicate(true))
		profile.set_value("outpost","timber",Profile.timber()+2*int(result.get("deliveries",0)))
		Profile.persist()
		return
	profile.set_value("campaign","chapter",checkpoint)
	profile.set_value("campaign","history",history.duplicate(true))
	if id == "complete":
		profile.set_value("patrol","origin",history.duplicate(true))
		var cases := int(history.get("ferry",{}).get("cargo",0))
		profile.set_value("outpost","timber",Profile.timber()+10+cases*2)
		profile.set_value("story","night_ferry",maxi(cases,int(profile.get_value("story","night_ferry",0))))
		profile.set_value("campaign","ending",history.get("hearing",{}).get("ending","The watch restored"))
	Profile.persist()

func choices() -> PackedStringArray:
	if is_instance_valid(active_chapter) and active_chapter.has_method("choices"):
		return active_chapter.choices()
	return PackedStringArray()

func choose(index: int) -> void:
	if index >= 0 and index < choices().size():
		active_chapter.choose(index)

func entry_position() -> Vector3:
	if is_instance_valid(active_chapter) and active_chapter.has_method("entry_position"):
		return active_chapter.entry_position()
	return {"signal":Vector3(-1.5,0.05,14.0),"provisions":Vector3(-12,0.06,16.3),"crossing":Vector3(10.2,0.08,-11.9),"ferry":Vector3(-15,0.05,16),"hearing":Vector3(-22.4,0.06,23.6)}.get(id, Vector3(-1.5,0.05,14))

func entry_look() -> Vector3:
	if is_instance_valid(active_chapter): return active_chapter.destination()
	return Vector3(-7.4,0,14.65)
