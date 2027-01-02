extends SceneTree
## Saves what the chase, the scene in the road and the walk draw:
##     godot --path . -s tests/shots_street.gd -- out_dir   (needs a display)

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "."
	await process_frame
	var game: Node = root.get_node("Game")
	root.add_child(load("res://main.tscn").instantiate())
	game.fake_input = {}
	game.new_game("med")
	game.talk = []
	game.done["airport"] = true
	game.world.place_at_entrance("X03")
	game.show_world()
	await physics_frame
	await physics_frame
	var st: Street = game.street
	var wl: WorldLogic = game.world
	game.talk = []
	game._show_talk()
	# in the truck, a little way behind the car
	for i in range(30, st.route.size()):
		if wl.truck_ok(st.route[i], 0):
			wl.truck = st.route[i]
			wl.truck_dir = 0
			break
	wl.mode = "truck"
	st.car_s = 8.0 * 42
	st.car = st.route[42]
	st.phase = "chase"
	st.chase_from = [wl.truck, 0]
	await _shot(out + "/c1-chase.png", 30)
	# at the end of it
	st.car_s = (st.route.size() - 1) * 8.0
	st.car = st.route[st.route.size() - 1]
	for i in range(st.route.size() - 9, 0, -1):
		if wl.truck_ok(st.route[i], 0) or wl.truck_ok(st.route[i], 2):
			wl.truck = st.route[i]
			wl.truck_dir = 0 if wl.truck_ok(st.route[i], 0) else 2
			break
	await _shot(out + "/c2-blocked.png", 150)
	game.talk = []
	game._show_talk()
	st.t = 11.5
	await _shot(out + "/c3-scene.png", 30)
	st.t = 13.9
	await _shot(out + "/c4-go.png", 30)
	game.talk = []
	game._show_talk()
	st.phase = "flash"
	st.t = 0.0
	for i in 70:
		await physics_frame
	game.talk = []
	game._show_talk()
	await _shot(out + "/c5-arrows.png", 50)
	for i in 60 * 6:
		if st.brawl != null and st.brawl.phase == "fight" and st.brawl.foes[0]["pos"].distance_to(st.pos) < 40.0:
			break
		var to: Vector2 = st.arrows[mini(st.progress() + 3, st.arrows.size() - 1)] - st.pos
		game.fake_input = {"x": signf(to.x) if absf(to.x) > 2.0 else 0.0, "y": signf(to.y) if absf(to.y) > 2.0 else 0.0}
		await physics_frame
	game.fake_input = {}
	await _shot(out + "/c6-fight.png", 20)
	quit()


func _shot(path: String, frames: int) -> void:
	for i in frames:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
