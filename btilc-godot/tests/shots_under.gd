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
	game.show_under("wing_kong", game.world.entrance("U12"))
	await _shot(out + "/v1-ho-tai.png", 40)
	var u: UnderLogic = game.under
	u._enter_room(1)
	u.hero.pos.x = 690.0
	await _shot(out + "/v2-storeroom-lift.png", 10)
	game.fake_input = {"y": -1.0}
	await _shot(out + "/v3-lift-inside.png", 60)
	game.fake_input = {}
	await _shot(out + "/v4-lift-flooding.png", 130)
	u.trans = {}
	u._enter_room(u.keys.find("N02B"))
	game.fake_input = {"x": -1.0}
	for i in 50:
		await physics_frame
	game.fake_input = {"alt": true}
	await _shot(out + "/v5-seven-hatchet-men.png", 14)
	u._enter_room(u.keys.find("N06"))
	game.fake_input = {"swap": true}
	await physics_frame
	game.fake_input = {"x": 1.0}
	for i in 40:
		await physics_frame
	game.fake_input = {"action": true}
	await _shot(out + "/v6-detention-as-wang.png", 8)
	game.fake_input = {}
	game.show_under("rescue", game.world.entrance("U15"))
	await _shot(out + "/v7-firepole.png", 30)
	u = game.under
	u._enter_room(u.keys.find("J1"))
	game.fake_input = {"x": -1.0}
	await _shot(out + "/v8-wedding-duel.png", 150)
	u._enter_room(u.keys.find("I4"))
	await _shot(out + "/v9-wedding-hall.png", 170)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
