extends SceneTree
## Headless tests for the upper world.  Run from the project folder:
##     godot --headless --path . -s tests/run_tests.gd
## Exits 0 if everything passes, 1 otherwise.

const DT := 1.0 / 60.0
const CELL := 4  # route-finding grid, in world units

var wl: WorldLogic
var failures: Array[String] = []
var gw := 0
var gh := 0
var grid := PackedByteArray()       # where Jack's feet fit, on the coarse grid


func _initialize() -> void:
	wl = WorldLogic.load_default()
	_build_grid()
	for t in ["test_data", "test_walk_rules", "test_every_door", "test_truck", "test_drive_to_chinatown", "test_fifty_random_runs", "test_real_scenes"]:
		var before := failures.size()
		var t0 := Time.get_ticks_msec()
		var note = await call(t)
		var ok := failures.size() == before
		print("%s %s (%d ms)%s" % ["PASS" if ok else "FAIL", t, Time.get_ticks_msec() - t0, "  " + str(note) if note != null else ""])
		if not ok:
			for f in failures.slice(before):
				print("     " + f)
	print("\n%s" % ("all passed" if failures.is_empty() else "%d failure(s)" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func check(cond: bool, msg: String) -> bool:
	if not cond:
		failures.append(msg)
	return cond


# ---------- route finding on foot ----------

func _build_grid() -> void:
	gw = wl.w / CELL
	gh = wl.h / CELL
	grid.resize(gw * gh)
	for y in gh:
		for x in gw:
			# keep routes a couple of units clear of every edge, so the walker never has to be exact
			var p := Vector2(x * CELL, y * CELL)
			var ok := wl.foot_ok(p) and wl.foot_ok(p + Vector2(2, 0)) and wl.foot_ok(p - Vector2(2, 0)) and wl.foot_ok(p + Vector2(0, 2)) and wl.foot_ok(p - Vector2(0, 2))
			grid[y * gw + x] = 1 if ok else 0


func _cell(p: Vector2) -> Vector2i:
	var c := Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))
	if grid[c.y * gw + c.x] == 1:
		return c
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if n.x >= 0 and n.y >= 0 and n.x < gw and n.y < gh and grid[n.y * gw + n.x] == 1:
					return n
	return c


## Distances to an entrance over the walkable grid, going round the parked truck.
func _field(id: String) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(gw * gh)
	dist.fill(-1)
	# walking into it within 3 gets in
	var start := _cell(wl.entrance(id)["access_v"])
	var queue := PackedInt32Array([start.y * gw + start.x])
	dist[queue[0]] = 0
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % gw
		for n in [i + 1 if x < gw - 1 else -1, i - 1 if x > 0 else -1, i + gw, i - gw]:
			if n >= 0 and n < gw * gh and grid[n] == 1 and dist[n] < 0 and not wl.truck_has(Vector2((n % gw) * CELL, (n / gw) * CELL), 6.0):
				dist[n] = dist[i] + 1
				queue.append(n)
	return dist


## Walk Jack to an entrance with real input, then push into it. Returns the id he went into, or "".
func walk_to(id: String) -> String:
	var e := wl.entrance(id)
	if wl.truck_has(e["access_v"], 16.0):
		return "parked"  # the truck is sitting on the doorstep
	var dist := _field(id)
	# Start from the nearest point of the grid that the route can actually use.
	var c0 := Vector2i(roundi(wl.jack.x / CELL), roundi(wl.jack.y / CELL))
	var c := Vector2i(-1, -1)
	var best := 1e9
	for dy in range(-10, 11):
		for dx in range(-10, 11):
			var n := c0 + Vector2i(dx, dy)
			if n.x >= 0 and n.y >= 0 and n.x < gw and n.y < gh and dist[n.y * gw + n.x] >= 0:
				var d := Vector2(n.x * CELL, n.y * CELL).distance_to(wl.jack)
				if d < best:
					best = d
					c = n
	if c.x < 0:
		return ""
	# The route, as a list of points to pass through.
	var route: Array[Vector2] = [Vector2(c.x * CELL, c.y * CELL)]
	while dist[c.y * gw + c.x] > 0:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.y >= 0 and n.x < gw and n.y < gh and dist[n.y * gw + n.x] == dist[c.y * gw + c.x] - 1:
				c = n
				break
		route.append(Vector2(c.x * CELL, c.y * CELL))
	route.append(e["access_v"])
	var i := 0
	var idle := 0
	while i < route.size():
		var dv: Vector2 = route[i] - wl.jack
		if absf(dv.x) <= 1.0 and absf(dv.y) <= 1.0:
			i += 1
			continue
		var before := wl.jack
		var got := wl.step(DT, {"x": signf(dv.x) if absf(dv.x) > 1.0 else 0.0, "y": signf(dv.y) if absf(dv.y) > 1.0 else 0.0})
		if got != "":
			return got
		if wl.mode != "foot":
			return ""
		idle = idle + 1 if wl.jack.distance_to(before) < 0.01 else 0
		if idle > 120:
			return ""
	# On the doorstep: step off and back if he has only just come out of this door, then push in.
	for t in 240:
		var push: Vector2 = e["push_v"]
		var v := -push if wl.hold_entrance == id else push
		var got := wl.step(DT, {"x": v.x, "y": v.y})
		if got != "":
			return got
	return ""


# ---------- tests ----------

func test_data():
	var c: Dictionary = wl.cfg["check"]
	check(c["walk_connected"] and c["drive_connected"], "the masks are not each one connected area")
	# the drivable road is deliberately a little wider than the painted tarmac, so this is not near 100%
	check(c["road_mask_on_painted_tarmac"] > 0.75, "road mask does not sit on the painted roads: %s" % c["road_mask_on_painted_tarmac"])
	check(c["foot_mask_on_painted_paving"] > 0.85, "foot mask does not sit on the painted paving: %s" % c["foot_mask_on_painted_paving"])
	check(wl.w == 2200 and wl.h == 2000, "mask is %d x %d, the handoff's world is 2200 x 2000" % [wl.w, wl.h])
	check(wl.entrances.size() == 13, "expected 13 entrances, found %d" % wl.entrances.size())
	# The handoff's worked example: U07 is marked at world (1100, 591), on the pavement below its door.
	var u07 := wl.entrance("U07")
	check(absf(u07["access"][0] - 1100) <= 12 and absf(u07["access"][1] - 591) <= 24, "U07's entrance is not at the Black Pool's door: %s" % [u07["access"]])
	wl.reset()
	check(wl.foot_ok(wl.jack), "Jack does not start on walkable ground")
	check(wl.truck_ok(wl.truck, wl.truck_dir), "the truck does not start on the road")
	for f in ["north", "east", "south", "west"]:
		check((load("res://lantern/overhead.tres") as SpriteFrames).has_animation(f), "overhead sheet has no '%s' clip" % f)
	return "road mask on painted tarmac %d%%, foot mask on painted paving %d%%" % [c["road_mask_on_painted_tarmac"] * 100, c["foot_mask_on_painted_paving"] * 100]


func test_walk_rules():
	# Buildings are solid: walk up from the pavement below the Black Pool, away from its door.
	wl.reset()
	wl.jack = Vector2(1000, 585)
	check(wl.foot_ok(wl.jack), "expected pavement at 1000,585")
	for i in 240:
		wl.step(DT, {"x": 0.0, "y": -1.0})
	check(wl.jack.y > 567, "Jack walked into the Black Pool's wall: y %.1f" % wl.jack.y)
	# Water is not walkable: head west off the market's road.
	wl.reset()
	for i in 60 * 30:
		wl.step(DT, {"x": -1.0, "y": 0.0})
	check(wl.foot_ok(wl.jack) and wl.jack.x > 60, "Jack left the paving at %s" % wl.jack)
	# Alleys are for walking only.
	var alley := Vector2(1090, 760)
	check(wl.foot_ok(alley), "expected a paved alley at 1090,760")
	check(not wl.truck_ok(alley, 0) and not wl.truck_ok(alley, 1), "the truck fits in an alley")
	# Coming out of a door does not put you straight back in.
	wl.place_at_entrance("U07")
	for i in 30:
		check(wl.step(DT, {"x": 0.0, "y": -1.0}) == "", "walked straight back into the door just left")
	return null


func test_every_door():
	wl.reset()
	var total := 0.0
	for e in wl.entrances:
		var from := wl.jack
		var got := walk_to(e["id"])
		if got == "parked":  # only the market, where the truck starts: move it along and try again
			wl.truck = Vector2(1096, 620)
			wl.truck_dir = 2
			got = walk_to(e["id"])
		if not check(got == e["id"], "could not walk from %s into %s (%s): ended at %s having entered '%s'" % [from, e["id"], e["name"], wl.jack, got]):
			wl.place_at_entrance(e["id"])
			continue
		total += from.distance_to(wl.jack)
		# Inside, then straight back out: he is on the pavement at that door.
		var room := InteriorLogic.new()
		var out := false
		for i in 600:
			if room.step(DT, {"x": -1.0}):
				out = true
				break
		check(out, "could not walk out of the room behind %s" % e["id"])
		wl.place_at_entrance(e["id"])
		check(wl.mode == "foot" and wl.jack == e["access_v"] and wl.foot_ok(wl.jack), "did not come back out at %s's door" % e["id"])
	return "all %d doors walked to, entered and left, one after another" % wl.entrances.size()


func test_truck():
	wl.reset()
	# Walk into the truck to get in.
	var start := wl.jack
	for i in 60 * 20:
		if wl.mode == "truck":
			break
		var dv := wl.truck - wl.jack
		wl.step(DT, {"x": signf(dv.x) if absf(dv.x) > 1 else 0.0, "y": signf(dv.y) if absf(dv.y) > 1 else 0.0})
	if not check(wl.mode == "truck", "walking from %s to the truck at %s did not board it (Jack at %s)" % [start, wl.truck, wl.jack]):
		return null
	# No doors from the cab.
	wl.truck = Vector2(1096, 620)
	wl.truck_dir = 2
	check(wl.step(DT, {"x": 0.0, "y": -1.0}) == "" and wl.mode == "truck", "a door opened for the truck")
	# It cannot leave the road: drive at the kerb for three seconds.
	wl.truck = Vector2(1000, 620)
	wl.truck_dir = 2
	for i in 180:
		wl.step(DT, {"x": 0.0, "y": -1.0})
	check(wl.truck_ok(wl.truck, wl.truck_dir) and wl.truck.y > 600, "the truck mounted the pavement: %s" % wl.truck)
	# A turn started a little early still finds the side street.
	wl.truck = Vector2(870, 620)
	wl.truck_dir = 2
	for i in 6:
		wl.step(DT, {"x": 1.0, "y": 0.0})
	for i in 90:
		wl.step(DT, {"x": 0.0, "y": 1.0})
	check(wl.truck_dir == 4 and wl.truck.y > 700 and absf(wl.truck.x - 890) < 20, "early turn south at Grant did not take: %s facing %d" % [wl.truck, wl.truck_dir])
	# Eight headings: every stick direction turns the truck to face it, in the middle of a crossroads.
	for d in 8:
		wl.truck = Vector2(890, 620)
		wl.truck_dir = 2
		var v: Vector2 = WorldLogic.DIRS[d].sign()
		var faced := false
		for i in 40:
			wl.step(DT, {"x": v.x, "y": v.y})
			faced = faced or wl.truck_dir == d
			check(wl.truck_ok(wl.truck, wl.truck_dir), "heading %d left the road at %s" % [d, wl.truck])
		# a diagonal out of a crossroads meets the corner, straightens up, and carries on down a street
		var moved: Vector2 = wl.truck - Vector2(890, 620)
		check(faced and moved.length() > 70.0 and moved.dot(WorldLogic.DIRS[d]) > 40.0, "stick %s: faced it %s, moved %s, ended heading %d" % [v, faced, moved, wl.truck_dir])
	# Held diagonally into a kerb, it slides along the street instead of stopping dead.
	wl.truck = Vector2(1000, 620)
	wl.truck_dir = 2
	for i in 120:
		wl.step(DT, {"x": 1.0, "y": -1.0})
	check(wl.truck.x > 1100 and wl.truck.y > 585 and wl.truck_ok(wl.truck, wl.truck_dir), "diagonal into the kerb: at %s facing %d" % [wl.truck, wl.truck_dir])
	wl.truck = Vector2(1000, 620)
	wl.truck_dir = 2
	# Getting out puts Jack on walkable ground beside it, and he does not fall straight back in.
	wl.step(DT, {"x": 0.0, "y": 0.0, "action": true})
	check(wl.mode == "foot" and wl.foot_ok(wl.jack), "could not get out of the truck at %s" % wl.truck)
	check(wl.jack.distance_to(wl.truck) < 80, "got out %d units from the truck" % wl.jack.distance_to(wl.truck))
	for i in 20:
		wl.step(DT, {"x": 0.0, "y": 0.0})
	check(wl.mode == "foot", "standing still beside the truck put Jack back in it")
	return null


## Drive from the market to the front of the Black Pool by real input, by searching the road for a route.
func test_drive_to_chinatown():
	wl.reset()
	var goal := Vector2(1096, 620)
	var step := 6
	var key := func(p: Vector2, d: int) -> int: return (int(p.y) / step * 4096 + int(p.x) / step) * 8 + d
	var start := wl.truck
	var sd := wl.truck_dir
	var prev := {key.call(start, sd): null}
	var queue := [[start, sd]]
	var head := 0
	var found = null
	while head < queue.size():
		var p: Vector2 = queue[head][0]
		var d: int = queue[head][1]
		head += 1
		if p.distance_to(goal) < 10:
			found = [p, d]
			break
		for nd in [0, 2, 4, 6]:
			var np = p + WorldLogic.DIRS[nd] * step
			if nd != d:  # a turn, exactly as the game makes one
				wl.truck = p
				wl.truck_dir = d
				np = wl.turn_spot(nd)
			if np != null and wl.truck_ok(np, nd) and not prev.has(key.call(np, nd)):
				prev[key.call(np, nd)] = [p, d]
				queue.append([np, nd])
	if not check(found != null, "no drivable route from the market to the Black Pool"):
		return null
	var path := []
	var cur = found
	while cur != null:
		path.push_front(cur)
		cur = prev[key.call(cur[0], cur[1])]
	wl.reset()
	wl.mode = "truck"
	var i := 1
	var ticks := 0
	while i < path.size() and ticks < 60 * 120:
		var tp: Vector2 = path[i][0]
		var td: int = path[i][1]
		if wl.truck_dir == td and (tp - wl.truck).dot(WorldLogic.DIRS[td]) <= 0.5:
			i += 1
			continue
		var dir := WorldLogic.DIRS[td]
		wl.step(DT, {"x": dir.x, "y": dir.y})
		check(wl.truck_ok(wl.truck, wl.truck_dir), "truck off the road at %s" % wl.truck)
		ticks += 1
	check(wl.truck.distance_to(goal) < 24, "the drive ended at %s, %d units short of the Black Pool" % [wl.truck, wl.truck.distance_to(goal)])
	wl.step(DT, {"action": true})
	check(wl.mode == "foot", "could not get out at the Black Pool")
	check(walk_to("U07") == "U07", "could not walk from the truck into the Black Pool")
	return "market to the Black Pool: %d units of road in %.0f s, then in through the door on foot" % [(path.size() - 1) * step, ticks / 60.0]


func _random_input(rng: RandomNumberGenerator) -> Dictionary:
	return {"x": float(rng.randi_range(-1, 1)), "y": float(rng.randi_range(-1, 1)), "action": rng.randf() < 0.1,
		"alt": rng.randf() < 0.1, "jump": rng.randf() < 0.1, "jump_held": rng.randf() < 0.5}


## Map → building → map, fifty times, on random input. Fails on anything off its mask,
## a non-finite position, or a run that does not get into a building and back out in time.
func test_fifty_random_runs():
	var rng := RandomNumberGenerator.new()
	var boarded := 0
	var walked := 0.0
	for run in 50:
		rng.seed = 9000 + run
		wl.reset()
		var tag := "run %d" % run
		# A stretch of pure random input on the map: on foot, into the truck, driving, out again.
		var held := {}
		for t in rng.randi_range(300, 1800):
			if t % 12 == 0:
				held = _random_input(rng)
			var got := wl.step(DT, held)
			if got != "":
				wl.place_at_entrance(got)
			if wl.mode == "truck":
				boarded += 1
				if not check(wl.truck_ok(wl.truck, wl.truck_dir), "%s: truck off the road at %s" % [tag, wl.truck]):
					return null
			elif not check(wl.foot_ok(wl.jack), "%s: Jack off the paving at %s" % [tag, wl.jack]):
				return null
			if not check(is_finite(wl.jack.x) and is_finite(wl.jack.y) and is_finite(wl.truck.x) and is_finite(wl.truck.y), "%s: a position went non-finite" % tag):
				return null
		# Then to a door, like a player would.
		for t in 60:
			if wl.mode == "foot":
				break
			wl.step(DT, {"action": true})
			for k in 30:
				if wl.mode == "truck":
					wl.step(DT, _random_input(rng).merged({"action": false}, true))
		if not check(wl.mode == "foot", "%s: could never get out of the truck at %s" % [tag, wl.truck]):
			return null
		var e: Dictionary = wl.entrances[rng.randi_range(0, wl.entrances.size() - 1)]
		var from := wl.jack
		var got2 := walk_to(e["id"])
		while got2 == "parked":
			e = wl.entrances[rng.randi_range(0, wl.entrances.size() - 1)]
			got2 = walk_to(e["id"])
		if not check(got2 == e["id"], "%s: from %s never got into %s, ended at %s in mode %s" % [tag, from, e["id"], wl.jack, wl.mode]):
			return null
		walked += from.distance_to(wl.jack)
		# Random input inside, with a time limit, then out of the door.
		var room := InteriorLogic.new()
		var out := false
		for t in 60 * 60:
			if t % 10 == 0:
				held = _random_input(rng)
				if t > 60 * 20:
					held["x"] = -1.0
			if not check(is_finite(room.pos.x) and is_finite(room.pos.y) and room.pos.y <= InteriorLogic.FLOOR_Y and room.pos.x >= InteriorLogic.LEFT and room.pos.x <= InteriorLogic.RIGHT, "%s: Jack left the room at %s" % [tag, room.pos]):
				return null
			if room.step(DT, held):
				out = true
				break
		if not check(out, "%s: never came back out of %s" % [tag, e["id"]]):
			return null
		wl.place_at_entrance(e["id"])
		check(wl.step(DT, {"x": 0.0, "y": 0.0}) == "" and wl.near.get("id", "") == e["id"], "%s: not standing at %s after leaving" % [tag, e["id"]])
	return "50 runs, %d ticks spent in the truck on random input, %d units walked to doors" % [boarded, walked]


## The real scene tree: the game boots on the map, a door swaps to the room, leaving swaps back.
func test_real_scenes():
	await process_frame
	var game := root.get_node_or_null("Game")
	if not check(game != null and game.world != null, "the Game autoload is not loaded"):
		return null
	game.world.reset()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	check(game.screen != null and game.screen.get_script().resource_path.ends_with("menu.gd"), "the game did not open on the menu")
	var menu = game.screen
	check(menu.ids == ["new_game", "load_game", "options", "quit"], "main menu choices are %s" % [menu.ids])
	for id in menu.ids:
		var r: Array = menu.layout["items"][id]["rect_xywh"]
		check(menu.sprites[id].position == Vector2(r[0], r[1]) * 0.5 and menu.sprites[id].texture.get_size() * menu.sprites[id].scale == Vector2(r[2], r[3]) * 0.5, "%s is not drawn on its layout rectangle" % id)
	check(menu.sprites["new_game"].texture.resource_path.ends_with("new_game_focused.png"), "the first choice is not focused")
	menu.move(1)
	menu.activate()  # Load Game: nothing to load, stays put
	check(game.screen == menu and menu.page == "main", "Load Game left the menu")
	menu.move(-1)
	menu.activate()
	check(menu.page == "new_game" and menu.ids == ["easy", "med", "hard", "call_the_president"] and menu.sprites.has("difficulty"), "New Game did not open the difficulty screen")
	menu.back()
	check(menu.page == "main", "Back did not return to the main menu")
	menu.activate()
	menu.move(2)
	menu.activate()
	await physics_frame
	await physics_frame
	check(game.difficulty == "hard", "picked Hard, got %s" % game.difficulty)
	check(game.screen.get_script().resource_path.ends_with("upper_world.gd"), "choosing a difficulty did not start the game")
	game.world.place_at_entrance("U08")
	game.world.hold_entrance = ""
	game.fake_input = {"x": 0.0, "y": -1.0}
	for i in 6:
		await physics_frame
	check(game.screen.get_script().resource_path.ends_with("interior.gd"), "pushing into the White Tiger's door did not open its room")
	check(game.screen.entrance.get("id", "") == "U08", "the room does not know which door it is behind")
	game.fake_input = {"x": -1.0, "y": 0.0}
	for i in 120:
		await physics_frame
		if game.screen.get_script().resource_path.ends_with("upper_world.gd"):
			break
	check(game.screen.get_script().resource_path.ends_with("upper_world.gd"), "walking out of the room did not return to the map")
	check(game.world.jack == game.world.entrance("U08")["access_v"], "did not come back at the White Tiger's door")
	game.fake_input = {"x": 0.0, "y": 0.0}
	for i in 10:
		await physics_frame
	check(game.screen.get_script().resource_path.ends_with("upper_world.gd"), "fell back through the door after leaving")
	main.queue_free()
	return "boot → menu → difficulty → map → White Tiger → map, in the live scene tree"
