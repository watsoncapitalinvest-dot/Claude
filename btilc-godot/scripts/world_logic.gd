class_name WorldLogic
extends RefCounted
## The rules of the upper world, with no nodes in it, so it can be tested without a window.
##
## Coordinates are the handoff's world units: 2200 x 2000, origin top left.
## Where Jack may walk and where the truck may drive come from masks/upper.png
## (R = on foot, G = truck), which tools/build_upperworld.py derives from the map artwork.

## The truck's eight headings, clockwise from north, as vehicle/atlas.json orders them.
const DIRS: Array[Vector2] = [Vector2(0, -1), Vector2(0.7071, -0.7071), Vector2(1, 0), Vector2(0.7071, 0.7071),
	Vector2(0, 1), Vector2(-0.7071, 0.7071), Vector2(-1, 0), Vector2(-0.7071, -0.7071)]
const ENTER_RADIUS := 10.0

var w := 0
var h := 0
var walk := PackedByteArray()
var drive := PackedByteArray()
var cfg := {}
var entrances: Array = []
var rooms: Dictionary = {}    # ids of the doors that have a room behind them

var mode := "foot"            # "foot" or "truck"
var jack := Vector2.ZERO
var jack_dir := 2
var jack_moving := false
var truck := Vector2.ZERO
var truck_dir := 0
var truck_moving := false
var near: Dictionary = {}      # the entrance Jack is standing at, if any
var hold_entrance := ""        # just came out of this one: step away before it works again
var hold_truck := false        # just got out: step away before walking back in boards it

var _foot_half := Vector2(5, 4)
var _thw := 14.0
var _thl := 27.0


static func load_default() -> WorldLogic:
	var wl := WorldLogic.new()
	var tex: Texture2D = load("res://masks/upper.png")
	var data: Dictionary = (load("res://data/upperworld.json") as JSON).data
	wl.setup(tex.get_image(), data)
	wl.rooms = (load("res://data/rooms.json") as JSON).data["rooms"]
	return wl


func setup(mask: Image, data: Dictionary) -> void:
	cfg = data
	if mask.is_compressed():
		mask.decompress()
	mask.convert(Image.FORMAT_RGB8)
	w = mask.get_width()
	h = mask.get_height()
	var raw := mask.get_data()
	walk.resize(w * h)
	drive.resize(w * h)
	for i in w * h:
		walk[i] = 1 if raw[i * 3] > 127 else 0
		drive[i] = 1 if raw[i * 3 + 1] > 127 else 0
	entrances = data["entrances"]
	for e in entrances:
		e["access_v"] = Vector2(e["access"][0], e["access"][1])
		e["push_v"] = Vector2(e["push"][0], e["push"][1])
	var j: Dictionary = data["jack"]
	var t: Dictionary = data["truck"]
	_foot_half = Vector2(j["half"][0], j["half"][1])
	_thw = t["half_width"]
	_thl = t["half_length"]
	reset()


var truck_locked := false   # it cannot move
var no_exit := false        # he cannot get out of it
var truck_gone := false     # it has been taken


func reset() -> void:
	truck_locked = false
	no_exit = false
	truck_gone = false
	var j: Dictionary = cfg["jack"]
	var t: Dictionary = cfg["truck"]
	mode = "foot"
	jack = Vector2(j["start"][0], j["start"][1])
	jack_dir = 2
	truck = Vector2(t["start"][0], t["start"][1])
	truck_dir = int(t["dir"])
	near = {}
	hold_entrance = ""
	hold_truck = false


func _bit(mask: PackedByteArray, x: float, y: float) -> bool:
	var ix := int(floor(x))
	var iy := int(floor(y))
	return ix >= 0 and iy >= 0 and ix < w and iy < h and mask[iy * w + ix] == 1


## Jack's feet fit here.
func foot_ok(p: Vector2) -> bool:
	var a := _foot_half
	return _bit(walk, p.x - a.x, p.y - a.y) and _bit(walk, p.x + a.x, p.y - a.y) \
		and _bit(walk, p.x - a.x, p.y + a.y) and _bit(walk, p.x + a.x, p.y + a.y)


## The truck's whole body is on the road here, facing d. The body is a box turned to its heading.
func truck_ok(p: Vector2, d: int) -> bool:
	var fwd := DIRS[d]
	var side := Vector2(-fwd.y, fwd.x)
	for i in 5:
		var a: Vector2 = side * (-_thw + _thw * 0.5 * i)
		for k in 9:
			var q: Vector2 = p + a + fwd * (-_thl + _thl * 0.25 * k)
			if not _bit(drive, q.x, q.y):
				return false
	return true


## Is this point on the truck, or within grow units of it?
func truck_has(p: Vector2, grow := 0.0) -> bool:
	var fwd := DIRS[truck_dir]
	var rel := p - truck
	return absf(rel.dot(fwd)) <= _thl + grow and absf(rel.dot(Vector2(-fwd.y, fwd.x))) <= _thw + grow


## The heading a stick direction asks for, or -1 for none.
static func heading(v: Vector2) -> int:
	if v == Vector2.ZERO:
		return -1
	return posmod(roundi(atan2(v.x, -v.y) / (PI / 4.0)), 8)


func entrance(id: String) -> Dictionary:
	for e in entrances:
		if e["id"] == id:
			return e
	return {}


func place_at_entrance(id: String) -> void:
	var e := entrance(id)
	if e.is_empty():
		return
	mode = "foot"
	jack = e["access_v"]
	jack_dir = 2
	hold_entrance = id


## One tick. inp is {"x", "y", "action"}. Returns the id of an entrance Jack just went into, or "".
func step(delta: float, inp: Dictionary) -> String:
	var v := Vector2(inp.get("x", 0.0), inp.get("y", 0.0))
	if mode == "truck":
		_step_truck(delta, v, inp.get("action", false))
		return ""
	return _step_foot(delta, v)


func _step_foot(delta: float, v: Vector2) -> String:
	jack_moving = false
	if v != Vector2.ZERO:
		if absf(v.x) > absf(v.y):
			jack_dir = 1 if v.x > 0 else 3
		elif v.y != 0:
			jack_dir = 2 if v.y > 0 else 0
		var m: Vector2 = v.limit_length(1.0) * float(cfg["jack"]["speed"]) * delta
		if m.x != 0 and foot_ok(jack + Vector2(m.x, 0)):
			jack.x += m.x
			jack_moving = true
		if m.y != 0 and foot_ok(jack + Vector2(0, m.y)):
			jack.y += m.y
			jack_moving = true

	# The truck: walk into it to get in.
	var touching := not truck_gone and truck_has(jack, 3.0)
	if hold_truck:
		if not truck_has(jack, 10.0):
			hold_truck = false
	elif touching:
		mode = "truck"
		near = {}
		return ""

	# Doors: stand on the pavement in front of one and push toward it.
	near = {}
	for e in entrances:
		if jack.distance_to(e["access_v"]) <= ENTER_RADIUS:
			near = e
			break
	if near.is_empty():
		hold_entrance = ""
	elif hold_entrance != near["id"] and rooms.has(near["id"]) and v.dot(near["push_v"]) > 0.5:
		return near["id"]
	return ""


func _step_truck(delta: float, v: Vector2, action: bool) -> void:
	truck_moving = false
	if truck_locked:
		return
	if action and not no_exit:
		_get_out()
		return
	var want := heading(v)
	if want < 0:
		return
	var dist: float = float(cfg["truck"]["speed"]) * delta
	if want % 2 == 1 and not _can_go_diagonal(want):
		# A diagonal the street has no room for: drive along the street instead, on whichever
		# half of the diagonal is open, keeping the present heading if it is one of them.
		var halves: Array = [posmod(want - 1, 8), (want + 1) % 8]
		if truck_dir == halves[1]:
			halves.reverse()
		want = -1
		for h in halves:
			var spot = turn_spot(h)
			if spot != null and truck_ok(spot + DIRS[h], h):
				want = h
				break
		if want < 0:
			return
	if want != truck_dir:
		var at = turn_spot(want)
		if at == null:
			if DIRS[truck_dir].dot(v) <= 0.0:
				return
			# no room to turn yet: keep rolling until there is
		else:
			truck = at
			truck_dir = want
	var fwd := DIRS[truck_dir]
	while dist > 0.0:
		var s: float = minf(dist, 1.0)
		var n = _advance(truck, truck_dir, s)
		if n == null:
			break
		truck = n
		truck_moving = true
		dist -= s


## One step forward from p facing d, or null if the road stops it.
## On a diagonal, a kerb stops one half of the movement and the truck slides along it.
func _advance(p: Vector2, d: int, s: float):
	var fwd := DIRS[d]
	if truck_ok(p + fwd * s, d):
		return p + fwd * s
	if d % 2 == 1:
		if truck_ok(p + Vector2(fwd.x * s, 0), d):
			return p + Vector2(fwd.x * s, 0)
		if truck_ok(p + Vector2(0, fwd.y * s), d):
			return p + Vector2(0, fwd.y * s)
	return null


## Diagonals are taken only where the truck fits at an angle right where it is and can move.
func _can_go_diagonal(d: int) -> bool:
	return truck_ok(truck, d) and _advance(truck, d, 1.0) != null


## Where the truck can sit facing d, at or very near where it is now. Null if nowhere.
## The search is what lets a turn start a little early or late and still find the lane.
func turn_spot(d: int):
	if truck_ok(truck, d):
		return truck
	var along := DIRS[truck_dir]
	var across := DIRS[d]
	# across is the way the truck is about to go, so sliding that way is just the turn carrying it
	# into the new street; that is what gets a truck hugging the kerb round a tight corner.
	for a in [0.0, 3.0, -3.0, 6.0, -6.0, 10.0, 14.0, 18.0, 22.0, 26.0]:
		for k in range(0, 21):
			for s in [1.0, -1.0]:
				var p: Vector2 = truck + along * (k * s) + across * a
				if truck_ok(p, d):
					return p
	return null


func _get_out() -> void:
	var side := DIRS[(truck_dir + 2) % 8]
	var fwd := DIRS[truck_dir]
	var offs: Array[Vector2] = []
	for r in [_thw + 9.0, _thw + 16.0, _thw + 26.0, _thw + 40.0]:
		offs.append(-side * r)  # driver's side first
		offs.append(side * r)
	for r in [_thl + 8.0, _thl + 18.0]:
		offs.append(-fwd * r)
		offs.append(fwd * r)
	for o in offs:
		if foot_ok(truck + o):
			jack = truck + o
			mode = "foot"
			hold_truck = true
			jack_dir = 2
			return
	# Nowhere to stand: he stays in the cab.
