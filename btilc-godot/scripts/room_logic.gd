class_name RoomLogic
extends RefCounted
## The rules inside one top-down room, with no nodes in it.
## Coordinates are the room painting's own pixels (768 x 512, origin top left).
## Where Jack can stand comes from masks/rooms/<id>.png, which tools/build_rooms.py
## makes from a floor plan read off each painting.

var id := ""
var info: Dictionary = {}
var w := 0
var h := 0
var floor_mask := PackedByteArray()
var pos := Vector2.ZERO
var dir := 0                  # 0 up, 1 right, 2 down, 3 left
var moving := false
var near: Dictionary = {}     # the marked feature Jack is standing by, if any
var people: Array = []        # who is standing in this room: {id, name, pos, facing}
var near_person: Dictionary = {}
var partner := Vector2.ZERO   # whoever is with him: walks where he walked, a few steps behind
var partner_dir := 0          # one of eight headings, clockwise from north
var partner_moving := false
var trail := Trail.new()
var brawl: Brawl = null       # the fight this room holds, if it has not been won yet
var scene: Dictionary = {}    # who is here to be talked to at this point in the story (data/scenes.json)
var talkers: Array = []       # {id, name, sheet, pos, facing, lines, talked, key, after_all}
var near_talker: Dictionary = {}
var say: Array = []           # talk for the screen to put up
var alone := false            # nobody is with him here
var done: Dictionary = {}
var finished := false         # the scene's last talk has been had

var _block := Vector2(12, 8)
var _notice := 46.0

var _half := Vector2(7, 5)
var _speed := 120.0
var _threshold := Vector2.ZERO


## done: the story steps already finished; level: the difficulty. Both come from Game.
static func open(room_id: String, done := {}, level := "med") -> RoomLogic:
	var all: Dictionary = (load("res://data/rooms.json") as JSON).data
	var r := RoomLogic.new()
	var tex: Texture2D = load("res://" + all["rooms"][room_id]["mask"])
	r.setup(room_id, all, tex.get_image())
	r.add_people((load("res://data/cast.json") as JSON).data)
	var enc: Dictionary = (load("res://data/encounters.json") as JSON).data
	if enc.has(room_id) and not done.has(enc[room_id]["id"]) and (not enc[room_id].has("needs") or done.has(enc[room_id]["needs"])):
		r.brawl = Brawl.open(r, enc[room_id], level)
	r.done = done
	var sc: Dictionary = (load("res://data/scenes.json") as JSON).data
	var now := ""
	for s in sc["order"]:
		if not done.has(s):
			now = s
			break
	for s in sc["scenes"]:
		if s["room"] == room_id and s["when"] == now:
			r.scene = s
			r.alone = not s["partner"]
			for p in s["people"]:
				r.talkers.append({"id": p["id"], "name": p["name"], "sheet": p["sheet"], "pos": r.reachable_near(Vector2(p["x"], p["y"])), "facing": 4,
					"lines": p["lines"], "talked": false, "key": p.get("key", false), "after_all": p.get("after_all", false)})
	return r


## Is this one in the room yet? Some only come once everyone else has been spoken to.
func here(t: Dictionary) -> bool:
	if not t["after_all"]:
		return true
	for o in talkers:
		if not o["after_all"] and not o["talked"]:
			return false
	return true


func _step_talk(inp: Dictionary) -> void:
	near_talker = {}
	for t in talkers:
		if here(t) and pos.distance_to(t["pos"]) <= 50.0 and (near_talker.is_empty() or pos.distance_to(t["pos"]) < pos.distance_to(near_talker["pos"])):
			near_talker = t
	for t in talkers:
		t["facing"] = WorldLogic.heading(pos - t["pos"])
	if near_talker.is_empty() or finished or not inp.get("action", false):
		return
	say.append(near_talker["lines"])
	near_talker["talked"] = true
	if near_talker["key"]:
		finished = true
		if scene.get("starts_fight", false) and brawl != null:
			brawl._begin()
		elif scene["sets"] != "":
			done[scene["sets"]] = true


func setup(room_id: String, all: Dictionary, mask: Image) -> void:
	id = room_id
	info = all["rooms"][room_id]
	_half = Vector2(all["foot_half"][0], all["foot_half"][1])
	_speed = all["speed"]
	if mask.is_compressed():
		mask.decompress()
	mask.convert(Image.FORMAT_L8)
	w = mask.get_width()
	h = mask.get_height()
	var raw := mask.get_data()
	floor_mask.resize(w * h)
	for i in w * h:
		floor_mask[i] = 1 if raw[i] > 127 else 0
	_threshold = Vector2(info["threshold"]["x"], info["threshold"]["y"])
	pos = Vector2(info["entry"][0], info["entry"][1])
	dir = 0
	reset_partner()


## Stand the cast in the room. They do not move; they turn to face Jack and he walks round them.
func add_people(cast: Dictionary) -> void:
	_block = Vector2(cast["block_half"][0], cast["block_half"][1])
	_notice = cast["notice_radius"]
	for c in cast["people"]:
		if c["room"] == id:
			people.append({"id": c["id"], "name": c["name"], "pos": Vector2(c["x"], c["y"]), "facing": 4})
	_face_people()


func _face_people() -> void:
	near_person = {}
	for c in people:
		var to: Vector2 = pos - c["pos"]
		if to.length() > 4.0:
			c["facing"] = WorldLogic.heading(to)
		if near_person.is_empty() and to.length() <= _notice:
			near_person = c


func _bit(x: float, y: float) -> bool:
	var ix := int(floor(x))
	var iy := int(floor(y))
	return ix >= 0 and iy >= 0 and ix < w and iy < h and floor_mask[iy * w + ix] == 1


func foot_ok(p: Vector2) -> bool:
	for c in people:
		var d: Vector2 = (p - c["pos"]).abs()
		if d.x < _block.x + _half.x and d.y < _block.y + _half.y:
			return false
	return _bit(p.x - _half.x, p.y - _half.y) and _bit(p.x + _half.x, p.y - _half.y) \
		and _bit(p.x - _half.x, p.y + _half.y) and _bit(p.x + _half.x, p.y + _half.y)


func reset_partner() -> void:
	trail.reset(pos)
	partner = pos
	partner_moving = false


## The nearest place to this point that can be stood on.
func nearest_floor(target: Vector2) -> Vector2:
	var best := target
	var bd := 1e9
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var p := Vector2(x, y)
			var d := p.distance_squared_to(target)
			if d < bd and _floor_at(p):
				bd = d
				best = p
	return best


func _floor_at(p: Vector2) -> bool:
	return _bit(p.x - _half.x, p.y - _half.y) and _bit(p.x + _half.x, p.y - _half.y) \
		and _bit(p.x - _half.x, p.y + _half.y) and _bit(p.x + _half.x, p.y + _half.y)


const CELL := 8.0
var _fields := {}      # target cell -> steps to it from every cell that can be stood on


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(int(p.x / CELL), int(p.y / CELL))


func _centre(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)


const NEAR := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


## The cell itself if it can be stood in, or the nearest one round it that can.
func _standable(c: Vector2i) -> Vector2i:
	for ring in 8:
		for d in NEAR:
			var n: Vector2i = c + d * (ring + 1 if d != Vector2i.ZERO else 0)
			if foot_ok(_centre(n)):
				return n
	return c


func _field(goal: Vector2i) -> Dictionary:
	if _fields.has(goal):
		return _fields[goal]
	var dist := {goal: 0}
	var queue: Array[Vector2i] = [goal]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not dist.has(n) and foot_ok(_centre(n)):
				dist[n] = dist[c] + 1
				queue.append(n)
	if _fields.size() > 400:
		_fields.clear()
	_fields[goal] = dist
	return dist


## The nearest place to this point that can actually be walked to from the door.
func reachable_near(target: Vector2) -> Vector2:
	var dist := _field(_standable(_cell(Vector2(info["entry"][0], info["entry"][1]))))
	var best := target
	var bd := 1e9
	for c in dist:
		var d: float = _centre(c).distance_squared_to(target)
		if d < bd:
			bd = d
			best = _centre(c)
	return best


## Which way to walk from here to get there, round whatever is in the way.
func toward(from: Vector2, to: Vector2) -> Vector2:
	var clear := true
	var n := int(from.distance_to(to) / 8.0)
	for i in range(1, n + 1):
		if not foot_ok(from.lerp(to, float(i) / (n + 1))):
			clear = false
			break
	if clear:
		return (to - from).normalized()
	var dist := _field(_standable(_cell(to)))
	var here := _cell(from)
	var best := here
	var bd: int = dist.get(here, 1 << 20)
	for d in NEAR:
		var c: Vector2i = here + d
		# a diagonal only if both cells beside it are open, so nobody cuts a corner into the furniture
		if d.x != 0 and d.y != 0 and not (dist.has(here + Vector2i(d.x, 0)) and dist.has(here + Vector2i(0, d.y))):
			continue
		if dist.get(c, 1 << 20) < bd:
			bd = dist[c]
			best = c
	if best == here:
		return (to - from).normalized()
	return (_centre(best) - from).normalized()


## Move a walker by this much, one axis at a time, stopping at anything that is not floor.
func slide(from: Vector2, by: Vector2) -> Vector2:
	var p := from
	if _floor_at(p + Vector2(by.x, 0)):
		p.x += by.x
	if _floor_at(p + Vector2(0, by.y)):
		p.y += by.y
	return p


## Put Jack on the floor as near as it gets to a numbered marker: where he comes back up from below.
func place_at_mark(number: int) -> void:
	for mk in info["marks"]:
		if int(mk["number"]) == number:
			var target := Vector2(mk["x"], mk["y"])
			var best := pos
			var bd := 1e9
			for y in range(0, h, 2):
				for x in range(0, w, 2):
					var p := Vector2(x, y)
					var d := p.distance_squared_to(target)
					if d < bd and foot_ok(p):
						bd = d
						best = p
			pos = best
			dir = 2
			reset_partner()


## Standing in the doorway, as far out as the room goes.
func at_threshold() -> bool:
	return pos.y >= _threshold.y - 10.0 and absf(pos.x - _threshold.x) <= 60.0


## One tick. inp is {"x", "y"}. Returns true once Jack has walked out of the door he came in by.
func step(delta: float, inp: Dictionary) -> bool:
	var v := Vector2(inp.get("x", 0.0), inp.get("y", 0.0))
	moving = false
	if brawl != null and brawl.locked():
		v = Vector2.ZERO       # he is mid-swing
	if v != Vector2.ZERO:
		if absf(v.x) > absf(v.y):
			dir = 1 if v.x > 0 else 3
		elif v.y != 0:
			dir = 2 if v.y > 0 else 0
		var m: Vector2 = v.limit_length(1.0) * _speed * delta
		if m.x != 0 and foot_ok(pos + Vector2(m.x, 0)):
			pos.x += m.x
			moving = true
		if m.y != 0 and foot_ok(pos + Vector2(0, m.y)):
			pos.y += m.y
			moving = true
	_face_people()
	# whoever is with him keeps a few steps behind, along the way he came
	trail.push(pos)
	var to: Vector2 = trail.at(30.0) - partner
	partner_moving = false
	if brawl == null or brawl.phase != "fight":
		if to.length() > 1.5:
			partner += to.limit_length(_speed * 1.1 * delta)
			partner_dir = WorldLogic.heading(to)
			partner_moving = true
	var fighting := brawl != null and brawl.phase == "fight"
	if not fighting:
		_step_talk(inp)
	if brawl != null:
		if fighting or brawl.phase != "fight":
			brawl.step(delta, inp)
		if brawl.phase == "fight":
			return false      # nobody walks out of this
	near = {}
	for mk in info["marks"]:
		# markers sit on the furniture itself, so "by it" is as near as the floor gets, and a bit
		if pos.distance_to(Vector2(mk["x"], mk["y"])) <= float(mk["nearest_floor"]) + 34.0:
			near = mk
			break
	return v.y > 0.0 and at_threshold()
