extends SceneTree
## Saves what the opening draws:  godot --path . -s tests/shots_surface.gd -- out_dir   (needs a display)

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	var game: Node = root.get_node("Game")
	root.add_child(load("res://main.tscn").instantiate())
	game.fake_input = {}
	game.new_game("med")
	await _shot(out + "/s1-market-line.png", 20)
	game.talk = []
	game._show_talk()
	game.fake_input = {"x": 0.0, "y": 1.0}
	await _shot(out + "/s2-wang-follows.png", 50)
	game.fake_input = {}
	game.world.place_at_entrance("X03")
	game.show_world()
	await _shot(out + "/s3-marker.png", 20)
	game.show_interior(game.world.entrance("X03"))
	for to in [Vector2(290, 455), Vector2(290, 215)]:
		for i in 400:
			var r: RoomLogic = game.screen.logic
			if r.pos.distance_to(to) < 6.0 or r.brawl.phase != "idle":
				break
			var d: Vector2 = to - r.pos
			game.fake_input = {"x": signf(d.x) if absf(d.x) > 4.0 else 0.0, "y": signf(d.y) if absf(d.y) > 4.0 else 0.0}
			await physics_frame
	game.fake_input = {}
	await _shot(out + "/s4-ambush.png", 75)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
