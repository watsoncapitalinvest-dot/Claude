extends SceneTree
## Saves what the underground actually draws:  godot --path . -s tests/shots_under.gd -- out_dir   (needs a display)

var game: Node

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	game = root.get_node("Game")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game.fake_input = {}
	game.hero = "jack"
	game.show_under("airport", game.world.entrance("X03"))
	await _shot(out + "/w1-filler.png", 60)
	game.show_under("alley", game.world.entrance("U06"))
	game.fake_input = {"x": 1.0}
	await _shot(out + "/w2-alley.png", 150)
	game.fake_input = {}
	game.show_under("white_tiger", game.world.entrance("U08"))
	var u: UnderLogic = game.under
	u._enter_room(1)
	await _shot(out + "/w3-cell.png", 40)
	u.foes = []
	u.waiting = []
	await _shot(out + "/w4-cell-breached.png", 10)
	game.show_under("rescue", game.world.entrance("U15"))
	u = game.under
	u._enter_room(u.keys.find("I2"))
	await _shot(out + "/w5-potion.png", 40)
	u._enter_room(u.keys.find("WH"))
	game.fake_input = {"x": 1.0}
	await _shot(out + "/w6-wedding.png", 200)
	game.fake_input = {}
	u._enter_room(u.keys.find("J3"))
	await _shot(out + "/w7-knife-room.png", 90)
	u.boss["hp"] = 1
	u._hit(u.boss, 5)
	await _shot(out + "/w8-knife.png", 50)
	u._enter_room(u.keys.find("K1"))
	for i in 100:
		await physics_frame
	u._hit(u.boss, 99)
	await _shot(out + "/w9-thunder.png", 40)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
