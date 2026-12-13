extends SceneTree
## Exercise the actual in-game timer and player-facing message without network access.
const Island := preload("res://outpost/island.tscn")
const Feed := preload("res://platform/sol_price.gd")
const Cycle := preload("res://world/island_cycle.gd")
var failures := 0

func _initialize():
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ")+message)

func deliver(feed: Feed, price: float, at: int):
	var quote := {"price":price,"high":50,"low":46,"at":at,"source":"CoinGecko"}
	feed._receive(JSON.stringify(quote).to_utf8_buffer(),true)

func run():
	var app := Island.instantiate()
	root.add_child(app)
	while app._menu.page == "loading": await process_frame
	var game = app._village
	var hud = game._hud
	var prep = game.preparation
	var scroll = prep._scroll
	app._menu._continue_story()
	check(not scroll.visible and hud._change.text == "Offline","Offline play never invents a movement")
	var now := int(Time.get_unix_time_from_system())
	var feed := Feed.new()
	feed.updated.connect(func(quote): game._receive_island({"quote":quote}))
	var calm := {"price":49.4,"high":50,"low":49,"at":now-4,"source":"CoinGecko"}
	feed._receive(JSON.stringify(calm).to_utf8_buffer(),true)
	prep.poll(.016)
	check(not scroll.visible and "$49.40" in hud._market.text,"Calm reading only updates SOL")
	prep.remaining = 4.0
	var low_cover: float = prep._ice
	deliver(feed,47,now-3)
	prep.poll(.016)
	check(scroll.visible and "$47.00" in scroll.message and "SOLdium" in scroll.message and "Ice" in scroll.message and not "RED NIGHT" in scroll.message,"A real drop explains ice and bears without a mode heading")
	check("17 bears" in scroll.message and "Mara" in scroll.message and "+3 bears" in hud._change.text,"The warning names the threatened objective and counts the extra pack")
	check(prep.remaining >= 30 and "6.0%" in hud._change.text,"The player has time to act and the high is used for the percentage")
	prep.poll(.52)
	check(scroll._typed > 0 and scroll._typed < scroll.message.length(),"The warning types gradually")
	var typed: int = scroll._typed
	deliver(feed,47.15,now-2)
	deliver(feed,49,now-4)
	prep.poll(.016)
	check(scroll._typed >= typed and "$47.15" in hud._market.text and "+3 bears" in hud._change.text, "Fresh ticks update the same danger band without restarting the notice or losing the pack change")
	var before: int = scroll._typed
	var at: Vector2 = hud._pause.get_global_rect().get_center()
	var seconds: float = prep.remaining
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = at
		click.global_position = at
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click,true)
	for i in 12: await physics_frame
	check(app._menu.page == "pause" and prep.remaining == seconds, "Clicking the wooden pause button freezes the clock")
	check(scroll._typed == before,"Pausing stops the text reveal")
	app._resume()
	for i in 5: await process_frame
	check(hud._strip.size.x == hud._play.size.x and not hud._condition.get_rect().intersects(scroll.get_rect()),"The top row is full width and clear of the scroll")
	check(hud._health.get_rect().end.x < hud._condition.position.x and hud._market.position.x > hud._condition.get_rect().end.x,"Left, center and right information remain separate")
	prep.poll(4.0)
	check(scroll._typed == scroll.message.length() and scroll.visible,"The whole message remains readable after typing")
	var channel = game.get_node("Winter/FrozenRiver/Channel")
	check(prep._ice > low_cover and is_equal_approx(channel.material_override.get_shader_parameter("ice_cover"), Cycle.ice_cover("red")), "The ice sheet actually grows during the notice")
	prep.poll(5.0)
	check(not scroll.visible, "The same threshold does not repeat")
	deliver(feed,50,now)
	feed.free()
	prep.poll(0.55)
	check(scroll.visible and "thinning" in scroll.message and "24h low" in hud._change.text, "Rebound uses the low and signals the thaw")
	prep.poll(4.0)
	check(is_zero_approx(prep._ice),"The ice recedes on recovery")
	game._expansion.quote.at = now - 901
	prep.poll(0.55)
	check(not scroll.visible and hud._change.text == "Last seen", "Stale quotes clear any market notice")
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)

