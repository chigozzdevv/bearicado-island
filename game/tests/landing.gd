extends "res://tests/site_rules.gd"
## Leave the keeper on the jetty and watch the pack choose whether
## to intercept the runner or cut off the return along the bank.
const Pack := preload("res://raids/night/pack/pack.gd")
const DT := 1./60.

func run() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	app=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	game=app._village
	menu=app._menu
	check(game._expansion.restore(Deeds.profile(["river","ridge"])),"The harbour opens after the ridge")
	game._winter_watch.state.season=1
	game._winter_watch.state.night=3
	app._watch("play")
	game.preparation.remaining=.001
	for frame in 114: await physics_frame
	var night=game._night
	check(night.district=="harbour" and night.pack.worksite!=null,"The medicine boat is due")
	if night.district!="harbour":
		await finish()
		return
	night._started=false
	night.round.phase="rush"
	var crew=night.field.runner
	var player=game._player
	var pack: Pack = night.pack
	pack.clear()
	var site=night.field
	site.stage=4
	site.cargo=Vector3.INF
	crew.person.visible=true
	crew.person.position=crew.STOP
	crew._reached=true
	player.position=Vector3(-21.86,-.61,28.96)
	pack.spawn_wave(["river","river"],["cub","grizzly"])
	var left=pack.bears[0]
	var right=pack.bears[1]
	left.position=crew.STOP+Vector3.RIGHT*1.78
	right.position=site.BANK[3]
	right.face(Vector3.LEFT,TAU)
	var travel:=0.
	var chase:=false
	var warning:=false
	var first:=0.
	for i in 168:
		await physics_frame
		var previous: Vector3=right.position
		night.danger.update(night,DT)
		pack.advance(DT,player,{})
		travel+=right.position.distance_to(previous)
		if pack._chaser==left.id: chase=true
		if night.danger.warning.contains(crew.person.identity): warning=true
		if first==0. and night.round.escort_health<100: first=i*DT
	check(chase and warning and first>.6 and first<2.1, "The runner can be protected before the first hit (%.2fs)" % first)
	check(travel>1.7 and right.position.z<24.15, "The other bear patrols the bank while the case descends (%.1fm)" % travel)
	check(night.round.escort_health>=70 and night.round.player_health==100, "The pair gives the keeper room to respond from the pier")
	await finish()
