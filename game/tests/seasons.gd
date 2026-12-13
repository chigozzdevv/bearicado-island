extends SceneTree
## Economy and continuation across several winters. No real wallet or player saves.
const Land := preload("res://outpost/expansion.gd")
const Winter := preload("res://outpost/winter_watch.gd")
const Profile := preload("res://outpost/profile.gd")
const Cycle := preload("res://world/island_cycle.gd")
const Round := preload("res://raids/night/round.gd")
const Deeds := preload("res://tests/deeds.gd")
const World := preload("res://outpost/winter.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures += int(not ok)

func run() -> void:
	var land := Land.new()
	var winter := Winter.new()
	land.practice_clear("river",12)
	var forged := Deeds.profile(["river"])
	forged.slot = 0
	check(not land.restore(forged) and land.pending_plot()=="river" and Profile.timber()==0,"An unfinished claim holds the map and pays nothing")
	var catalog := ["river","ridge","harbour","pass"]
	var signed := Deeds.profile(catalog)
	check(land.restore(signed) and land.restore(signed) and Profile.timber()==12,"Repeated wallet restores credit the recovered timber once")
	var other := signed.duplicate(true)
	other.playerId="C".repeat(43)
	check(not land.restore(other) and land.owner==signed.playerId,"Another wallet cannot take the saved island")
	land=Land.new()
	check(land.pending_plot()=="river" and land.secured_plots().is_empty(),"A device record grants no land or income")
	land.restore(signed)
	Profile.data().set_value("outpost","timber",40)
	check(Profile.equip("frost")==OK and land.perk()=="","A timber purchase only equips the finish")
	signed.finishes=["frost","ember"]
	land.restore(signed)
	winter.state.night=7
	var spec := Cycle.build(land,winter)
	var kit := Profile.kit_id(spec)
	var balance := Profile.timber()
	check(not kit.is_empty() and Profile.stock(kit)==OK and Profile.stock(kit)==OK and Profile.timber()==balance-18,"One double brace purchase per defense")
	Cycle.equip(spec,{},"calm")
	check(spec.gate_brace==45 and spec.river_brace==20,"Both sides receive twenty extra points on top of the pass")
	var result := Round.new()
	result.configure(spec,6)
	result.phase="rush"
	result.hurt(20)
	result.hurt(20)
	check(result.player_health==70,"The verified Frost finish halves only the first hit")
	Profile.equip("ember")
	check(Cycle.build(land,winter).perk=="ember","Ember is carried into the next encounter")
	result.broken_posts.assign(["river"])
	result._end(true,"")
	check(result.landing_yield==8 and land.record_winter(winter,spec,result,result.landing_yield)==OK and not Profile.stocked(kit),"A breach interrupts only the river income and spends the brace")
	spec=Cycle.build(land,winter)
	check("river" in spec.closed and not spec.landing and not spec.has("timber"),"River income and harbour repair supply are suspended")
	result.configure(spec,6)
	result._end(true,"")
	land.record_winter(winter,spec,result,0)
	check("river" in winter.state.closed,"A relief mission cannot reopen an undefended route")
	spec=Cycle.build(land,winter)
	result.configure(spec,6)
	result._end(true,"")
	land.record_winter(winter,spec,result,0)
	check("river" not in winter.state.closed and Cycle.build(land,winter).timber==9,"An intact river defense restores the next delivery")
	var order := ["pine","cove","flats","wharf"]
	for year in range(2,7):
		winter.state.night = 15
		balance=Profile.timber()
		check(winter.restart()==OK and winter.season()==year and winter.state.night==1 and Profile.timber()==balance,"Season %d retains the island and timber" % year)
		spec=Cycle.build(land,winter)
		check(not spec.has("journey") and not spec.has("route") and spec.wave_sizes.size()==4,"Starter routes stay complete")
		winter.state.night=4
		spec=Cycle.build(land,winter)
		if year<=5:
			var id: String=order[year-2]
			check(spec.get("route")==id and spec.get("relief")==id,"The next district is "+id)
			result.configure(spec,6)
			check(result.hunting and not result.objective_done,"A village defense cannot replace work on site")
			result.objective_done=true
			result._end(true,"")
			check(land.record_winter(winter,spec,result,0)==OK and land.pending_plot()==id and not land.practice_owned(id),"Finishing the work and the defense unlocks only the deed screen")
			Deeds.confirm(land,id)
			catalog.append(id)
			check(land.view().secured_area==621+72*(year-1),"Each verified expansion adds 72 m²")
		else:
			result.configure(spec,6)
			result._end(true,"")
			land.record_winter(winter,spec,result,0)
			check(not spec.has("route") and Profile.timber()==balance+16,"All four additional routes generate timber in season six")
	var fresh := Land.new()
	var install := Winter.new()
	install.state=install._fresh()
	fresh.restore(Deeds.profile(catalog))
	install.reconcile(fresh)
	check(install.season()==5 and fresh.view().secured_area==909,"The same wallet restores every deed and the highest deed season")
	var visits := {}
	for day in range(21000,21008):
		var stamp := day*86400
		fresh.quote={"price":51,"high":52,"low":48,"at":stamp}
		var trip := Cycle.dispatch(fresh,install,stamp)
		if trip.get("kind")=="thaw": visits[trip.site]=true
	check(visits.size()==8 and visits.has_all(catalog),"Thaw expeditions visit every secured parcel over eight days")
	var repeats := {}
	for year in range(6,10):
		install.state.season=year
		for number in [3,9]:
			install.state.night=number
			var watch := Cycle.build(fresh,install)
			if watch.has("relief") and not watch.has("route"): repeats[watch.relief]=true
	check(repeats.size()==4 and repeats.has_all(order),"Later years revisit all four districts without a second deed")
	var world:=World.new()
	root.add_child(world)
	fresh.settle_world(world)
	await physics_frame
	for id in order:
		var site := world.get_node("Settlements/"+id)
		check(site.visible and site.find_children("*","StaticBody3D",true,false).size()>=2,"Built "+id+" with solid structures")
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
