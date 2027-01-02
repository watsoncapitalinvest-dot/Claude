extends SceneTree
## Saves what the underground actually draws:  godot --path . -s tests/shots_under.gd -- out_dir   (needs a display)

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	var game := root.get_node("Game")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game.fake_input = {}
	game.show_under("wing_kong", game.world.entrance("U11"))
	game.under.pos.x = 300.0
	await _shot(out + "/u1-A1.png", 20)
	game.under.pos = Vector2(1150.0, 300.0)
	game.fake_input = {"x": 1.0}
	await _shot(out + "/u2-A2-swim.png", 25)
	game.fake_input = {}
	game.show_under("egg", game.world.entrance("U15"))
	game.under._enter_strip(4, false)
	game.under.pos.x = 330.0
	for i in 400:
		await physics_frame
		if game.under.bosses[0]["state"] == "strike":
			break
	await _shot(out + "/u3-K1-thunder.png", 3)
	game.under._enter_strip(3, false)
	game.under.pos.x = 768.0 + 520.0
	for i in 400:
		await physics_frame
		if game.under.bosses[1]["state"] == "strike":
			break
	await _shot(out + "/u4-J3-lo-pan.png", 3)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
