extends SceneTree
## Saves what the plan adds under the Wing Kong:  godot --path . -s tests/shots_plan.gd -- out_dir

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	var game: Node = root.get_node("Game")
	root.add_child(load("res://main.tscn").instantiate())
	game.fake_input = {}
	game.new_game("med")
	game.talk = []
	game._show_talk()
	game.done.merge({"airport": true, "chase": true, "alley": true, "dragon": true, "white_tiger": true, "gracie": true})
	game.show_under("wing_kong", game.world.entrance("U12"))
	var u: UnderLogic = game.under
	await physics_frame
	# the lift, filling
	u._enter_room(u.keys.find("N02"))
	var ex: Dictionary = u.room["exit"]
	u.trans = {"phase": "ride", "kind": "lift", "t": u._ride_time(ex) * 0.75, "dur": u._ride_time(ex), "going": "down", "floods": true, "inside": ex["inside"]}
	game.fake_input = {"y": -1.0}
	await _shot(out + "/p1-flood.png", 6)
	for i in 400:
		if not u.in_transition():
			break
		await physics_frame
	game.talk = []
	game._show_talk()
	game.fake_input = {"x": 1.0, "y": -1.0}
	await _shot(out + "/p2-hanging.png", 50)
	# the stills
	game.fake_input = {}
	u._enter_room(u.keys.find("A3"))
	u.trans = {}
	u.cut = u.room["cut_out"].duplicate()
	u.cut.pop_front()
	await _shot(out + "/p3-still.png", 6)
	u.cut = []
	u._after_cut()
	for i in 30:
		await physics_frame
	game.talk = []
	game._show_talk()
	u._hit(u.boss, 999)
	u.prompt["window"] = 99.0
	await _shot(out + "/p4-prompt.png", 6)
	u.prompt = {}
	# detention
	u._enter_room(u.keys.find("N06"))
	u.trans = {}
	await physics_frame
	game.talk = []
	game._show_talk()
	game.fake_input = {"x": 1.0}
	await _shot(out + "/p5-crawl.png", 70)
	game.fake_input = {}
	u.crawl_done = true
	for f in u.foes:
		f["state"] = "gone"
	u.freed = {"girls": true, "gracie": true}
	u.hero.pos = Vector2(600, u.floor_y)
	u.hero.state = "idle"
	for m in u.party:
		m["pos"] = Vector2(384, u.floor_y)
	await _shot(out + "/p6-followers.png", 120)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
