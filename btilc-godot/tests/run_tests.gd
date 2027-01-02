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
	for t in ["test_data", "test_walk_rules", "test_every_door", "test_rooms", "test_cast", "test_under_data", "test_under_moves", "test_under_routes", "test_under_random", "test_truck", "test_drive_to_chinatown", "test_fifty_random_runs", "test_real_scenes"]:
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
	check(wl.rooms.size() == 12, "expected 12 rooms, found %d" % wl.rooms.size())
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
		if not wl.rooms.has(e["id"]):
			check(got == "" and wl.near.get("id", "") == e["id"], "%s has no room behind it but its door opened" % e["id"])
			continue
		if not check(got == e["id"], "could not walk from %s into %s (%s): ended at %s having entered '%s'" % [from, e["id"], e["name"], wl.jack, got]):
			wl.place_at_entrance(e["id"])
			continue
		total += from.distance_to(wl.jack)
		# Inside, then straight back out: he is on the pavement at that door.
		var room := RoomLogic.open(e["id"])
		check(room.foot_ok(room.pos), "%s: Jack arrives standing in something" % e["id"])
		var out := false
		for i in 240:
			if room.step(DT, {"x": 0.0, "y": 1.0}):
				out = true
				break
		check(out, "could not walk straight back out of %s" % e["id"])
		wl.place_at_entrance(e["id"])
		check(wl.mode == "foot" and wl.jack == e["access_v"] and wl.foot_ok(wl.jack), "did not come back out at %s's door" % e["id"])
	return "12 doors walked to, entered and left, one after another; U04 has no room and stays shut"


# ---------- rooms ----------

## Walk Jack to a spot in a room with real input, by a route over its floor. True if he got there.
func room_walk(room: RoomLogic, goal: Vector2) -> bool:
	var c := 4
	var rw := room.w / c
	var rh := room.h / c
	var dist := PackedInt32Array()
	dist.resize(rw * rh)
	dist.fill(-1)
	var ok := func(i: int) -> bool:
		var p := Vector2((i % rw) * c, (i / rw) * c)
		return room.foot_ok(p) and room.foot_ok(p + Vector2(2, 0)) and room.foot_ok(p - Vector2(2, 0)) and room.foot_ok(p + Vector2(0, 2)) and room.foot_ok(p - Vector2(0, 2))
	var near := func(p: Vector2, must_have_dist: bool) -> int:
		var best := -1
		var bd := 1e9
		for dy in range(-6, 7):
			for dx in range(-6, 7):
				var x := roundi(p.x / c) + dx
				var y := roundi(p.y / c) + dy
				if x < 0 or y < 0 or x >= rw or y >= rh:
					continue
				var i := y * rw + x
				if (dist[i] >= 0 if must_have_dist else ok.call(i)):
					var d := Vector2(x * c, y * c).distance_to(p)
					if d < bd:
						bd = d
						best = i
		return best
	var g: int = near.call(goal, false)
	if g < 0:
		return false
	var queue := PackedInt32Array([g])
	dist[g] = 0
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % rw
		for n in [i + 1 if x < rw - 1 else -1, i - 1 if x > 0 else -1, i + rw, i - rw]:
			if n >= 0 and n < rw * rh and dist[n] < 0 and ok.call(n):
				dist[n] = dist[i] + 1
				queue.append(n)
	var cur: int = near.call(room.pos, true)
	if cur < 0:
		return false
	var route: Array[Vector2] = [Vector2((cur % rw) * c, (cur / rw) * c)]
	while dist[cur] > 0:
		var x := cur % rw
		for n in [cur + 1 if x < rw - 1 else -1, cur - 1 if x > 0 else -1, cur + rw, cur - rw]:
			if n >= 0 and n < rw * rh and dist[n] == dist[cur] - 1:
				cur = n
				break
		route.append(Vector2((cur % rw) * c, (cur / rw) * c))
	var k := 0
	var idle := 0
	while k < route.size():
		var dv: Vector2 = route[k] - room.pos
		if absf(dv.x) <= 1.5 and absf(dv.y) <= 1.5:
			k += 1
			continue
		var before := room.pos
		if room.step(DT, {"x": signf(dv.x) if absf(dv.x) > 1.5 else 0.0, "y": signf(dv.y) if absf(dv.y) > 1.5 else 0.0}):
			return false  # walked out of the door on the way
		idle = idle + 1 if room.pos.distance_to(before) < 0.01 else 0
		if idle > 120:
			return false
	return true


## The cast: each stands on open floor, is solid, is named when Jack is close, and turns to face him.
func test_cast():
	var cast: Dictionary = (load("res://data/cast.json") as JSON).data
	var seen := 0
	for c in cast["people"]:
		var tag: String = "%s in %s" % [c["id"], c["room"]]
		check(wl.rooms.has(c["room"]), "%s: no such room" % tag)
		check(ResourceLoader.exists("res://cast/%s_overhead.png" % c["id"]), "%s: no overhead sheet" % tag)
		var bare := RoomLogic.new()
		bare.setup(c["room"], (load("res://data/rooms.json") as JSON).data, (load("res://" + wl.rooms[c["room"]]["mask"]) as Texture2D).get_image())
		var at := Vector2(c["x"], c["y"])
		check(bare.foot_ok(at), "%s: placed inside furniture or a wall at %s" % [tag, at])
		var room := RoomLogic.open(c["room"])
		check(room.foot_ok(room.pos), "%s: stands where Jack comes in" % tag)
		check(not room.foot_ok(at), "%s: Jack can stand inside them" % tag)
		# walk up from each side: named, faced, and never overlapped
		for side in [Vector2(0, 30), Vector2(30, 0), Vector2(0, -30), Vector2(-30, 0)]:
			if not bare.foot_ok(at + side):
				continue
			if not check(room_walk(room, at + side), "%s: could not walk up to them from %s, stopped at %s" % [tag, side, room.pos]):
				continue
			var p: Dictionary = {}
			for q in room.people:
				if q["id"] == c["id"]:
					p = q
			check(room.near_person.get("id", "") == c["id"], "%s: standing beside them and not told who it is" % tag)
			check(p["facing"] == WorldLogic.heading(room.pos - at), "%s: not facing Jack (facing %d)" % [tag, p["facing"]])
			for i in 40:
				room.step(DT, {"x": -signf(side.x), "y": -signf(side.y)})
			check(room.pos.distance_to(at) > 10.0 and room.foot_ok(room.pos), "%s: Jack walked through them to %s" % [tag, room.pos])
		seen += 1
	return "%d people placed, each walked up to, named, facing Jack and solid" % seen


## Every room: walk from the door to each marked feature its floor reaches, then back out of the door.
func test_rooms():
	var visited := 0
	var closed: Array[String] = []
	for id in wl.rooms:
		var room := RoomLogic.open(id)
		var info: Dictionary = room.info
		check(room.w == 768 and room.h == 512, "%s: mask is %d x %d" % [id, room.w, room.h])
		check(info["floor_px"] > 40000, "%s: hardly any floor (%d)" % [id, info["floor_px"]])
		check(not room.step(DT, {"x": 0.0, "y": 0.0}) and not room.step(DT, {"x": 0.0, "y": -1.0}), "%s: left the room without walking out" % id)
		for mk in info["marks"]:
			if mk["nearest_floor"] > 60:
				closed.append("%s %s" % [id, mk["label"]])
				continue
			# the spot on the floor nearest the marker
			var best := room.pos
			var bd := 1e9
			for y in range(0, room.h, 4):
				for x in range(0, room.w, 4):
					var p := Vector2(x, y)
					var d := p.distance_to(Vector2(mk["x"], mk["y"]))
					if d < bd and d <= mk["nearest_floor"] + 12.0 and room.foot_ok(p):
						bd = d
						best = p
			if not check(bd < 1e9 and room_walk(room, best), "%s: could not walk to %s (%s), stopped at %s" % [id, mk["label"], best, room.pos]):
				continue
			check(room.near.get("number", 0) == mk["number"] or room.pos.distance_to(Vector2(mk["x"], mk["y"])) <= mk["nearest_floor"] + 34.0, "%s: standing at %s but not told so" % [id, mk["label"]])
			visited += 1
		# and home
		var door := Vector2(info["threshold"]["x"], info["threshold"]["y"] - 20.0)
		check(room_walk(room, door), "%s: could not walk back to the door from %s" % [id, room.pos])
		var out := false
		for i in 120:
			if room.step(DT, {"x": 0.0, "y": 1.0}):
				out = true
				break
		check(out, "%s: could not leave by the door, stuck at %s" % [id, room.pos])
	return "12 rooms, %d features walked to and back. Solid or walled off, so only walked up to: %s" % [visited, ", ".join(closed)]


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


# ---------- underground ----------

func test_under_data():
	var all: Dictionary = (load("res://data/underworld.json") as JSON).data
	var rooms := 0
	var ledges := 0
	for rid in all["routes"]:
		var r: Dictionary = all["routes"][rid]
		check(wl.rooms.has(r["from_room"]), "%s starts in a room that is not built: %s" % [rid, r["from_room"]])
		check(Game_route(r["from_room"], int(r["from_mark"])) == rid, "%s: its way down is not found from the room" % rid)
		for c in r["strips"]:
			var st: Dictionary = all["strips"][c]
			var tex: Texture2D = load("res://" + st["art"])
			check(tex != null and tex.get_size() == Vector2(3072, 512), "%s: strip art missing or the wrong size" % c)
			for room in st["rooms"]:
				if room["x"] < st["span"][0] or room["x"] >= st["span"][1]:
					continue
				rooms += 1
				for l in room["ledges"]:
					ledges += 1
					check(l[0] >= room["x"] and l[0] + l[2] <= room["x"] + 768 and l[1] < all["floor_y"], "%s: ledge %s is outside its room" % [room["key"], l])
					# every ledge can be got onto: from the lane, or from a ledge it steps up from
					var ok: bool = all["floor_y"] - l[1] <= 142.0
					for m in room["ledges"]:
						var gap: float = maxf(0.0, maxf(m[0] - (l[0] + l[2]), l[0] - (m[0] + m[2])))
						if m != l and m[1] > l[1] and m[1] - l[1] <= 142.0 and gap <= 120.0:
							ok = true
					check(ok, "%s: nothing to jump from onto the ledge at %s" % [room["key"], l])
	for b in all["bosses"]:
		for a in b["attacks"]:
			for side in ["left", "right"]:
				check(ResourceLoader.exists("res://cast/attacks/%s_%s.png" % [a["strip"], side]), "%s: no %s strip for %s" % [b["id"], side, a["strip"]])
		check(ResourceLoader.exists("res://cast/%s_right.png" % b["id"]), "%s: no side sheet" % b["id"])
	check(rooms == 38, "expected 38 rooms on the two routes, found %d" % rooms)
	return "%d rooms on two routes, %d ledges, each with something to jump from" % [rooms, ledges]


func Game_route(room_id: String, mark: int) -> String:
	return root.get_node("Game").route_from(room_id, mark)


func _idle(u: UnderLogic, ticks: int, inp := {}) -> void:
	for i in ticks:
		u.step(DT, inp)


func test_under_moves():
	var u := UnderLogic.open("wing_kong", "med")
	check(u.code == "A" and u.room["key"] == "A1" and u.on_floor(), "does not start on the lane in A1: %s %s" % [u.code, u.pos])
	# Jump height, and a short hop when the button is let go.
	var top := u.pos.y
	u.step(DT, {"jump": true, "jump_held": true})
	for i in 90:
		u.step(DT, {"jump_held": true})
		top = minf(top, u.pos.y)
	var high := u.floor_y - top
	check(high > 144.0 and high < 160.0 and u.on_floor(), "full jump reached %.0f px" % high)
	top = u.pos.y
	u.step(DT, {"jump": true, "jump_held": true})
	for i in 90:
		u.step(DT, {})
		top = minf(top, u.pos.y)
	check(u.floor_y - top < high * 0.6, "a tapped jump is not shorter: %.0f" % (u.floor_y - top))
	# Up the two ledges in A1 with real input: lane -> (42..194, 356) -> (200..324, 260).
	u.pos.x = 120.0
	u.step(DT, {"jump": true, "jump_held": true})
	_idle(u, 80, {"jump_held": true})
	check(is_equal_approx(u.pos.y, 356.0) and u.on_floor(), "did not land on A1's lower ledge: %s" % u.pos)
	u.pos.x = 186.0
	u.step(DT, {"jump": true, "jump_held": true, "x": 1.0})
	for i in 80:
		u.step(DT, {"jump_held": true, "x": 1.0 if u.pos.x < 250.0 else 0.0})
	check(is_equal_approx(u.pos.y, 260.0), "did not get from the lower ledge to the upper one: %s" % u.pos)
	# Walk off it and fall back to the lane.
	_idle(u, 120, {"x": 1.0})
	check(is_equal_approx(u.pos.y, u.floor_y), "did not fall back to the lane: %s" % u.pos)
	# Into the flooded chamber: he swims, up and down as well as along, and cannot leave the water upward.
	u.pos = Vector2(800.0, u.floor_y)
	_idle(u, 2, {"x": 1.0})
	check(u.swimming and u.state == "swim" and u.room["key"] == "A2", "not swimming in A2: %s" % u.state)
	_idle(u, 400, {"y": -1.0})
	check(is_equal_approx(u.pos.y, 70.0 + 40.0 * u.scale), "swam out of the top of the water: %s" % u.pos)
	var x0 := u.pos.x
	_idle(u, 60, {"x": 1.0})
	check(u.pos.x - x0 > 100.0 and u.pos.x - x0 < 140.0, "swim speed: %.0f px in a second" % (u.pos.x - x0))
	# Out of the far side he drops back to the lane.
	u.pos.x = 1530.0
	_idle(u, 90, {"x": 1.0})
	check(not u.swimming and u.room["key"] == "A3" and is_equal_approx(u.pos.y, u.floor_y), "did not come out of the water onto the lane: %s %s" % [u.state, u.pos])
	# Leaving the way he came in.
	u.pos.x = 30.0
	var got := ""
	for i in 60:
		got = u.step(DT, {"x": -1.0})
		if got != "":
			break
	check(got == "back", "walking back out of A1 gave '%s'" % got)

	# A fight: Thunder in K1. He shows every attack for half a second, he can be hurt, and he shuts the room.
	u = UnderLogic.open("egg", "med")
	u._enter_strip(4, false)
	check(u.bosses.size() == 2 and u.boss.is_empty(), "K should hold Thunder and Lightning: %d" % u.bosses.size())
	var th: Dictionary = u.bosses[0]
	check(th["def"]["id"] == "thunder" and th["state"] == "wait", "Thunder is not waiting in K1")
	_idle(u, 40, {"x": 1.0})
	check(th["state"] != "wait" and u.boss == th, "Thunder did not wake when Jack came in")
	u.pos.x = 760.0
	_idle(u, 30, {"x": 1.0})
	check(u.pos.x <= 738.0, "walked out of Thunder's room past him: %s" % u.pos)
	# stand still and be hit: the wind-up is seen first
	u.pos.x = 300.0
	var wind := 0
	var hp0 := u.hp
	for i in 600:
		u.step(DT, {})
		if th["state"] == "windup":
			wind += 1
		if u.hp < hp0:
			break
	check(u.hp == hp0 - 2, "Thunder's knives took %d" % (hp0 - u.hp))
	check(wind >= 29, "the attack landed after a wind-up of only %d ticks" % wind)
	check(u.safe_t > 0.9, "no moment of safety after being hit")
	# hit him back
	var bhp: int = th["hp"]
	_idle(u, 80, {})
	u.safe_t = 30.0  # not to be knocked about while the two hits are measured
	u.pos.y = u.floor_y
	u.vel = Vector2.ZERO
	u.pos.x = th["pos"].x - 60.0
	u.facing = 1
	u.state = "idle"
	u.step(DT, {"action": true})
	_idle(u, 30, {})
	check(th["hp"] == bhp - 1, "a punch took %d off Thunder" % (bhp - th["hp"]))
	u.pos = Vector2(th["pos"].x - 75.0, u.floor_y)
	u.vel = Vector2.ZERO
	u.facing = 1
	u.state = "idle"
	u.step(DT, {"alt": true})
	_idle(u, 40, {})
	check(th["hp"] == bhp - 3, "a kick took %d more" % (bhp - 1 - th["hp"]))
	# ducking under a high attack: Lightning's bolt
	u = UnderLogic.open("egg", "med")
	u._enter_strip(4, false)
	var li: Dictionary = u.bosses[1]
	u.pos.x = li["room"]["x"] + 300.0
	hp0 = u.hp
	var bolts := 0
	for i in 900:
		var was: String = li["state"]
		u.step(DT, {"y": 1.0})
		if was == "strike" and li["state"] == "recover" and li["def"]["attacks"][li["attack"] % 2].get("high", false):
			bolts += 1
			check(u.hp == hp0, "ducking did not avoid the lightning bolt")
			break
	check(bolts == 1, "never saw a lightning bolt to duck")
	# beaten: falling to nothing puts Jack back at the start of the strip with the fight reset
	u.hp = 1
	u.safe_t = 0.0
	u.pos.x = li["pos"].x + 30.0 * li["facing"]
	for i in 900:
		u.step(DT, {})
		if u.state == "down":
			break
	check(u.state == "down", "Jack was never knocked down")
	_idle(u, 110, {})
	check(u.hp == u.max_hp and u.pos.x < 100.0 and u.boss.is_empty() and u.bosses[1]["hp"] == u.bosses[1]["max_hp"], "being beaten did not restart the strip: hp %d at %s" % [u.hp, u.pos])
	return "jump %.0f px, ledges, swimming, wind-up %d ticks, punch, kick, duck, defeat" % [high, wind]


## A player who walks the route in its own direction and fights sensibly: back off during a wind-up, then hit.
func _under_bot(u: UnderLogic) -> Dictionary:
	var dir := -1.0 if u.strip["west"] else 1.0
	if u.boss.is_empty():
		return {"x": dir}
	var b: Dictionary = u.boss
	var dx: float = b["pos"].x - u.pos.x
	var toward := signf(dx)
	if b["state"] == "dying":
		return {}
	if b["state"] in ["windup", "strike"]:
		return {"x": -toward} if absf(dx) < 110.0 * u.scale + 20.0 else {}
	if u.busy():
		return {}
	if absf(dx) > 50.0 * u.scale:
		return {"x": toward}
	if u.facing != int(toward):
		return {"x": toward}
	return {"alt": true} if b["state"] == "recover" else {"action": true}


## Both routes, start to finish, on every difficulty, with real input and nothing skipped.
func test_under_routes():
	var notes: Array[String] = []
	for rid in ["wing_kong", "egg"]:
		for lvl in ["easy", "med", "hard", "call_the_president"]:
			var u := UnderLogic.open(rid, lvl)
			var seen := {}
			var got := ""
			var falls := 0
			var was_down := false
			var ticks := 0
			while ticks < 60 * 60 * 12:
				ticks += 1
				got = u.step(DT, _under_bot(u))
				seen[u.room["key"]] = true
				if u.state == "down" and not was_down:
					falls += 1
				was_down = u.state == "down"
				if got != "":
					break
				var s := u.span()
				if not check(is_finite(u.pos.x) and u.pos.x >= s[0] and u.pos.x <= s[1] and u.pos.y <= u.floor_y + 0.5 and u.pos.y > 0.0, "%s %s: Jack out of bounds at %s in %s" % [rid, lvl, u.pos, u.code]):
					return null
			var want := 18 if rid == "wing_kong" else 20
			check(got == "end", "%s on %s: never reached the end (in %s, room %s, after %d s)" % [rid, lvl, u.code, u.room.get("key", "?"), ticks / 60])
			check(seen.size() == want, "%s on %s: passed through %d rooms, expected %d" % [rid, lvl, seen.size(), want])
			if rid == "egg":
				check(u.defeated.size() == 4, "%s on %s: beat %d of the 4" % [rid, lvl, u.defeated.size()])
			notes.append("%s/%s %ds%s" % [rid, lvl, ticks / 60, "" if falls == 0 else " (%d falls)" % falls])
	return ", ".join(notes)


## Random buttons underground: nothing leaves the strip, goes through the lane, or breaks.
func test_under_random():
	var rng := RandomNumberGenerator.new()
	var ticks := 0
	for run in 40:
		rng.seed = 500 + run
		var rid: String = ["wing_kong", "egg"][run % 2]
		var u := UnderLogic.open(rid, ["easy", "med", "hard", "call_the_president"][run % 4])
		u._enter_strip(rng.randi_range(0, 4), rng.randf() < 0.3)
		var held := {}
		for t in 60 * 40:
			if t % 9 == 0:
				held = _random_input(rng)
				if rng.randf() < 0.6:
					held["x"] = -1.0 if u.strip["west"] else 1.0  # lean the way the strip runs
			var got := u.step(DT, held)
			ticks += 1
			if got != "":
				break
			var s := u.span()
			if not check(is_finite(u.pos.x) and is_finite(u.pos.y) and u.pos.x >= s[0] and u.pos.x <= s[1] and u.pos.y <= u.floor_y + 0.5 and u.pos.y > 0.0 and u.hp >= 0 and u.hp <= u.max_hp,
					"run %d (%s): Jack at %s in %s, hp %d" % [run, rid, u.pos, u.code, u.hp]):
				return null
			for b in u.bosses:
				if not check(b["pos"].x >= b["room"]["x"] and b["pos"].x <= b["room"]["x"] + 768.0, "run %d: %s left his room" % [run, b["def"]["name"]]):
					return null
	return "40 runs, %d ticks of random input" % ticks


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
		var open_doors: Array = wl.entrances.filter(func(x): return wl.rooms.has(x["id"]))
		var e: Dictionary = open_doors[rng.randi_range(0, open_doors.size() - 1)]
		var from := wl.jack
		var got2 := walk_to(e["id"])
		while got2 == "parked":
			e = open_doors[rng.randi_range(0, open_doors.size() - 1)]
			got2 = walk_to(e["id"])
		if not check(got2 == e["id"], "%s: from %s never got into %s, ended at %s in mode %s" % [tag, from, e["id"], wl.jack, wl.mode]):
			return null
		walked += from.distance_to(wl.jack)
		# Random input inside, then out of the door.
		var room := RoomLogic.open(e["id"])
		var out := false
		for t in rng.randi_range(120, 900):
			if t % 10 == 0:
				held = _random_input(rng)
			if room.step(DT, held):
				out = true
				break
			if not check(is_finite(room.pos.x) and is_finite(room.pos.y) and room.foot_ok(room.pos), "%s: in %s Jack is standing in something at %s" % [tag, e["id"], room.pos]):
				return null
		if not out:
			check(room_walk(room, Vector2(room.info["threshold"]["x"], room.info["threshold"]["y"] - 20.0)), "%s: could not get back to the door of %s from %s" % [tag, e["id"], room.pos])
			for t in 120:
				if room.step(DT, {"x": 0.0, "y": 1.0}):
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
	check(game.screen.get_script().resource_path.ends_with("room.gd"), "pushing into the White Tiger's door did not open its room")
	check(game.screen.entrance.get("id", "") == "U08", "the room does not know which door it is behind")
	game.fake_input = {"x": 0.0, "y": 1.0}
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
	# Down the employee lift from the Wing Kong lobby, and back up.
	game.show_interior(game.world.entrance("U11"), 3)
	game.fake_input = {"x": 0.0, "y": 0.0}
	for i in 4:
		await physics_frame
	check(game.screen.way_down == "wing_kong", "standing at the employee lift does not offer the way down: '%s'" % game.screen.way_down)
	game.fake_input = {"x": 0.0, "y": 0.0, "action": true}
	for i in 4:
		await physics_frame
	check(game.screen.get_script().resource_path.ends_with("under.gd") and game.under.code == "A", "the lift did not go down to A")
	game.fake_input = {"x": -1.0, "y": 0.0}
	for i in 60:
		await physics_frame
		if game.screen.get_script().resource_path.ends_with("room.gd"):
			break
	check(game.screen.get_script().resource_path.ends_with("room.gd") and game.screen.entrance["id"] == "U11", "walking back out of A1 did not return to the Wing Kong lobby")
	main.queue_free()
	return "boot → menu → difficulty → map → White Tiger → map; Wing Kong lift → underground → back up"
