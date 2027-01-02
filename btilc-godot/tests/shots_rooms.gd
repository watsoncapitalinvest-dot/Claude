extends SceneTree
## Saves the Dragon, the White Tiger and Gracie's place:  godot --path . -s tests/shots_rooms.gd -- out_dir

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	var game: Node = root.get_node("Game")
	root.add_child(load("res://main.tscn").instantiate())
	game.fake_input = {}
	game.new_game("med")
	game.talk = []
	game.done.merge({"airport": true, "chase": true, "alley": true})
	game.show_interior(game.world.entrance("U07"))
	await physics_frame
	for t in game.screen.logic.talkers:
		t["talked"] = not t["after_all"]
	game.screen.logic.pos = game.screen.logic.talkers[3]["pos"] + Vector2(30, 10)
	await _shot(out + "/r1-dragon.png", 10)
	game.fake_input = {"action": true}
	await _shot(out + "/r2-dragon-talk.png", 3)
	game.fake_input = {}
	game.talk = []
	game._show_talk()
	game.street.phase = "over"
	game.world.truck_gone = true
	game.leave_interior(game.world.entrance("U07"))
	await _shot(out + "/r3-car.png", 20)
	game.show_interior(game.world.entrance("U08"))
	await physics_frame
	var r: RoomLogic = game.screen.logic
	r.pos = r.talkers[0]["pos"] + Vector2(0, 36)
	await _shot(out + "/r4-tiger.png", 10)
	game.fake_input = {"action": true}
	await physics_frame
	game.fake_input = {}
	await physics_frame
	game.talk = []
	game._show_talk()
	await _shot(out + "/r5-tiger-fight.png", 150)
	game.done["white_tiger"] = true
	game.show_interior(game.world.entrance("U10"))
	await physics_frame
	for t in game.screen.logic.talkers:
		t["talked"] = not t["after_all"]
	await _shot(out + "/r6-gracie.png", 10)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
