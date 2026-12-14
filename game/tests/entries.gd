extends SceneTree
## Use the touch surface and the live route. No position or aiming overrides
## between starting each checkpoint and finishing its first interaction.
const Island := preload("res://outpost/island.tscn")
const Deeds := preload("res://tests/deeds.gd")
const ORDER := ["river","ridge","harbour","pass","pine","cove","flats","wharf"]
var village
var hud
var pad

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event,true)

func forward(enable: bool) -> void:
	if not enable:
		if pad._move_index==1: touch(1,pad._origin+pad._offset,false)
	elif pad._move_index!=1:
		touch(1,pad._home(),true)
		var drag := InputEventScreenDrag.new()
		drag.index = 1
		drag.relative = Vector2.UP*pad.TRAVEL
		drag.position = pad._origin+drag.relative
		root.push_input(drag,true)

func approach(id: String) -> bool:
	var night = village._night
	var yard = village.preparation
	var used := {}
	var started := -1
	var wait := 0
	for frame in 1300:
		await physics_frame
		if village.session_finished(): break
		if not yard.active:
			if night.convoy and night.round.sled_freed: return true
			if night.field and night.field.stage>0: return true
			if started>=0:
				if frame-started>530: break
				continue
		if night.action.busy or frame<wait:
			forward(false)
			continue
		var stock: bool = yard.active and yard._near in ["timber","stock","bell"] and not used.has(yard._near)
		if stock or (not yard.active and hud._action.visible and not hud._action.disabled):
			forward(false)
			var tap: Vector2 = hud._action.get_global_rect().get_center()
			touch(2,tap,true)
			touch(2,tap,false)
			if not yard.active: started=frame
			else:
				used[yard._near] = true
				wait = frame+90
		else:
			forward(true)
	print(id," stopped at ",village._player.position," ",hud._condition.text)
	return false

func run() -> void:
	root.size=Vector2i(1600,720)
	var app = Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	village=app._village
	hud=village._hud
	pad=hud._touch_pad
	var failed := false
	for i in ORDER.size():
		var id: String = ORDER[i]
		var args := OS.get_cmdline_user_args()
		if "--only" in args and id not in args: continue
		if not village._expansion.restore(Deeds.profile(ORDER.slice(0,i))):
			print("FAIL Could not enter ",id)
			failed=true
			break
		village._winter_watch.state.season=maxi(1,i-2)
		village._winter_watch.state.night=[1,2,3,5,4,4,4,4][i]
		app._watch("play")
		for f in 7: await physics_frame
		var done := await approach(id)
		forward(false)
		failed = failed or not done
		print("PASS" if done else "FAIL"," A forward stick and one tap per task start ",id)
		app._leave()
		for q in 7: await physics_frame
	app.queue_free()
	for i in 4: await physics_frame
	quit(1 if failed else 0)
