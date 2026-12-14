extends SceneTree
## Measure the actual trouser shader, in the thigh's coordinate system.
## The old coat fit left a ridge below the hem as the leg moved behind the hip.
const Crew := preload("res://characters/visuals/crew.gd")
const Cast := preload("res://characters/visuals/duties.gd").IDENTITIES
const WIDTH := 288
const HEIGHT := 384
const CENTRE := 165 # Millimetres above the knee, one millimetre per pixel.

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE", "1")
	if DisplayServer.get_name() == "headless":
		print("SKIP Trouser silhouettes need a graphics display")
		quit()
		return
	run.call_deferred()

# As the thigh widens from the knee towards the coat, measure the largest
# inward step from an earlier high point, allowing for small fabric folds.
func ridge(image: Image, centre_x: int) -> int:
	var widest := 0
	var worst := 0
	for height in range(110, 221, 10):
		var row := HEIGHT / 2 + CENTRE - height
		var edge := WIDTH / 2 - 1
		while edge > 0 and image.get_pixel(centre_x + edge, row).a < .5:
			edge -= 1
		if edge < 50 or edge > 130: return WIDTH
		widest = maxi(edge, widest)
		worst = maxi(worst, widest - edge)
	return worst

func run() -> void:
	var panel := SubViewport.new()
	panel.size = Vector2i(2 * WIDTH, HEIGHT)
	panel.own_world_3d = true
	panel.transparent_bg = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	var eye := Camera3D.new()
	panel.add_child(eye)
	eye.set_orthogonal(HEIGHT * .001, .01, 3.0)
	eye.position.z = 1.0
	eye.make_current()
	var views: Array[MeshInstance3D] = []
	for index in 2:
		var view := MeshInstance3D.new()
		panel.add_child(view)
		views.append(view)
	var failed := false
	for id: String in Cast:
		var actor := Crew.new()
		actor.identity = id
		actor.role = Cast[id][0]
		root.add_child(actor)
		actor.set_process(false)
		for i in 2:
			views[i].transform = Transform3D(Basis.IDENTITY, Vector3((i-.5)*WIDTH*.001,Crew.THIGH-CENTRE*.001,0))
		var worst := Vector2i.ZERO
		var samples := [0, 0]
		var support := [false, false]
		var swing := [false, false]
		for speed: float in [3.5, 3.87, 6.65]:
			actor.set_motion(speed)
			actor.set_pose("flee" if speed == 3.87 else "walk")
			for tick in range(-48, 48):
				actor.position.z -= speed / 60.0
				actor._process(1.0 / 60)
				if tick < 0 or tick % 2: continue
				for side in 2:
					var phase := fposmod(actor._cycle + side * .5, 1.0)
					support[side] = support[side] or actor._stride_ankles[side].y < .065
					swing[side] = swing[side] or actor._stride_ankles[side].y > .15
					# After push-off the returning calf can obscure the thigh.
					if phase < .16 or phase > .51 or -actor._knees[side].rotation.x > 1.5: continue
					var leg := actor._legs[side].get_node("Mesh") as MeshInstance3D
					for view in views:
						view.mesh = leg.mesh
						view.material_override = leg.material_override
					views[0].rotation.y = PI * .5
					views[1].rotation.y = PI if side == 0 else 0.
					await process_frame
					RenderingServer.force_draw(false, 1.0 / 60)
					var image := panel.get_texture().get_image()
					worst.x = maxi(worst.x, ridge(image, WIDTH / 2))
					worst.y = maxi(worst.y, ridge(image, 3 * WIDTH / 2))
					samples[side] += 1
		# Inspect the actual calf just above the boot cuff in shin space. A
		# horizontal thigh must not fold the calf back underneath the coat.
		actor.set_motion(0)
		actor.set_pose("injured")
		for tick in 78: actor._process(1.0/60)
		for side in 2:
			var leg := actor._legs[side].get_node("Mesh") as MeshInstance3D
			views[side].mesh = leg.mesh
			views[side].material_override = leg.material_override
			var centre := Vector3((side-.5)*WIDTH*.001,.18,0)
			views[side].transform = Transform3D(Basis(Vector3.UP,PI*.5),centre)*actor._knees[side].transform.affine_inverse()
		await process_frame
		RenderingServer.force_draw(false,1./60)
		var cuffs := panel.get_texture().get_image()
		var intact := true
		for side in 2:
			for dx in [-42,0,42]:
				var column: int = side*WIDTH+WIDTH/2+dx
				intact = intact and cuffs.get_pixel(column,HEIGHT/2).a>.5
		var ok: bool = intact and not support.has(false) and not swing.has(false) and samples.min()>0 and worst.x<=4 and worst.y<=4
		failed = failed or not ok
		print("PASS " if ok else "FAIL ", id, " rear and outer seam (mm) ", worst, " samples ", samples, " cuffs ",intact)
		actor.free()
	panel.queue_free()
	await process_frame
	quit(1 if failed else 0)
