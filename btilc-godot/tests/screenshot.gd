extends SceneTree
## Saves what the game actually draws, for looking at:  godot --path . -s tests/screenshot.gd -- out_dir
## Needs a display (or xvfb); it cannot run with --headless, which draws nothing.

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	var game := root.get_node("Game")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game.fake_input = {"x": 0.0, "y": 0.0}
	await _shot(out + "/0-menu.png", 10)
	game.screen.activate()
	game.screen.move(3)
	await _shot(out + "/0-difficulty.png", 10)
	game.screen.activate()
	await _shot(out + "/1-start.png", 30)
	game.world.place_at_entrance("U07")
	game.fake_input = {"x": 1.0, "y": 0.0}
	await _shot(out + "/2-black-pool.png", 20)
	game.world.mode = "truck"
	game.world.truck = Vector2(1200, 620)
	game.world.truck_dir = 1 if game.world.truck_ok(game.world.truck, 1) else 2
	await _shot(out + "/3-truck.png", 30)
	game.world.place_at_entrance("U08")
	game.world.hold_entrance = ""
	game.fake_input = {"x": 0.0, "y": -1.0}
	await _shot(out + "/4-inside.png", 12)
	for id in ["U07", "U15", "X03"]:
		game.show_interior(game.world.entrance(id))
		game.fake_input = {"x": 0.0, "y": -1.0}
		await _shot(out + "/5-room-%s.png" % id, 40)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
