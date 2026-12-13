extends SceneTree
## Isolated Mac encounter for a person to play. Starts at the usual menu,
## never injects controls and keeps its profile in memory only.
const Island := preload("res://outpost/island.tscn")
const Feed := preload("res://platform/sol_price.gd")
var app
var game

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	start.call_deferred()

func start() -> void:
	root.title="Bearicado Island   ·   Playtest   ·   Simulated SOL"
	app=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	game=app._village
	for child in game.get_children():
		if child is Feed:
			game.remove_child(child)
			child.queue_free()
	game._expansion.quote={"price":47.0,"high":50.0,"low":46.0,"at":int(Time.get_unix_time_from_system())}
	app._menu.update_event(game.live_event())
	process_frame.connect(label_test)
	label_test()
	print("Playtest ready. Simulated SOL, saves disabled.")

func label_test() -> void:
	if not is_instance_valid(game): return
	game._expansion.quote.at=int(Time.get_unix_time_from_system())
	var ticker=app._menu._ticker
	if is_instance_valid(ticker):
		ticker.text="Simulated SOL   $47.00    ▼ 6.0%"
		ticker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ticker.tooltip_text=""
	var hud=game._hud
	if hud._market.visible: hud._market.text="SOL  $47.00   ·   Simulation"
