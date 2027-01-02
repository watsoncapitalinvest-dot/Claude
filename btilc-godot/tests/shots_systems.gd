extends SceneTree
## The data-driven systems on screen:  godot --path . -s tests/shots_systems.gd -- out_dir

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	UnderLogic.try_out = {
		"stars": {"rescue": [{"name": "Third"}]}, "edge": {"rescue": true},
		"rooms": {"G2": {"hide": {"every": 3.0, "look": 1.0, "gaps": [200, 400, 600]}}, "G4": {"timed": 6.0, "hurdles": [300, 500]}}}
	var game: Node = root.get_node("Game")
	root.add_child(load("res://main.tscn").instantiate())
	game.fake_input = {}
	game.new_game("med")
	game.done.merge({"airport": true, "chase": true, "alley": true, "dragon": true, "white_tiger": true, "gracie": true, "wing_kong": true})
	game.show_under("rescue", game.world.entrance("U15"))
	var u: UnderLogic = game.under
	await physics_frame
	u._enter_room(u.keys.find("I1"))
	u.trans = {}
	game.talk = []
	game._show_talk()
	game.fake_input = {"x": float(u.flow())}
	for i in 60:
		u.safe_t = 9.0
		await physics_frame
	game.fake_input = {}
	for i in 240:
		u.safe_t = 9.0
		for f in u.foes:
			f["hp"] = 100000
		await physics_frame
	await _shot(out + "/s1-edge.png", 2)
	for f in u.foes:
		f["state"] = "gone"
	u.stars[1].state = "down"
	u.hps["wang"] = 0
	u.hero.pos.x = u.stars[1].pos.x + 10.0
	game.fake_input = {"y": 1.0}
	await _shot(out + "/s2-revive.png", 60)
	game.fake_input = {}
	u._enter_room(u.keys.find("G2"))
	u.trans = {}
	u.hero.pos.x = 400.0
	u.room_t = 1.9
	await _shot(out + "/s3-hide.png", 12)
	u._enter_room(u.keys.find("G4"))
	u.trans = {}
	game.fake_input = {"x": 1.0}
	await _shot(out + "/s4-timed.png", 50)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
