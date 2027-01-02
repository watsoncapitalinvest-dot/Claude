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
	for t in ["test_data", "test_walk_rules", "test_every_door", "test_rooms", "test_cast", "test_airport", "test_street", "test_drive_out", "test_talk_scenes", "test_under_data", "test_under_moves", "test_under_routes", "test_under_plan", "test_under_systems", "test_sounds", "test_under_random", "test_truck", "test_drive_to_chinatown", "test_fifty_random_runs", "test_real_scenes"]:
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
		var room := RoomLogic.open(e["id"], {"airport": true})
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
		var room := RoomLogic.open(c["room"], {"airport": true})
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
		var room := RoomLogic.open(id, {"airport": true})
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


# ---------- the chase, the scene in the road, the walk to the restaurant ----------

## The shortest way for the truck from where it is to within reach of a point, as [[pos, heading], ...].
func _truck_path(goal: Vector2, reach: float) -> Array:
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
		if p.distance_to(goal) < reach:
			found = [p, d]
			break
		for nd in [0, 2, 4, 6]:
			var np = p + WorldLogic.DIRS[nd] * step
			if nd != d:
				wl.truck = p
				wl.truck_dir = d
				np = wl.turn_spot(nd)
			if np != null and wl.truck_ok(np, nd) and not prev.has(key.call(np, nd)):
				prev[key.call(np, nd)] = [p, d]
				queue.append([np, nd])
	wl.truck = start
	wl.truck_dir = sd
	var path := []
	var cur = found
	while cur != null:
		path.push_front(cur)
		cur = prev[key.call(cur[0], cur[1])]
	return path


## Drives the truck down a path through the street's own step, until the path ends or the test says stop.
func _drive(st: Street, path: Array, stop: Callable) -> int:
	var i := 1
	var ticks := 0
	while i < path.size() and ticks < 60 * 240 and not stop.call():
		var tp: Vector2 = path[i][0]
		var td: int = path[i][1]
		if wl.truck_dir == td and (tp - wl.truck).dot(WorldLogic.DIRS[td]) <= 0.5:
			i += 1
			continue
		var dir := WorldLogic.DIRS[td]
		st.step(DT, {"x": dir.x, "y": dir.y})
		ticks += 1
	return ticks


## A drive out, set from data: the truck comes out on its own with you in it, then there is a car to drive into.
func test_drive_out():
	wl.reset()
	var done := {"alley": true}
	var st := Street.open(wl, done, "med")
	wl.place_at_entrance("U07")
	for i in 30:
		st.step(DT, {})
	check(st.phase == "over" and st.car_gone, "a drive out began with nothing in the data asking for one")
	st.cfg["drive_out"] = {"when": "ready_to_go", "sets": "rammed", "from": "U12", "ram": "X03", "secs": 1.0, "say_start": "go", "say_end": "stuck"}
	for i in 30:
		st.step(DT, {})
	check(st.phase == "over", "it began before its flag was set")
	done["ready_to_go"] = true
	st.step(DT, {})
	var from: Vector2 = wl.entrance("U12")["access_v"]
	check(st.phase == "breakout" and wl.mode == "truck" and wl.truck.distance_to(from) < 330.0 and not st.car_gone, "the truck is not outside with him in it and a car to go for: %s, %d away" % [st.phase, wl.truck.distance_to(from)])
	var at := wl.truck
	for i in 30:
		st.step(DT, {"x": 1.0})
	check(wl.truck == at, "it could be driven before it was out")
	for i in 40:
		st.step(DT, {})
	check(st.phase == "ram" and st.say.has("go"), "it never became his to drive")
	var path := _truck_path(st.car, 20.0)
	if not check(path.size() > 1, "no road from there to the car"):
		return
	var ticks := _drive(st, path, func() -> bool: return st.phase == "over")
	for i in 120:
		if st.phase == "over":
			break
		var d: Vector2 = st.car - wl.truck
		st.step(DT, {"x": signf(d.x) if absf(d.x) > 4.0 else 0.0, "y": signf(d.y) if absf(d.y) > 4.0 else 0.0})
	check(st.phase == "over" and done.has("rammed") and st.car_gone and st.say.has("stuck"), "driving into the car did nothing: %s" % st.phase)
	for i in 30:
		st.step(DT, {})
	check(st.phase == "over", "it started again after it was done")
	return "out on its own, then driven %d s to the car and into it" % (ticks / 60)


func _street_bot(st: Street) -> Dictionary:
	var b := st.brawl
	if b != null and b.phase == "fight":
		var best := {}
		for f in b.foes:
			if b.alive(f) and (best.is_empty() or f["pos"].distance_to(st.pos) < best["pos"].distance_to(st.pos)):
				best = f
		if not best.is_empty():
			var d: Vector2 = best["pos"] - st.pos
			if d.length() > 16.0 or b.face.dot(d.normalized()) < 0.5:
				return {"x": signf(d.x) if absf(d.x) > 3.0 else 0.0, "y": signf(d.y) if absf(d.y) > 3.0 else 0.0}
			return {"action": true}
	# otherwise along the arrows
	var at := st.progress()
	var to: Vector2 = st.arrows[mini(at + 3, st.arrows.size() - 1)]
	if at >= st.arrows.size() - 4:
		to = wl.entrance(st.cfg["escort"]["to"])["access_v"]
	var d2: Vector2 = to - st.pos
	return {"x": signf(d2.x) if absf(d2.x) > 2.0 else 0.0, "y": signf(d2.y) if absf(d2.y) > 2.0 else 0.0}


func test_street():
	var notes: Array[String] = []
	for lvl in ["easy", "med", "hard", "call_the_president"]:
		wl.reset()
		var done := {}
		var st := Street.open(wl, done, lvl)
		for i in 30:
			st.step(DT, {})
		check(st.phase == "wait" and st.route.is_empty(), "the chase was set before the airport was done")
		# The airport is over: he is on the pavement outside it, the truck parked on the road near by.
		done["airport"] = true
		wl.place_at_entrance("X03")
		st.step(DT, {})
		if not check(st.phase == "ready" and st.route.size() > 50 and not st.car_gone, "no car to follow after the airport: %s" % st.phase):
			return
		check(st.say.has("chase_start"), "nothing is said when the car appears")
		st.say.clear()
		var parked := false
		for p in st.route:
			for d in [0, 2]:
				if not parked and p.distance_to(st.car) > 60.0 and wl.truck_ok(p, d):
					wl.truck = p
					wl.truck_dir = d
					parked = true
		check(parked, "nowhere to park the truck by the airport")
		var from := st.car
		for i in 120:
			st.step(DT, {})
		check(st.car == from and st.phase == "ready", "the car left before he was in the truck")
		wl.mode = "truck"
		st.step(DT, {})
		check(st.phase == "chase", "getting in the truck near the car did not start the chase")
		# Losing it puts everything back.
		var held: Vector2 = wl.truck
		for i in 60 * 30:
			st.step(DT, {})
			if st.lost > 0:
				break
		check(st.lost == 1 and st.phase == "ready" and st.car == st.route[0] and wl.truck == held and st.say.has("chase_lost"), "sitting still did not lose the car and start again: lost %d, %s" % [st.lost, st.phase])
		st.say.clear()
		st.step(DT, {})
		# Following it.
		var end: Vector2 = st.route[st.route.size() - 1]
		var path := []
		var ticks := 0
		var legs := 0
		var at := 0
		for i in st.route.size():
			if st.route[i].distance_to(wl.truck) < st.route[at].distance_to(wl.truck):
				at = i
		at += 15
		while st.phase == "chase":       # the way the car went, a stretch at a time
			path = _truck_path(st.route[mini(at, st.route.size() - 1)], 40.0)
			if path.size() > 1:
				ticks += _drive(st, path, func() -> bool: return st.phase != "chase")
				legs += 1
			if at >= st.route.size() - 1:
				break
			at += 15
		for i in 60 * 40:
			if st.phase != "chase":
				break
			st.step(DT, {})
		check(legs > 3, "the truck cannot drive where the car goes: %d legs, at %d of %d, truck %s heading %d, car %s, lost %d" % [legs, at, st.route.size(), wl.truck, wl.truck_dir, st.car, st.lost])
		if not check(st.phase == "stuck" and st.lost == 1, "following the car did not end at the scene: %s, lost %d, %.0f from the end" % [st.phase, st.lost, wl.truck.distance_to(end)]):
			return
		# Held there while it plays.
		var stuck_at: Vector2 = wl.truck
		var most := 0
		var roles := {}
		for i in 60 * 30:
			st.step(DT, {"x": 1.0, "y": 0.0, "action": true})
			most = maxi(most, st.figures().size())
			for f in st.figures():
				roles[f["role"]] = true
			if st.phase != "stuck":
				break
		check(st.phase == "go" and wl.truck == stuck_at and wl.mode == "truck", "the truck was not held through the scene, or he got out")
		check(roles.size() == st.cfg["cast"].size() and most >= 10, "not everyone in the cast turned up: %s" % str(roles.keys()))
		check(st.say.has("go"), "nothing tells him to go")
		check(wl.truck_ok(st.target, 0) or wl.truck_ok(st.target, 2) or st.target.distance_to(wl.truck) < 200.0, "the one to drive at is not on the road")
		# Drive into him.
		path = _truck_path(st.target, 12.0)
		if not check(path.size() > 1, "the truck cannot reach the one standing in the road"):
			return
		_drive(st, path, func() -> bool: return st.phase != "go")
		check(st.phase == "flash", "driving into him did nothing: %s" % st.phase)
		for i in 120:
			st.step(DT, {})
		if not check(st.phase == "escort" and st.hero == "wang" and wl.mode == "foot" and wl.truck_gone and done.has("chase"), "after the flash he is not on foot as Wang with the truck gone"):
			return
		check(st.arrows.size() > 30 and st.arrows[st.arrows.size() - 1].distance_to(wl.entrance("U07")["access_v"]) < 30.0, "the arrows do not lead to the Dragon")
		for a in st.arrows:
			if not wl.foot_ok(a):
				check(false, "an arrow is somewhere he cannot walk: %s" % a)
				break
		# A lost fight puts him back where that fight began.
		var guard := 0
		while st.brawl != null and st.brawl.phase == "idle" and guard < 60 * 60:
			st.step(DT, _street_bot(st))
			guard += 1
		check(st.brawl != null and st.brawl.phase == "fight" and st.brawl.foes.size() >= 2, "walking the arrows did not start a fight")
		var back := Vector2(st.info["entry"][0], st.info["entry"][1])
		st.brawl._hurt(st.brawl.hp)
		check(st.brawl.restarts == 1 and st.pos == back and st.brawl.phase == "idle", "being knocked out did not put him back at the start of that fight")
		# All the way.
		var blind_gap := 0.0
		guard = 0
		while st.phase == "escort" and guard < 60 * 400:
			st.step(DT, _street_bot(st))
			blind_gap = maxf(blind_gap, st.partner.distance_to(st.pos))
			guard += 1
		check(st.phase == "over" and done.has("alley") and st.hero == "jack", "the walk never reached the Dragon: %s, fight %d of %d, %.0f away" % [st.phase, st.wave_i, st.waves.size(), st.pos.distance_to(wl.entrance("U07")["access_v"])])
		check(st.wave_i == st.waves.size(), "he arrived with fights not fought")
		check(blind_gap < 60.0, "the blind man was left %.0f behind" % blind_gap)
		check(st.say.has("dragon"), "nothing is said on arriving")
		notes.append("%s: chase %.0fs, walk %.0fs" % [lvl, ticks / 60.0, guard / 60.0])
	wl.reset()
	return ", ".join(notes)


# ---------- the Dragon, the White Tiger, Gracie's place ----------

func _go_talk(r: RoomLogic, who: String) -> bool:
	var t := {}
	for x in r.talkers:
		if x["id"] == who:
			t = x
	for i in 60 * 30:
		if r.pos.distance_to(t["pos"]) <= 40.0:
			break
		var d: Vector2 = r.toward(r.pos, t["pos"])
		var before := r.pos
		r.step(DT, {"x": signf(d.x) if absf(d.x) > 0.2 else 0.0, "y": signf(d.y) if absf(d.y) > 0.2 else 0.0})
		if r.pos == before:      # caught on a corner: nudge along the other axis, as a player would
			r.step(DT, {"x": signf(d.x) if absf(d.x) <= 0.2 else 0.0, "y": signf(d.y) if absf(d.y) <= 0.2 else 0.0})
	if r.pos.distance_to(t["pos"]) > 50.0:
		return false
	r.step(DT, {"action": true})
	return t["talked"]


func test_talk_scenes():
	var lines := {}
	var f := FileAccess.open("res://story/lines.txt", FileAccess.READ)
	while not f.eof_reached():
		var l := f.get_line().strip_edges()
		if l.begins_with("[") and l.ends_with("]"):
			lines[l.substr(1, l.length() - 2)] = true
	# The Dragon: everyone first, then she comes in, and talking to her moves the story on.
	var done := {"airport": true, "chase": true, "alley": true}
	var r := RoomLogic.open("U07", done)
	if not check(r.talkers.size() == 4 and not r.alone, "the Dragon has nobody to talk to"):
		return
	for t in r.talkers:
		check(lines.has(t["lines"]), "no lines written for %s" % t["lines"])
	var last: Dictionary = r.talkers[3]
	check(not r.here(last), "she is there before anyone has been spoken to")
	for who in ["chu", "eddie", "waiter"]:
		check(_go_talk(r, who), "could not walk up to %s and talk" % who)
	check(r.here(last) and not done.has("dragon") and r.say.size() == 3, "talking to the three did not bring her in")
	check(_go_talk(r, "gracie") and done.has("dragon") and r.finished, "talking to her did not finish the Dragon")
	check(RoomLogic.open("U07", done).talkers.is_empty(), "they are all still standing there afterwards")
	# A car is lent, and he is on his own.
	wl.reset()
	wl.truck_gone = true
	wl.place_at_entrance("U07")
	var st := Street.open(wl, done, "med")
	st.phase = "over"
	st.step(DT, {})
	check(not wl.truck_gone and st.car_lent and wl.truck_ok(wl.truck, wl.truck_dir) and wl.truck.distance_to(wl.jack) < 200.0, "no car outside the Dragon")
	check(st.alone and st.partner_hidden, "Wang is still walking behind him")
	var path := _truck_path(wl.entrance("U08")["access_v"], 90.0)
	check(path.size() > 1, "the car cannot be driven to the White Tiger")
	wl.reset()
	# The White Tiger: alone, talk, then three come in, two take her, and the third cannot be beaten.
	for lvl in ["easy", "call_the_president"]:
		r = RoomLogic.open("U08", done, lvl)
		var b := r.brawl
		if not check(b != null and r.alone and b.phase == "idle" and b.stand.size() == 1, "the White Tiger is not set for him to walk in alone"):
			return
		for i in 120:
			r.step(DT, {"x": 0.0, "y": -1.0})
		check(b.phase == "idle", "the fight started before he spoke to anyone")
		check(_go_talk(r, "madam") and b.phase == "fight" and b.foes.size() == 3, "talking to her did not bring the three in")
		var ticks := 0
		while b.phase == "fight" and ticks < 60 * 40:
			r.step(DT, _brawl_bot(r))
			ticks += 1
		check(b.phase == "won" and b.fell and b.hp >= 1 and b.restarts == 0, "the fight that cannot be won did not end with him down: %s after %.0fs" % [b.phase, ticks / 60.0])
		check(b._who("miao")["state"] == "gone", "she was not carried out")
		for fo in b.foes:
			check(fo["hp"] > 900, "one of the three was hurt badly")
		check(b.def["then"] == "U10" and lines.has(b.def["after"]), "it does not cut to Gracie's place")
	done["white_tiger"] = true
	check(RoomLogic.open("U08", done).brawl == null, "the three are waiting at the White Tiger again")
	# Gracie's place.
	r = RoomLogic.open("U10", done)
	if not check(r.talkers.size() == 4 and r.alone, "nobody at Gracie's place"):
		return
	for who in ["wang", "eddie", "margo"]:
		check(_go_talk(r, who), "could not walk up to %s and talk" % who)
	check(_go_talk(r, "gracie") and done.has("gracie"), "talking to her did not finish Gracie's place")
	check(not RoomLogic.open("U10", done).alone, "Wang is not back with him after Gracie's")
	return "Dragon: 3 then Gracie; a car lent; White Tiger: talk, three in, she is carried out, he goes down; Gracie's place: 3 then Gracie"


# ---------- underground ----------

## The airport: walk toward the two women, six come in from every side, two carry one off, the other is
## shoved down, and the four who stay have to be beaten.
func test_airport():
	var game: Node = root.get_node("Game")
	var notes: Array[String] = []
	for lvl in ["easy", "med", "hard", "call_the_president"]:
		var r := RoomLogic.open("X03", {}, lvl)
		var b := r.brawl
		if not check(b != null and b.phase == "idle" and b.stand.size() == 2, "the arrivals room has no ambush waiting"):
			return
		check(r.pos.y > 400.0 and b.stand[0]["pos"].y < 200.0, "he does not come in at the near end with the women at the far end")
		# Nothing happens until he walks up the room.
		for i in 30:
			r.step(DT, {})
		check(b.phase == "idle" and b.foes.is_empty(), "the ambush started before he moved")
		var ticks := _walk_up(r)
		check(b.phase == "fight" and b.foes.size() == 6, "walking toward them did not bring six men: %s, %d" % [b.phase, b.foes.size()])
		var sides := {}
		for f in b.foes:
			sides["%d%d" % [int(f["pos"].x > 384.0), int(f["pos"].y > r.pos.y)]] = true
			check(r._floor_at(f["pos"]), "a man came in standing in the furniture at %s" % f["pos"])
		check(sides.size() >= 3, "they do not come from all sides: %s" % [sides.keys()])
		# He cannot walk out of it, and the two who take her cannot be stopped.
		var grab: Dictionary = b.foes[0]
		b.hit(grab, 99, Vector2.UP)
		check(grab["grab"] and b.alive(grab), "one of the two who take her was knocked down")
		var shoved := false
		var left_room := false
		var swung := false
		ticks = 0
		while b.phase == "fight" and ticks < 60 * 120:
			var inp := _brawl_bot(r)
			left_room = left_room or r.step(DT, inp)
			shoved = shoved or b._who("gracie")["state"] == "down"
			swung = swung or b.partner_swing > 0.0
			for f in b.foes:
				if not check(r._floor_at(f["pos"]) or f["state"] == "gone", "%s: a man walked into the furniture at %s" % [lvl, f["pos"]]):
					return
			ticks += 1
		check(b.phase == "won", "%s: the ambush was never won (%d restarts)" % [lvl, b.restarts])
		check(b._who("miao")["state"] == "gone" and shoved and not left_room, "she was not carried off, or the other was not shoved, or he walked out mid-fight")
		check(swung, "Wang did not fight")
		notes.append("%s %ds" % [lvl, ticks / 60] + (" (%d restarts)" % b.restarts if b.restarts > 0 else ""))
	# Knocked out, it starts again from the walk in.
	var r2 := RoomLogic.open("X03")
	_walk_up(r2)
	r2.brawl._hurt(r2.brawl.hp)
	check(r2.brawl.restarts == 1 and r2.brawl.phase == "idle" and r2.brawl.hp == r2.brawl.max_hp and r2.pos.y > 400.0, "being knocked out did not restart the ambush from the walk in")
	# Once it is won the room is quiet.
	check(RoomLogic.open("X03", {"airport": true}).brawl == null, "the ambush is still there after it was won")
	return ", ".join(notes)


## Up the room toward the two women, round the rows of seats in the middle.
func _walk_up(r: RoomLogic) -> int:
	var ticks := 0
	for to in [Vector2(290, 455), Vector2(290, 200)]:
		while r.brawl.phase == "idle" and r.pos.distance_to(to) > 6.0 and ticks < 900:
			r.step(DT, _toward(r, to))
			ticks += 1
	return ticks


func _toward(r: RoomLogic, to: Vector2) -> Dictionary:
	var d := to - r.pos
	return {"x": signf(d.x) if absf(d.x) > 4.0 else 0.0, "y": signf(d.y) if absf(d.y) > 4.0 else 0.0}


## Goes for the nearest man who can be hurt, and jabs when he is in reach.
func _brawl_bot(r: RoomLogic) -> Dictionary:
	var b := r.brawl
	var best := {}
	for f in b.foes:
		if b.alive(f) and not f["grab"] and (best.is_empty() or f["pos"].distance_to(r.pos) < best["pos"].distance_to(r.pos)):
			best = f
	if best.is_empty():
		return {}
	var d: Vector2 = best["pos"] - r.pos
	if d.length() > 30.0:
		d = r.toward(r.pos, best["pos"]) * 40.0      # round the furniture, as a player would
	if d.length() > 30.0 or b.face.dot(d.normalized()) < 0.5:
		return {"x": signf(d.x) if absf(d.x) > 6.0 else 0.0, "y": signf(d.y) if absf(d.y) > 6.0 else 0.0}
	return {"action": true}


func test_under_data():
	var all: Dictionary = (load("res://data/underworld.json") as JSON).data
	var game := root.get_node("Game")
	var rooms := 0
	var ledges := 0
	for cid in all["chapters"]:
		var c: Dictionary = all["chapters"][cid]
		check(wl.rooms.has(c["from_room"]) and wl.rooms.has(c["ends"]["room"]), "%s starts or ends in a room that is not built" % cid)
		check(game.chapter_at(c["from_room"], int(c["from_mark"])) == cid, "%s: its way down is not found from the room" % cid)
		for key in c["rooms"]:
			var room: Dictionary = all["rooms"][key]
			rooms += 1
			if room["art"] == "":
				continue   # a filler room: a blank box until it is painted
			var tex: Texture2D = load("res://" + room["art"])
			check(tex != null and room["x"] + room["w"] <= tex.get_width(), "%s: art missing or too small" % key)
			for e in [room["entry"], room["exit"]]:
				check(not e.has("x") or (e["x"] > 30 and e["x"] < 738), "%s: a way in or out is off the room" % key)
			for l in room["ledges"]:
				ledges += 1
				check(l[0] >= 0 and l[0] + l[2] <= 768 and l[1] < all["floor_y"], "%s: ledge %s is outside its room" % [key, l])
				# every ledge can be got onto by Jack, who jumps lower: from the lane, or from a ledge it steps up from
				var ok: bool = all["floor_y"] - l[1] <= 142.0
				for m in room["ledges"]:
					var gap: float = maxf(0.0, maxf(m[0] - (l[0] + l[2]), l[0] - (m[0] + m[2])))
					if m != l and m[1] > l[1] and m[1] - l[1] <= 142.0 and gap <= 120.0:
						ok = true
				check(ok, "%s: nothing to jump from onto the ledge at %s" % [key, l])
		for m in c["party"]:
			if m["kind"] == "ally":
				var sheet: Texture2D = load("res://%s/side.png" % m["dir"])
				check(sheet != null and sheet.get_size() == Vector2(2560, 256), "%s: side sheet missing or not 20 x 2 cells" % m["id"])
			else:
				check(ResourceLoader.exists("res://%s/side_R.png" % m["dir"]) and ResourceLoader.exists("res://%s/side_L.png" % m["dir"]), "%s: no side sheets" % m["id"])
	for key in all["rooms"]:
		var rm: Dictionary = all["rooms"][key]
		for f in [rm["art"], rm.get("art_open", "")]:
			check(f == "" or ResourceLoader.exists("res://" + f), "%s: no painting at %s" % [key, f])
	for p in all["people"]:
		check(ResourceLoader.exists("res://%s_R.png" % p["sheet"]) and ResourceLoader.exists("res://%s_L.png" % p["sheet"]), "%s: no sheet" % p["name"])
	for b in all["bosses"]:
		for seg in b["defeat"]:
			var old: bool = String(seg["dir"]).begins_with("cast")
			check(ResourceLoader.exists("res://%s/%s_%s.png" % [seg["dir"], seg["strip"], "right" if old else "R"]), "%s: no %s" % [b["id"], seg["strip"]])
	check(game.route_from("U12", 2) == "" and game.locked_by("U12", 2) == "Gracie's place", "the Wing Kong is open before Gracie's place: '%s'" % game.locked_by("U12", 2))
	check(game.objective() == "Drive Wang to the airport" and game.next_step()["room"] == "X03", "the story does not start at the airport")
	check(game.route_from("U15", 4) == "", "the second descent is open before the first is done")
	game.done = {"wing_kong": true}
	check(game.route_from("U15", 4) == "rescue", "the second descent did not open after the first")
	game.done = {}
	for b in all["bosses"]:
		for a in b["attacks"]:
			for side in ["left", "right"]:
				var f: String = "res://%s/%s_%s.png" % [a["dir"], a["strip"], side.left(1).to_upper()] if a.has("dir") else "res://cast/attacks/%s_%s.png" % [a["strip"], side]
				check(ResourceLoader.exists(f), "%s: no %s strip for %s" % [b["id"], side, a["strip"]])
	for id in all["foe_types"]:
		var t: Dictionary = all["foe_types"][id]
		for side in ["L", "R"]:
			check(ResourceLoader.exists("res://%s/side_%s.png" % [t["art"]["dir"], side]), "%s: no side sheet" % id)
			for a in t["attacks"]:
				check(ResourceLoader.exists("res://%s/%s_%s.png" % [t["art"]["dir"], a["strip"], side]), "%s: no %s strip" % [id, a["strip"]])
	for who in UnderLogic.HEROES:
		if who == "third":
			continue            # drawn through whichever party member the data names
		var def: Dictionary = UnderLogic.HEROES[who]
		var dir: String = root.get_node("Game").get_script().resource_path.get_base_dir().get_base_dir() + "/round2/Heroes/" + ("Jack_Additions" if who == "jack" else "Wang_Fedora") + "/"
		var clips: Array = ["miss", "lucky"] if who == "jack" else []
		for a in def["light"] + [def["heavy"]] + ([def["air"]] if not def["air"].is_empty() else []):
			clips.append(a["clip"])
		for c in clips:
			check(ResourceLoader.exists(dir + c + "_R.png") and ResourceLoader.exists(dir + c + "_L.png"), "%s: no strip for %s" % [who, c])
	check(rooms == 44, "expected 44 rooms in the two chapters, found %d" % rooms)
	return "%d rooms in five chapters, %d ledges, each with something to jump from" % [rooms, ledges]


func _idle(u: UnderLogic, ticks: int, inp := {}) -> String:
	var got := ""
	for i in ticks:
		got = u.step(DT, inp)
		if got != "":
			break
	return got


## Past the lift ride or the rope, to where the room can be played.
func _settle(u: UnderLogic) -> void:
	for i in 400:
		if not u.in_transition():
			return
		u.step(DT, {})


func test_under_moves():
	var u := UnderLogic.open("wing_kong", "med", "jack", true)
	_settle(u)
	var h := u.hero
	check(u.room["key"] == "N01" and u.on_floor(h) and is_equal_approx(h.pos.x, 90.0), "does not start at the foot of the stairs in the Ho Tai storeroom: %s" % h.pos)
	check(u.partner.kind == "wang" and u.party.is_empty(), "Jack's partner should be Wang, and nobody else on the first descent")
	# Jump heights: Jack's, a tapped one, and Wang's, which is higher.
	var tops := {}
	for who in ["jack", "wang"]:
		var v := UnderLogic.open("wing_kong", "med", who, true)
		_settle(v)
		var top := v.hero.pos.y
		v.step(DT, {"jump": true, "jump_held": true})
		for i in 90:
			v.step(DT, {"jump_held": true})
			top = minf(top, v.hero.pos.y)
		tops[who] = v.floor_y - top
	check(tops["jack"] > 144.0 and tops["jack"] < 160.0 and tops["wang"] > tops["jack"] + 15.0, "jump heights %s" % tops)
	var top := h.pos.y
	u.step(DT, {"jump": true, "jump_held": true})
	for i in 90:
		u.step(DT, {})
		top = minf(top, h.pos.y)
	check(u.floor_y - top < tops["jack"] * 0.6, "a tapped jump is not shorter: %.0f" % (u.floor_y - top))
	# The way back up is at the stairs, and only when up is pressed.
	check(_idle(u, 30, {}) == "" and u.hint.contains("back up"), "standing at the stairs: '%s'" % u.hint)
	var v2 := UnderLogic.open("wing_kong", "med", "jack", true)
	_settle(v2)
	check(_idle(v2, 5, {"y": -1.0}) == "back", "pressing up at the stairs did not go back up")
	# Through the storeroom door: nothing at the far wall until he is at the door and presses up.
	for i in 400:
		u.step(DT, {"x": signf(716.0 - h.pos.x) if absf(716.0 - h.pos.x) > 8.0 else 0.0})
	check(u.room["key"] == "N01" and u.hint.contains("Door"), "no prompt at the storeroom door: '%s'" % u.hint)
	u.step(DT, {"y": -1.0})
	_settle(u)
	check(u.room["key"] == "N02", "the door did not lead to the dusty storeroom")
	# The lift behind the wall: it is ridden, with its own paintings, and the water comes up in it.
	for i in 400:
		u.step(DT, {"x": signf(700.0 - h.pos.x) if absf(700.0 - h.pos.x) > 8.0 else 0.0})
	u.step(DT, {"y": -1.0})
	var rode := 0
	var flooded := false
	for i in 600:
		u.step(DT, {})
		if u.in_transition() and u.trans["phase"] == "ride":
			rode += 1
			flooded = flooded or (u.trans["floods"] and u.trans["inside"].size() == 2)
		if not u.in_transition():
			break
	check(rode > 150 and flooded, "the lift was not ridden from the inside with the water coming up (%d ticks)" % rode)
	check(u.room["key"] == "A2" and h.state == "swim", "the lift did not flood them out into the Upside-Down Hell: %s %s" % [u.room["key"], h.state])
	var x0 := h.pos.x
	_idle(u, 60, {"x": 1.0})
	check(h.pos.x - x0 > 100.0 and h.pos.x - x0 < 140.0, "swim speed: %.0f px in a second" % (h.pos.x - x0))
	check(u.partner.state == "swim", "Wang is not swimming too")
	# Up to the surface is the way out, and it leads to the grate room on foot.
	_idle(u, 400, {"y": -1.0})
	_settle(u)
	check(u.room["key"] == "A3" and h.state != "swim" and is_equal_approx(h.pos.y, u.floor_y), "the surface did not lead to A3: %s %s" % [u.room["key"], h.state])
	# Ledges: up onto the lowest one in this room from the lane, with a real jump, and back off it.
	var low: Array = []
	for l in u.room["ledges"]:
		if u.floor_y - l[1] <= 142.0 and (low.is_empty() or l[1] > low[1]):
			low = l
	if check(not low.is_empty(), "A3 has no ledge to test a jump on"):
		h.pos.x = low[0] + low[2] * 0.5
		u.step(DT, {"jump": true, "jump_held": true})
		_idle(u, 80, {"jump_held": true})
		check(is_equal_approx(h.pos.y, low[1]) and u.on_floor(h), "did not land on the ledge at %s: %s" % [low, h.pos])
		_idle(u, 200, {"x": -1.0})
		check(is_equal_approx(h.pos.y, u.floor_y), "did not fall back to the lane: %s" % h.pos)
	# The ladder: nothing happens until he is at it and presses up; then he climbs out of the top.
	check(_idle(u, 20, {"y": -1.0}) == "" and u.room["key"] == "A3" and not u.in_transition(), "pressing up away from the ladder did something")
	for i in 300:
		u.step(DT, {"x": signf(558.0 - h.pos.x) if absf(558.0 - h.pos.x) > 8.0 else 0.0})
	check(u.hint.contains("Ladder"), "no prompt at the ladder: '%s'" % u.hint)
	u.step(DT, {"y": -1.0})
	check(u.in_transition() and h.state == "climb", "up at the ladder did not start the climb")
	var y0 := h.pos.y
	_idle(u, 30, {})
	check(h.pos.y < y0 - 100.0, "he is not going up the ladder")
	_settle(u)
	check(u.room["key"] == "A4", "the ladder did not lead to A4")

	# Jack against Thunder in the Iron Basin: the jab always lands; the big punch misses about a quarter of the
	# time and about a third of those land anyway.
	u = UnderLogic.open("wing_kong", "med", "jack", true)
	_settle(u)
	u._enter_room(u.keys.find("N05"))
	h = u.hero
	var th: Dictionary = u.boss
	check(not th.is_empty() and th["def"]["id"] == "thunder" and th["state"] == "wait" and not u.clear(), "Thunder is not holding the Iron Basin")
	_idle(u, 60, {"x": float(u.flow())})
	check(u.fighting(), "Thunder did not come alive when Jack walked in")
	h.pos.x = 30.0 if u.room["west"] else u.width() - 30.0
	_idle(u, 30, {"x": float(u.flow())})
	check(u.room["key"] == "N05" and not u.in_transition(), "walked out of the Iron Basin past Thunder")
	u.partner.rest = 9999.0   # Wang stands back while the hits are measured
	u.safe_t = 9999.0
	th["hp"] = 100000
	var jabs := 0
	for i in 40:
		th["state"] = "recover"
		th["t"] = 0.0
		h.pos = Vector2(th["pos"].x - 60.0, u.floor_y)
		h.facing = 1
		h.state = "idle"
		var before: int = th["hp"]
		u.step(DT, {"action": true})
		_idle(u, 24, {})
		jabs += before - th["hp"]
	check(jabs == 40, "40 jabs did %d" % jabs)
	var swings := 400
	var before_hp: int = th["hp"]
	for i in swings:
		th["state"] = "recover"
		th["t"] = 0.0
		h.pos = Vector2(th["pos"].x - 70.0, u.floor_y)
		h.facing = 1
		h.state = "idle"
		u.safe_t = 9999.0
		u.step(DT, {"alt": true})
		_idle(u, 40, {})
	var miss := float(u.whiffs) / swings
	var lucky := float(u.accidental) / maxf(1.0, u.whiffs)
	check(miss > 0.18 and miss < 0.32, "the big punch missed %.0f%% of the time" % (miss * 100.0))
	check(lucky > 0.22 and lucky < 0.48, "%.0f%% of the misses landed by accident" % (lucky * 100.0))
	check(before_hp - th["hp"] == (swings - u.whiffs) * 4 + u.accidental * 6, "big punch damage does not add up: %d" % (before_hp - th["hp"]))

	# Wang: three presses are three different hits, 1 + 1 + 2, faster than one of Jack's big punches; a flying kick.
	u = UnderLogic.open("wing_kong", "med", "wang", true)
	_settle(u)
	u._enter_room(u.keys.find("N05"))
	h = u.hero
	th = u.boss
	check(u.partner.kind == "jack" and u.max_hp < 12, "Wang's partner should be Jack, and Wang takes less")
	_idle(u, 60, {"x": float(u.flow())})
	u.partner.rest = 9999.0
	u.safe_t = 9999.0
	th["hp"] = 1000
	th["state"] = "recover"
	th["t"] = -10.0
	h.pos = Vector2(th["pos"].x - 55.0, u.floor_y)
	h.facing = 1
	h.state = "idle"
	var clips: Array = []
	var ticks := 0
	for n in 3:
		u.step(DT, {"action": true})
		clips.append(h.atk["clip"])
		while h.state == "attack" and ticks < 200:
			u.step(DT, {})
			ticks += 1
	check(clips == ["combo1", "combo2", "combo3"], "Wang's three presses were %s" % [clips])
	check(1000 - th["hp"] == 4, "the combo did %d" % (1000 - th["hp"]))
	check(ticks * DT < 1.0, "the combo took %.2f s" % (ticks * DT))
	th["hp"] = 1000
	th["t"] = -10.0
	h.pos = Vector2(th["pos"].x - 130.0, u.floor_y)
	h.state = "idle"
	u.step(DT, {"jump": true, "jump_held": true})
	_idle(u, 6, {"jump_held": true})
	u.step(DT, {"action": true, "jump_held": true})
	check(h.state == "attack" and h.atk["clip"] == "flying_kick" and h.vel.x > 300.0, "no flying kick in the air")
	_idle(u, 60, {"jump_held": true})
	check(1000 - th["hp"] == 2, "the flying kick did %d" % (1000 - th["hp"]))

	# Being hit: the wind-up is seen first; ducking avoids what is aimed at the head; beaten restarts the room.
	u = UnderLogic.open("rescue", "med", "jack", true)
	_settle(u)
	check(u.party.size() == 8 and u.party[0]["id"] == "Egg_Shen", "Egg, five fighters and (later) the two brides should make the party")
	_idle(u, 3, {})
	check(u.party[6]["state"] == "away" or u.room_i >= u.party[6]["from_i"], "the brides are with the party before the wedding")
	u._enter_room(u.keys.find("K3"))
	h = u.hero
	var li: Dictionary = u.boss
	li["hp"] = 100000
	_idle(u, 30, {"x": float(u.flow())})
	var hp0 := u.hp
	var wind := 0
	var ducked := false
	for i in 1500:
		var was: String = li["state"]
		var high: bool = li["def"]["attacks"][li["attack"] % 2].get("high", false)
		u.step(DT, {"y": 1.0} if high else {})
		if li["state"] == "windup" and not high:
			wind += 1
		if was == "strike" and li["state"] == "recover" and high:
			ducked = true
			check(u.hp == hp0, "ducking did not avoid the lightning bolt")
		if u.hp < hp0:
			break
	check(ducked, "never saw a lightning bolt to duck")
	check(u.hp == hp0 - 1 and wind >= 29, "the piercers took %d after a wind-up of %d ticks" % [hp0 - u.hp, wind])
	check(u.safe_t > 0.9, "no moment of safety after being hit")
	u.hp = 1
	u.safe_t = 0.0
	for i in 1500:
		u.safe_t = 0.0
		u.step(DT, {})
		if h.state == "down":
			break
	check(h.state == "down", "Jack was never knocked down")
	_idle(u, 110, {})
	# Ordinary men: seven come through the storeroom door, three in the room at a time, one swinging at a time.
	var w := UnderLogic.open("wing_kong", "med", "jack", true)
	_settle(w)
	w._enter_room(w.keys.find("N02B"))
	check(w.foes.size() == 3 and w.waiting.size() == 4 and not w.clear(), "the storeroom should open with three of seven in it: %d + %d" % [w.foes.size(), w.waiting.size()])
	w.safe_t = 9999.0
	var most := 0
	var swinging := 0
	for i in 60 * 90:
		w.safe_t = 9999.0
		w.step(DT, _under_bot(w))
		var up := 0
		var sw := 0
		for f in w.foes:
			if w.alive(f):
				up += 1
			if f["state"] in ["windup", "strike"]:
				sw += 1
		most = maxi(most, up)
		swinging = maxi(swinging, sw)
		if w.clear():
			break
	check(w.clear() and w.foes.size() == 7 and w.defeated.has("N02B"), "the seven were not all put down: %d came in, %d waiting" % [w.foes.size(), w.waiting.size()])
	# The partner takes a man of his own rather than trailing the player.
	var w2 := UnderLogic.open("wing_kong", "med", "jack", true)
	_settle(w2)
	w2._enter_room(w2.keys.find("N02B"))
	var apart := 0
	var swung := false
	for i in 60 * 6:
		w2.safe_t = 9999.0
		w2.step(DT, {})      # the player stands still
		if absf(w2.partner.pos.x - w2.hero.pos.x) > 120.0:
			apart += 1
		swung = swung or w2.partner.state == "attack"
	var hurt := 0
	for f in w2.foes:
		hurt += int(f["max_hp"]) - int(f["hp"])
	check(apart > 60 and swung and hurt > 0, "the partner did not go and fight on his own: apart %d ticks, swung %s, damage %d" % [apart, swung, hurt])
	check(most == 3 and swinging == 1, "at most %d standing and %d swinging at once" % [most, swinging])
	check(u.hp == u.max_hp and u.room["key"] == "K3" and u.boss["state"] == "wait" and is_equal_approx(h.pos.x, u.entry_x()), "being beaten did not restart the room")
	return "jumps %.0f / %.0f px, ledges, doors, ladder, swimming; big punch missed %.0f%%, %.0f%% of those by accident; Wang's combo; duck; defeat" % [tops["jack"], tops["wang"], miss * 100.0, lucky * 100.0]


## A player who takes each room the way it is meant to be left and fights sensibly:
## back off during a wind-up, then hit.
func _under_bot(u: UnderLogic) -> Dictionary:
	var h := u.hero
	if u.in_transition():
		return {"y": -1.0} if u.trans.get("floods", false) else {}     # up at the air gap while the lift fills
	if not u.prompt.is_empty():
		return {u.prompt["key"]: true} if u.prompt["t"] > 0.2 else {}
	if not u.crawl_done:
		return {} if (u.looking() or u.about_to_look()) else {"x": float(u.flow())}
	if float(u.room["swim_top"]) > 0.0 and u.room.has("exit_x"):
		for hg in u.hangers:
			if hg["up"] and hg["pos"].distance_to(h.pos + Vector2(0, -20.0)) < 70.0:
				return {"action": true}
		var sx: float = float(u.room["exit_x"]) - h.pos.x
		return {"x": signf(sx) if absf(sx) > 20.0 else 0.0, "y": -1.0}
	if u.clear():
		for l in u.room.get("locks", []):
			if not u.freed.has(l["frees"]):
				var lx: float = float(l["x"]) - h.pos.x
				return {"x": signf(lx)} if absf(lx) > 10.0 else {"y": -1.0}
	if not u.clear():
		var b: Dictionary = u.nearest_foe(h.pos.x)
		for f in u.foes:
			if f["state"] in ["windup", "strike"]:
				b = f   # whoever is about to swing is the one to deal with
		if b.is_empty():
			return {}
		var dx: float = b["pos"].x - h.pos.x
		var toward := signf(dx)
		if b["state"] in ["wait"]:
			return {"x": float(u.flow())}
		if b["state"] in ["windup", "strike"]:
			# duck what is aimed at the head; step through to his back for the rest
			if b["def"]["attacks"][b["attack"] % b["def"]["attacks"].size()].get("high", false):
				return {"y": 1.0}
			var behind: float = b["pos"].x - b["facing"] * 50.0
			return {"x": signf(behind - h.pos.x)} if absf(behind - h.pos.x) > 8.0 else {}
		if h.state == "attack":
			return {"action": h.kind == "wang" and b["state"] == "recover"}
		if h.busy():
			return {}
		if absf(dx) > 40.0 * u.scale:
			return {"x": toward}
		if h.facing != int(toward):
			return {"x": toward}
		if b["boss"] and b["state"] != "recover":
			return {}
		if h.kind == "wang":
			return {"action": true}
		return {"alt": true} if (b["t"] < 0.1 or not b["boss"]) else {"action": true}
	var ex: Dictionary = u.room["exit"]
	match ex["kind"]:
		"edge":
			return {"x": float(u.flow())}
		"swim_up":
			return {"y": -1.0}
	var dx: float = u.exit_x() - h.pos.x
	return {"x": signf(dx)} if absf(dx) > 10.0 else {"y": -1.0}


## Both chapters, start to finish, as Jack and as Wang, on every difficulty, with real input and nothing skipped.
func test_under_routes():
	var notes: Array[String] = []
	var fought := {"wing_kong": 6, "rescue": 7}
	var prompts := {"wing_kong": 1, "rescue": 5}      # Thunder once; Rain, Lo Pan twice, Thunder, Lightning
	var skipped := ["A4", "N04", "B3", "B1", "B2"]     # told in stills
	for cid in fought:
		for who in ["jack", "wang"]:
			var times: Array[String] = []
			for lvl in ["easy", "med", "hard", "call_the_president"]:
				var u := UnderLogic.open(cid, lvl, who)
				var seen: Array = []
				var got := ""
				var falls := 0
				var was_down := false
				var ticks := 0
				while ticks < 60 * 60 * 15:
					ticks += 1
					got = u.step(DT, _under_bot(u))
					if seen.is_empty() or seen[-1] != u.room["key"]:
						seen.append(u.room["key"])
					if u.hero.state == "down" and not was_down:
						falls += 1
					was_down = u.hero.state == "down"
					if got != "":
						break
					var p := u.hero.pos
					if not check(is_finite(p.x) and p.x >= 0.0 and p.x <= u.width() and p.y <= u.floor_y + 0.5 and p.y > -400.0, "%s %s %s: out of bounds at %s in %s" % [cid, who, lvl, p, u.room["key"]]):
						return null
				check(got == "end", "%s as %s on %s: never reached the end (room %s after %d s)" % [cid, who, lvl, u.room["key"], ticks / 60])
				var want: Array = []
				for key in u.keys:
					if not key in skipped:
						want.append(key)
				check(seen == want, "%s as %s on %s: rooms were not taken once each in order: %s" % [cid, who, lvl, seen])
				check(u.defeated.size() >= fought[cid], "%s as %s on %s: beat %d of %d" % [cid, who, lvl, u.defeated.size(), fought[cid]])
				check(u.prompt_hits >= prompts[cid] and u.prompt_misses == 0, "%s as %s on %s: %d reflex moments met, %d missed" % [cid, who, lvl, u.prompt_hits, u.prompt_misses])
				if cid == "wing_kong":
					check(u.freed.size() == 2 and u.drowned == 0 and u.seen == 0, "%s on %s: locks %d, drowned %d, seen %d" % [who, lvl, u.freed.size(), u.drowned, u.seen])
				times.append("%ds%s" % [ticks / 60, "" if falls == 0 else " (%d falls)" % falls])
			notes.append("%s/%s %s" % [cid, who, " ".join(times)])
	return "; ".join(notes)


## The things the agreed plan adds under the Wing Kong, one at a time.
func test_under_plan():
	var u := UnderLogic.open("wing_kong", "med", "jack")
	# the lift floods: let go of up and he drowns, and it starts again from the stall
	u._enter_room(u.keys.find("N02"))
	u.trans = {}
	var guard := 0
	while not u.in_transition() and guard < 60 * 30:
		u.step(DT, _under_bot(u))
		guard += 1
	while u.trans.get("phase", "") != "ride" and guard < 60 * 40:
		u.step(DT, {})
		guard += 1
	check(u.trans.get("floods", false), "the lift down does not flood")
	for i in 60 * 12:
		u.step(DT, {})
		if u.drowned > 0:
			break
	check(u.drowned == 1 and u.in_transition() and u.room["key"] == "N02", "standing in the flooding lift without swimming up did not drown him and start the lift again")
	while u.in_transition():
		u.step(DT, {"y": -1.0})
	check(u.room["key"] == "A2" and u.air > 0.9 and u.hangers.size() == 7, "holding up did not get him out of the lift with his air, into the water with things hanging in it: %s %.2f %d" % [u.room["key"], u.air, u.hangers.size()])
	# they are somewhere else each time, and never wall the water off
	var first: Array = []
	for hg in u.hangers:
		first.append(hg["pos"])
		check(hg["pos"].y > float(u.room["swim_top"]) + 50.0 and hg["pos"].y < u.floor_y, "something hangs outside the water")
	u._enter_room(u.room_i)
	var moved := 0
	for i in u.hangers.size():
		moved += int(u.hangers[i]["pos"] != first[i])
	check(moved >= 5, "what hangs in the water is in the same place every time")
	# swimming into one tangles him and costs air; doing nothing drowns him back to the lift
	var before := u.air
	u.hero.pos = u.hangers[0]["pos"] + Vector2(0, 20.0)
	u.trans = {}
	u.step(DT, {})
	u.step(DT, {})
	check(u.tangled > 0.0 and u.air < before - 0.07 and not u.hangers[0]["up"], "swimming into one did not tangle him")
	u.hero.pos = u.hangers[1]["pos"] + Vector2(-60.0, 20.0)
	for i in 60:
		u.step(DT, {})
	before = u.air
	u.step(DT, {"action": true})
	check(not u.hangers[1]["up"] and u.air < before - 0.03 and u.tangled <= 0.0, "a punch did not knock one aside at the cost of a breath")
	for i in 60 * 30:
		u.step(DT, {})
		if u.drowned > 1:
			break
	check(u.drowned == 2 and u.trans.get("floods", false) and u.room["key"] == "A2", "running out of air in the water did not put him back in the stalled lift")
	# the capture is told in stills and the story picks up in the Iron Basin
	u = UnderLogic.open("wing_kong", "med", "jack")
	u.auto_cut = false
	u._enter_room(u.keys.find("A3"))
	u.trans = {}
	guard = 0
	while u.cut.is_empty() and guard < 60 * 30:
		u.step(DT, _under_bot(u))
		guard += 1
	check(u.cut.size() == 4, "climbing to the grate did not start the stills")
	for i in 30:
		u.step(DT, {"x": 1.0})
	check(u.cut.size() == 4 and u.room["key"] == "A3", "the stills went by on their own")
	for i in 4:
		u.cut_next()
	check(u.room["key"] == "N05" and not u.boss.is_empty(), "the stills did not end in the Iron Basin with Thunder")
	check(u.say.has("basin"), "nothing is said on waking in the Iron Basin")
	# Thunder: to half, then the moment. Missing it gives him a quarter back.
	var th: Dictionary = u.boss
	while u.in_transition():
		u.step(DT, {})
	u._hit(th, 999)
	check(th["hp"] == th["max_hp"] / 2 and not u.prompt.is_empty() and u.alive(th), "Thunder at half did not bring the reflex moment")
	var frozen: Vector2 = u.hero.pos
	for i in 40:
		u.step(DT, {"x": 1.0})
	check(not u.prompt.is_empty() and u.hero.pos == frozen, "the world did not hold still for the moment")
	for i in 8:
		u.step(DT, {})
	check(u.prompt.is_empty() and u.prompt_misses == 1 and th["hp"] > th["max_hp"] / 2 + 2, "missing the moment did not give him a quarter back: %d of %d" % [th["hp"], th["max_hp"]])
	u._hit(th, 999)
	var wrong: String = "jump" if u.prompt["key"] != "jump" else "alt"
	u.step(DT, {wrong: true})
	check(u.prompt.is_empty() and u.prompt_misses == 2, "the wrong button counted")
	u._hit(th, 999)
	u.step(DT, {u.prompt["key"]: true})
	check(u.prompt.is_empty() and not u.alive(th) and u.prompt_hits == 1, "the right button did not finish it")
	# Eddie is with them from here, and is never the one played
	var eddie := {}
	for m in u.party:
		if m["id"] == "Eddie":
			eddie = m
	for i in 30:
		u.step(DT, {})
	check(not eddie.is_empty() and eddie["state"] != "away", "Eddie is not with them after the Iron Basin")
	u.swap()
	u.swap()
	check(u.hero.kind in ["jack", "wang"], "the swap reached someone else")
	# detention: seen if he moves while they look; the fight waits for the crawl; two locks; then eleven follow
	u._enter_room(u.keys.find("N06"))
	u.trans = {}
	check(not u.crawl_done and u.foes.size() == 2, "detention does not start with the crawl")
	while not u.looking():
		u.step(DT, {})
	u.step(DT, {"x": 1.0})
	check(u.seen == 1 and u.hero.pos.x < 80.0, "moving while they looked was not seen")
	u.trans = {}
	for i in 60 * 5:
		u.step(DT, {})
	for f in u.foes:
		check(f["state"] == "wait", "a guard came for him while he was under the walkway")
	guard = 0
	while not u.clear() and guard < 60 * 120:
		u.step(DT, _under_bot(u))
		guard += 1
	check(u.crawl_done and u.clear() and u.seen == 1, "the crawl and the guards could not be got past")
	var out := 0
	for m in u.party:
		out += int(m["state"] != "away")
	check(out == 1, "someone is out of the cells before the lock is opened")
	for i in 60 * 6:
		u.step(DT, {"x": 1.0})
	check(u.room["key"] == "N06", "he left detention with the cells shut")
	guard = 0
	while u.room["key"] == "N06" and guard < 60 * 60:
		u.step(DT, _under_bot(u))
		guard += 1
	out = 0
	for m in u.party:
		out += int(m["state"] != "away")
	check(u.freed.size() == 2 and out == 11 and u.say.has("lock_open") and u.say.has("gracie_free"), "the two locks did not let ten out to follow with Eddie: %d locks, %d following" % [u.freed.size(), out])
	# Gracie is gone by the last room
	u._enter_room(u.keys.find("E2"))
	u.trans = {}
	for i in 10:
		u.step(DT, {})
	for m in u.party:
		if m["id"] == "Gracie":
			check(m["state"] == "away" and u.say.has("gracie_grabbed"), "Gracie is still with them at the end")
	return "flood, hanging figures, drowning, stills, Thunder's moment, Eddie, the crawl, two locks, ten followers, Gracie taken"


## The systems that are switched on from data, each on rules handed in here rather than on any room of the game.
func test_under_systems():
	var rules := {
		"stars": {"rescue": [{"name": "Third"}]},
		"edge": {"rescue": true},
		"boost": {"rescue": {"from": "G3", "not": ["jack"], "hit": 2.0, "jump": 1.2}},
		"solo": {"rescue": ["H3", "H4"]},
		"absent": {"rescue": {"wang": ["H3", "H4"]}},
		"moments": {
			"a": {"as": "jack", "hit": {"flag": "thin", "say": "go"}, "miss": {"say": "stuck"}},
			"b": {"must": true, "hit": {"away": "third", "until": "H3"}}},
		"rooms": {
			"G2": {"hide": {"every": 3.0, "look": 1.0, "gaps": [200, 400, 600]}},
			"G4": {"timed": 6.0, "hurdles": [300, 500]},
			"H1": {"prompt_in": ["a", "b"]},
			"H4": {"fewer_if": {"thin": 1}}}}
	var u := UnderLogic.open("rescue", "med", "jack", false, rules)
	u.trans = {}
	# three to play, round and round
	check(u.stars.size() == 3 and u.stars[2].def["name"] == "Third", "no third fighter")
	for i in 90:
		u.step(DT, {})      # down the rope
	var order: Array = [u.hero.kind]
	for i in 3:
		u.swap()
		u.hero.rest = 0.0
		for j in 40:
			u.step(DT, {})
		order.append(u.hero.kind)
	check(order == ["jack", "wang", "third", "jack"], "swap does not go round the three: %s" % [order])
	var drawn := 0
	for m in u.party:
		drawn += int(m["id"] == "Third" and m["pos"] == u.stars[2].pos)
	check(drawn == 1, "the third fighter has nothing standing where he is")
	# down: control goes to the next; hold down over him for two seconds and he is up at half
	u._enter_room(u.keys.find("H3"))
	check(u.stars[1].state == "away", "a fighter named absent is there")
	u._enter_room(u.keys.find("H4"))
	check(u.stars[1].state != "away" and u.foes.size() + u.waiting.size() == 2, "he did not come back, or the room thinned out unasked")
	u._enter_room(u.keys.find("I1"))
	u.trans = {}
	u.hp = 1
	u.safe_t = 0.0
	u._hurt(5, 1)
	var jack: UnderLogic.Fighter = u.stars[0]
	for i in 60:
		u.safe_t = 9.0
		u.step(DT, {})
	check(jack.state == "down" and u.hero != jack and u.jumps == 1, "going down did not hand control on")
	for f in u.foes:
		f["state"] = "gone"
	u.hero.pos.x = jack.pos.x + 200.0
	for i in 150:
		u.step(DT, {"y": 1.0})
	check(jack.state == "down", "he was helped up from across the room")
	u.hero.pos.x = jack.pos.x
	for i in 100:
		u.step(DT, {"y": 1.0})
	check(jack.state == "down" and u.fallen_near() == jack, "he was up in under two seconds")
	for i in 30:
		u.step(DT, {"y": 1.0})
	check(jack.state != "down" and u.revived == 1 and u.hps["jack"] == int(ceil(u._full("jack") / 2.0)), "holding down over him did not bring him back at half")
	# all three down: the room starts again with everyone whole
	u.defeated.clear()
	u._enter_room(u.keys.find("I1"))
	u.trans = {}
	for f in u.stars:
		if f != u.hero:
			f.state = "down"
			u.hps[f.kind] = 0
	u.hp = 1
	u.safe_t = 0.0
	u._hurt(5, 1)
	for i in 150:
		u.safe_t = 9.0
		u.step(DT, {})
	var whole := true
	for f in u.stars:
		whole = whole and f.up() and u.hps[f.kind] == u._full(f.kind)
	check(whole and u.hp == u.max_hp and u.room["key"] == "I1", "all three down did not restart the room with everyone whole")
	# edge battles: the rest stand at the sides swinging while the room is fought
	u.trans = {}
	var at_edge := 0
	var fighters := 0
	for i in 600:
		u.safe_t = 9.0
		for f in u.foes:
			f["hp"] = 100000       # the ones you play would win it before it could be looked at
		u.step(DT, {"x": float(u.flow())} if i < 60 else {})
	for m in u.party:
		if m["fights"] and m["state"] != "away" and m["id"] != "Third":
			fighters += 1
			at_edge += int(m["edge"] and (m["pos"].x < 240.0 or m["pos"].x > u.width() - 240.0))
	check(u.room["key"] == "I1" and fighters >= 4 and at_edge == fighters, "%d of %d fighters were at the edges" % [at_edge, fighters])
	# the boost: not Jack; harder hits and a higher jump
	var tops := {}
	for who in ["jack", "wang"]:
		for key in ["G1", "G3"]:
			var v := UnderLogic.open("rescue", "med", who, false, rules)
			v._enter_room(v.keys.find(key))
			v.trans = {}
			v.step(DT, {"jump": true, "jump_held": true})
			var top := 0.0
			for i in 90:
				v.step(DT, {"jump_held": true})
				top = maxf(top, v.floor_y - v.hero.pos.y)
			tops[who + key] = top
	check(is_equal_approx(tops["jackG1"], tops["jackG3"]) and tops["wangG3"] > tops["wangG1"] * 1.3, "the boost on jumps: %s" % [tops])
	# hiding: caught in the open when they look; safe in a gap
	u = UnderLogic.open("rescue", "med", "jack", false, rules)
	u._enter_room(u.keys.find("G2"))
	u.trans = {}
	for i in 60 * 3:
		u.step(DT, {})
	check(u.seen == 1, "standing in the open while they looked was not seen")
	u.trans = {}
	var guard := 0
	while u.room["key"] == "G2" and guard < 60 * 60:
		guard += 1
		var to := -1.0
		for g in u.room["hide"]["gaps"]:
			if float(g) > u.hero.pos.x + 20.0 and to < 0.0:
				to = float(g)
		var safe: bool = not u.looking() and not u.about_to_look() and u.room_t > 0.2
		var inp := {}
		if u.in_transition():
			inp = {}
		elif u.hidden() and not safe:
			inp = {}
		elif to < 0.0:
			inp = {"x": 1.0} if safe or not u.hidden() else {}
		elif absf(to - u.hero.pos.x) > 6.0:
			inp = {"x": signf(to - u.hero.pos.x)} if (safe or not u.hidden()) else {}
		u.step(DT, inp)
	check(u.room["key"] == "G3" and u.seen <= 3, "gap to gap did not get through: %s, seen %d" % [u.room["key"], u.seen])
	# the clock: standing still runs it out; running and jumping the boxes beats it
	u._enter_room(u.keys.find("G4"))
	u.trans = {}
	for i in 60 * 7:
		u.step(DT, {})
	check(u.timeouts == 1 and u.room["key"] == "G4", "the clock did not run out")
	u.trans = {}
	for i in 90:
		u.step(DT, {"x": 1.0})
	check(u.hero.pos.x < 300.0, "he walked through a box")
	u._enter_room(u.keys.find("G4"))
	u.trans = {}
	guard = 0
	while u.room["key"] == "G4" and guard < 60 * 10:
		guard += 1
		var near := false
		for hx in u.room["hurdles"]:
			near = near or (float(hx) - u.hero.pos.x > 0.0 and float(hx) - u.hero.pos.x < 70.0)
		u.step(DT, {"x": 1.0, "jump": near and u.on_floor(u.hero), "jump_held": true})
	check(u.room["key"] == "H1" and u.timeouts == 1, "running and jumping did not beat the clock: %s after %d ticks" % [u.room["key"], guard])
	# moments on the way in: the first goes to the fighter named and sets a flag; the second has to be met
	while u.in_transition():
		u.step(DT, {})
	u.hero.rest = 0.0
	u.swap()
	check(u.hero.kind == "wang", "could not swap before the moment")
	u.step(DT, {})
	check(not u.prompt.is_empty() and u.prompt["on"] == "a" and u.hero.kind == "jack", "the moment did not come, to the one it is for")
	u.step(DT, {u.prompt["key"]: true})
	check(u.flags.has("thin") and u.say.has("go"), "meeting it set nothing")
	u.step(DT, {})
	check(u.prompt.get("on", "") == "b", "the second moment did not follow")
	for i in 60:
		u.step(DT, {})
	check(u.prompt.get("on", "") == "b" or not u.pending.is_empty(), "a moment that has to be met went away on a miss")
	while u.prompt.is_empty():
		u.step(DT, {})
	u.step(DT, {u.prompt["key"]: true})
	check(u.stars[2].state == "away" and u.prompt.is_empty() and u.pending.is_empty(), "meeting it did not send the third fighter off")
	u._enter_room(u.keys.find("H2"))
	check(u.stars[2].state == "away" and u.pending.is_empty(), "he is back early")
	u._enter_room(u.keys.find("H3"))
	check(u.stars[2].state != "away", "he never comes back")
	u._enter_room(u.keys.find("H4"))
	check(u.foes.size() + u.waiting.size() == 1, "the flag did not thin the room out")
	u._enter_room(u.keys.find("H3"))
	var away := 0
	for i in 5:
		u.trans = {}
		u.step(DT, {})
	away = 0
	for m in u.party:
		away += int(m["fights"] and m["state"] != "away" and m["id"] != "Third")
	check(away == 0, "the party is in a room marked to be taken without them")
	# and the whole chapter can still be finished with all of it switched on
	for who in ["jack", "wang"]:
		var w := UnderLogic.open("rescue", "med", who, false, {"stars": rules["stars"], "edge": rules["edge"], "boost": rules["boost"]})
		var got := ""
		var ticks := 0
		while got == "" and ticks < 60 * 60 * 15:
			ticks += 1
			got = w.step(DT, _under_bot(w))
		check(got == "end", "with three to play, as %s: stuck in %s" % [who, w.room["key"]])
	return "three to play, control passing on, revive, all down, edge battles, boost, hiding, the clock, moments, and the chapter finished with them on"


## Fights ask for sounds, and every sound asked for anywhere has a file when the sounds folder is there.
func test_sounds():
	var u := UnderLogic.open("wing_kong", "med", "jack", true)
	u._enter_room(u.keys.find("N02B"))
	u.trans = {}
	var heard := {}
	for i in 60 * 40:
		u.step(DT, _under_bot(u))
		for n in u.sounds:
			heard[n] = true
		u.sounds.clear()
	check(UnderLogic.weapon_sound("curved_knives") == "blade" and UnderLogic.weapon_sound("nightstick") == "wood" and UnderLogic.weapon_sound("punch") == "", "weapons are not told apart")
	var e := UnderLogic.open("rescue", "med", "jack", false, {"edge": {"rescue": true}})
	e._enter_room(e.keys.find("I1"))
	e.trans = {}
	for i in 600:
		e.safe_t = 0.0 if i > 300 else 9.0
		for f in e.foes:
			f["hp"] = 100000
		e.step(DT, {"x": float(e.flow())} if i < 60 else {})
		for n in e.sounds:
			heard[n] = true
		e.sounds.clear()
	for n in ["foe_swing", "ally_hit", "hurt", "swing_big", "hit_big", "down"]:
		check(heard.has(n), "a fight never asked for the sound %s: %s" % [n, heard.keys()])
	var game: Node = root.get_node("Game")
	var have := DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://sounds"))
	if have:
		for n in ["swing", "swing_big", "kick", "hit", "hit_big", "hurt", "down", "boss_down", "prompt_ok", "prompt_miss", "jump", "crash", "knock", "foe_swing", "ally_hit", "blade", "wood"]:
			check(ResourceLoader.exists("res://sounds/%s_1.ogg" % n), "no sound file for %s" % n)
			game.sfx(n)
	game.sfx("nothing_by_this_name")
	return "%d kinds asked for in one fight; files %s" % [heard.size(), "all there" if have else "not in this copy (silent)"]


## Random buttons underground: nothing leaves the room, goes through the lane, or breaks.
func test_under_random():
	var rng := RandomNumberGenerator.new()
	var ticks := 0
	var moved := 0
	for run in 40:
		rng.seed = 500 + run
		var cid: String = ["wing_kong", "rescue"][run % 2]
		var u := UnderLogic.open(cid, ["easy", "med", "hard", "call_the_president"][run % 4], ["jack", "wang"][(run / 2) % 2])
		_settle(u)
		u._enter_room(rng.randi_range(0, u.keys.size() - 1))
		var first: int = u.room_i
		var held := {}
		for t in 60 * 40:
			if t % 9 == 0:
				held = _random_input(rng)
				if rng.randf() < 0.6:
					held["x"] = float(u.flow())  # lean the way the room runs
				if rng.randf() < 0.3:
					held["y"] = -1.0
			var got := u.step(DT, held)
			ticks += 1
			if got != "":
				break
			for f in [u.hero, u.partner]:
				var p: Vector2 = f.pos
				if not check(is_finite(p.x) and is_finite(p.y) and p.x >= 0.0 and p.x <= u.width() and p.y <= u.floor_y + 0.5 and p.y > -400.0,
						"run %d (%s): %s at %s in %s" % [run, cid, f.kind, p, u.room["key"]]):
					return null
			if not check(u.hp >= 0 and u.hp <= u.max_hp, "run %d: hp %d" % [run, u.hp]):
				return null
			for f in u.foes:
				if not check(f["pos"].x >= 0.0 and f["pos"].x <= u.width(), "run %d: %s left the room" % [run, f["def"]["name"]]):
					return null
			for m in u.party:
				if not check(m["pos"].x >= 0.0 and m["pos"].x <= u.width() and m["pos"].y <= u.floor_y + 0.5, "run %d: %s at %s" % [run, m["id"], m["pos"]]):
					return null
		moved += u.room_i - first
	return "40 runs, %d ticks of random input, %d rooms got through by accident" % [ticks, moved]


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
		var room := RoomLogic.open(e["id"], {"airport": true})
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
	check(game.difficulty == "hard" and game.hero == "jack", "picked Hard; got %s, playing %s" % [game.difficulty, game.hero])
	# Two lines of talk lead in, and nothing moves until they are read.
	check(game.talk.size() == 2, "the market does not open with its two lines: %s" % [game.talk])
	var start: Vector2 = game.world.jack
	game.fake_input = {"x": 1.0, "y": 0.0}
	for i in 10:
		await physics_frame
	check(game.world.jack == start, "he could walk while the lines were up")
	for i in 2:
		game.fake_input = {"action": true}
		await physics_frame
		game.fake_input = {}
		await physics_frame
	check(game.talk.is_empty(), "pressing Z twice did not clear the two lines")
	check(not game.can_swap(), "the swap is open at the start")
	check(game.screen.marker.visible and game.screen.marker.position.distance_to(game.world.entrance("X03")["access_v"]) < 40.0, "the marker is not at the airport door")
	# Wang keeps up on foot, a few steps behind.
	game.fake_input = {"x": 0.0, "y": 1.0}
	for i in 40:
		await physics_frame
	game.fake_input = {}
	var gap: float = game.screen.wang_pos.distance_to(game.world.jack)
	check(game.screen.wang.visible and gap > 4.0 and gap < 40.0, "Wang is not following on the map: %.0f away" % gap)
	# The first scene: at the market with the truck, told to drive to the airport.
	check(game.screen.get_script().resource_path.ends_with("upper_world.gd"), "choosing who to play did not start the game on the map")
	check(game.objective().contains("airport"), "the first thing asked is not the drive to the airport: '%s'" % game.objective())
	game.show_interior(game.world.entrance("X03"))
	game.done["airport"] = true
	check(game.objective().contains("car"), "finishing the airport did not move the story on: '%s'" % game.objective())
	game.show_world()
	await physics_frame
	check(not game.talk.is_empty() and game.street.phase == "ready", "coming out of the airport did not put a car there to follow")
	game.talk = []
	game._show_talk()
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
	# Down from the receiving department, swap to the other man, and back up.
	game.show_interior(game.world.entrance("U15"), 4)
	game.fake_input = {"x": 0.0, "y": 0.0}
	for i in 4:
		await physics_frame
	check(game.screen.way_down == "" and game.screen.hint.text.contains("not yet"), "Egg's stairs are open before the Wing Kong is done: '%s'" % game.screen.hint.text)
	game.done = {"airport": true, "chase": true, "alley": true, "dragon": true, "white_tiger": true, "gracie": true}
	game.talk = []
	game.hero = "wang"
	game.show_interior(game.world.entrance("U12"), 2)
	for i in 4:
		await physics_frame
	check(game.screen.way_down == "wing_kong", "standing at the freight lift does not offer the way down: '%s'" % game.screen.way_down)
	game.fake_input = {"x": 0.0, "y": 0.0, "action": true}
	for i in 4:
		await physics_frame
	check(game.screen.get_script().resource_path.ends_with("under.gd") and game.under.room["key"] == "N01" and game.under.hero.kind == "wang", "the way down did not lead to the Ho Tai storeroom as Wang")
	game.fake_input = {}
	for i in 240:
		await physics_frame
	check(not game.under.in_transition(), "never arrived in the storeroom")
	var wang_hp: int = game.under.hp
	game.fake_input = {"swap": true}
	await physics_frame
	game.fake_input = {}
	await physics_frame
	check(game.under.hero.kind == "jack" and game.under.partner.kind == "wang" and game.under.hp > wang_hp, "the swap button did not hand over to Jack")
	game.under.hero.pos.x = game.under.entry_x()
	game.fake_input = {"y": -1.0}
	for i in 30:
		await physics_frame
		if game.screen.get_script().resource_path.ends_with("room.gd"):
			break
	check(game.screen.get_script().resource_path.ends_with("room.gd") and game.screen.entrance["id"] == "U12" and game.hero == "jack", "going back up did not return to receiving as Jack")
	main.queue_free()
	return "boot → menu → difficulty → market lines → Wang follows, marker at the airport, told to drive to the airport → White Tiger → map; receiving lift → underground → swap → back up"
