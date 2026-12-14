extends SceneTree
## Run through both winter trade routes without a wallet or a player save.
const Expansion := preload("res://outpost/expansion.gd")
const Watch := preload("res://outpost/winter_watch.gd")
const Winter := preload("res://outpost/winter.gd")
const Cycle := preload("res://world/island_cycle.gd")
const Territories := preload("res://world/territories.gd")
const Round := preload("res://raids/night/round.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
	print(("PASS " if condition else "FAIL ") + description)

func run() -> void:
	var land := Expansion.new()
	var winter := Watch.new()
	var world := Winter.new()
	root.add_child(world)
	land.settle_world(world)
	check(not world.has_node("Settlements"),"New winters have no unearned sites")
	for id in ["river", "ridge"]:
		preload("res://tests/deeds.gd").confirm(land,id)
	winter.state.night = 3
	var spec := Cycle.build(land,winter)
	check(spec.get("route") == "harbour" and spec.relief=="harbour","Night 3 takes the player to the harbour")
	var result := Round.new()
	result.configure(spec, 6)
	check(not result.objective_done and result.hunting,"The boat has to be brought in")
	result._end(true,"")
	check(land.record_winter(winter,spec,result,0)==OK and land.secured_plots().size()==2,"Defeating bears without mooring the boat cannot earn the harbour")
	spec = Cycle.build(land,winter)
	check(spec.route == "harbour", "Lost routes return")
	result.configure(spec, 6)
	result.objective_done=true
	result._end(true,"")
	check(land.record_winter(winter,spec,result,0)==OK and spec.get("secured_now")=="harbour","The moored shipment secures the port")
	check(land.selected=="harbour" and land.view().parcel_area==140 and land.practice_can_claim("harbour"),"Port is selected and ready for a deed")
	preload("res://tests/deeds.gd").confirm(land,"harbour")
	spec = Cycle.build(land,winter)
	check(spec.route=="pass" and spec.relief=="pass" and spec.timber==9,"The pass opens at the mountain lift")
	result.configure(spec,9)
	result.objective_done=true
	result._end(true,"")
	var stale := spec.duplicate(true)
	stale.winter_night = 4
	check(land.record_winter(winter,stale,result,0)==ERR_ALREADY_IN_USE and not land.practice_can_claim("pass"),"An expired watch cannot award territory")
	check(land.record_winter(winter,spec,result,0)==OK and land.selected=="pass","The pass is secured on a successful defense")
	preload("res://tests/deeds.gd").confirm(land,"pass")
	spec = Cycle.build(land,winter)
	check(spec.gate_brace==25 and spec.timber==9 and spec.settlements==4 and not spec.has("route"),"Both benefits persist on the next watch")
	land = Expansion.new()
	check(land.view().secured_area==0 and land.view().area==0 and land.deed("pass").is_empty(),"An offline relaunch cannot manufacture wallet deeds")
	check(land.restore(preload("res://tests/deeds.gd").profile(["river","ridge","harbour","pass"])) and land.view().secured_area==621,"The wallet restores the same four territories")
	for id in Territories.WINTER_ROUTES:
		land.selected = id
		check(not land.can_hunt() and not land.can_claim() and land.view().parent_signed,"Daily expeditions stay separate from "+id)
	land.settle_world(world)
	land.settle_world(world)
	await physics_frame
	check(world.get_node("Settlements").get_child_count()==4,"Four settlements appear once")
	for id in land.core_plots():
		var site := world.get_node("Settlements/"+id)
		check(site.visible and site.find_children("*","StaticBody3D",true,false).size()>=2, id+" has solid structures")
	var all_shade: PackedByteArray = world.snow_shade._feet.get_data()
	land.settle_world(world,"ridge")
	check(world.snow_shade._feet.get_data()!=all_shade,"Hiding buildings also removes their contact shade")
	await physics_frame
	await physics_frame
	var office := world.get_node("Settlements/harbour")
	check(not office.visible and office.find_children("*","StaticBody3D",true,false).all(func(body): return body.collision_layer==0),"Replay clears both buildings and collisions from Tova's path")
	land.settle_world(world)
	await physics_frame
	await physics_frame
	check(world.snow_shade._feet.get_data()==all_shade,"Returning sites cast the same shade without accumulating it")
	check(office.visible and office.find_children("*","StaticBody3D",true,false).all(func(body): return body.collision_layer!=0),"Settlement restored for the next watch")
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
