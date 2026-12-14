extends SceneTree
## Exercise real arrivals before and after the local path grid fills in.
const Island := preload("res://outpost/island.tscn")
const Deeds := preload("res://tests/deeds.gd")
const Pack := preload("res://raids/night/pack/pack.gd")
const ORDER := ["river","ridge","harbour","pass","pine","cove","flats","wharf"]
const POSITIONS := {
	"river":Vector3(25,0,-5), "ridge":Vector3(-10,0,18), "harbour":Vector3(-19,0,21),
	"pass":Vector3(-7,0,-16), "pine":Vector3(-18.5,0,-8), "cove":Vector3(23,0,-7),
	"flats":Vector3(4,0,21), "wharf":Vector3(-24.4,0,6)
}
var failures := 0
var count := 0
var probe := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	probe.collision_mask = 1 | 4
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	if not passed:
		if failures<12: print("FAIL ",label)
		failures += 1


func check_bank(pack: Pack, player, spot: Vector3, name: String, units := 4) -> void:
	var space := pack.get_world_3d().direct_space_state
	var camera: Camera3D = player.view_camera()
	var sides: Array[String] = []
	var kinds: Array[String] = []
	for k in units:
		sides.append("gate" if name=="gate" else "river")
		kinds.append(["grizzly","cub","old_red","grizzly","cub"][k])
	for angle in 24:
		player.global_position = spot
		if name=="cove" and angle%2: player.global_position = Vector3(25.72,0,-8.2)
		if name=="ridge" and angle%2: player.global_position = Vector3(-11.45,0,24.7)
		player.set_view(TAU*angle/24.,-.04,true)
		if angle==12 and pack.paths:
			for n in 143: pack.paths.scan(space)
		var used: Array[Vector3] = []
		pack.clear()
		pack.spawn_wave(sides,kinds)
		check(pack.alive()==units,name+" released the whole group")
		for b in pack.bears:
			if b.hp<=0: continue
			count += 1
			var at := b.global_position
			var label := "%s %s at %s" % [name,b.kind,at]
			var ground := pack._entry.ground(space,at)
			check(ground.is_finite() and absf(ground.y-at.y)<.04,label+" has no footing")
			probe.shape = b._shape
			probe.transform = b._body.global_transform
			check(space.intersect_shape(probe,1).is_empty(),label+" blocked by scenery")
			check(at.distance_to(player.position)>5.4,label+" too close")
			var chest := at + Vector3.UP*b.size
			if camera.is_position_in_frustum(chest) and camera.global_position.distance_to(chest)<11.8:
				check(not pack._visible_line(camera.global_position,chest),label+" appeared in view")
			for other in used:
				check(other.distance_to(at)>1.9,label+" shares a starting position")
			used.append(at)
	pack.clear()


func run() -> void:
	var app = Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	var game = app._village
	var player = game._player
	for i in ORDER.size():
		var id: String = ORDER[i]
		if i>0: check(game._expansion.restore(Deeds.profile(ORDER.slice(0,i))),id+" checkpoint")
		game._winter_watch.state.season = maxi(1,i-2)
		game._winter_watch.state.night = [1,2,3,5,4,4,4,4][i]
		game._expansion.quote = {"price":45,"high":50,"low":44,"at":int(Time.get_unix_time_from_system())}
		app._watch("play")
		game.preparation.depart()
		game._begin_night()
		game._night._started = false
		var field = game._night.field
		var pack: Pack = game._night.pack
		for f in 7: await physics_frame
		check_bank(pack,player,POSITIONS[id],id)
		match id:
			"river":
				pack.delivery_safe = true
				check_bank(pack,player,Vector3(16,0,2),"bridge")
				pack.convoy = null
				pack.route_name = "winch"
				check_bank(pack,player,Vector3(18,0,-8),"winch")
				pack.follow_north()
				check_bank(pack,player,Vector3(5,0,-11),"north")
				pack.hunt = false
				pack.route_name = ""
				pack.on_trail = false
				pack.paths = null
				pack.escort = null
				pack.freeze = "storm"
				pack._starts.river = Vector3(25.2,.09,2.03)
				check_bank(pack,player,Vector3(1,0,8.5),"gate",5)
				check_bank(pack,player,Vector3(12,0,2),"ice",5)
			"ridge":
				pack.route_name = "last"
				check_bank(pack,player,Vector3(-3.8,0,14.4),"summit")
			"pine":
				field.complete = true
				check_bank(pack,player,Vector3(-14,0,-9),"planks",5)
			"wharf":
				field.stage = 4
				check_bank(pack,player,Vector3(-26,0,5),"loaders",5)
				field.stage = 5
				check_bank(pack,player,Vector3(-25,0,8),"landing",5)
			"flats":
				field.stage = 5
				check_bank(pack,player,field.GATE,"thaw",5)
		app._leave()
		for idle in 7: await physics_frame
	app.queue_free()
	for idle in 7: await physics_frame
	check(count==1872,"Every bank was visited")
	print("Checked ",count," arrivals, ",failures," failures")
	quit(1 if failures>0 else 0)
