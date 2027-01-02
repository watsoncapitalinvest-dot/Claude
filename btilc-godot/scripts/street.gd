class_name Street
extends RefCounted
## What happens out on the map between the airport and the restaurant, in order:
##   chase    follow a car in the truck; lose it and it starts again
##   stuck    the truck is held while a scene plays out in front of it
##   go       the truck may move again; drive into the one standing in the road
##   escort   the truck is gone, you are the other man, the first cannot see and walks behind you;
##            arrows mark the way and there is a fight at every stage of it
## John: "1 car to follow", "lose it: restart", "when Wang screams go Jack you can drive", "7 is the first
## switch to Wang and Jack follows him", "fighting bad guys the whole way until you get to the Dragon",
## "there should be arrows to lead Wang to the Dragon".
## Who stands where, and for how long, is data/street.json. Every number in here and in there is mine.

const CELL := 8.0

var wl: WorldLogic
var done: Dictionary
var level := "med"
var cfg: Dictionary
var phase := "wait"       # wait, ready, chase, stuck, go, flash, escort, over
var t := 0.0
var hero := "jack"        # who the player is moving about the map
var say: Array = []       # talk the screen should put up, by key in story/lines.txt

# the one who walks behind
var partner := Vector2.ZERO
var partner_dir := 4
var partner_moving := false
var partner_hidden := false
var alone := false          # the other one is not with him just now
var car_lent := false       # what he drives is a borrowed car, not the truck
var trail := Trail.new()

# the chase
var route := PackedVector2Array()
var car := Vector2.ZERO
var car_dir := 2
var car_s := 0.0
var car_gone := true
var chase_from: Array = []
var lost := 0

# the scene in the road
var centre := Vector2.ZERO
var ahead := Vector2.RIGHT
var target := Vector2.ZERO     # where the one to drive at stands
var hit_flash := 0.0
var sounds: Array = []

# the walk to the restaurant
var arrows := PackedVector2Array()
var waves: Array = []          # index along arrows where each fight starts
var wave_i := 0
var brawl: Brawl = null
var info := {"entry": [0.0, 0.0]}    # where a lost fight puts you back


var pos: Vector2:
	get:
		return wl.jack
	set(v):
		wl.jack = v


static func open(world: WorldLogic, done_: Dictionary, level_: String) -> Street:
	var s := Street.new()
	s.wl = world
	s.done = done_
	s.level = level_
	s.cfg = (load("res://data/street.json") as JSON).data
	s.partner = world.jack + Vector2(14, 0)
	s.trail.reset(s.partner)
	if done_.has("alley"):
		s.phase = "over"
	return s


# ---------- getting about ----------

func _grid(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))


func _road(c: Vector2i) -> bool:
	var p := Vector2(c) * CELL
	return wl._bit(wl.drive, p.x, p.y) and wl._bit(wl.drive, p.x - 14, p.y) and wl._bit(wl.drive, p.x + 14, p.y) \
		and wl._bit(wl.drive, p.x, p.y - 14) and wl._bit(wl.drive, p.x, p.y + 14)


func _pavement(c: Vector2i) -> bool:
	var p := Vector2(c) * CELL
	return wl.foot_ok(p) and wl.foot_ok(p + Vector2(3, 0)) and wl.foot_ok(p - Vector2(3, 0)) and wl.foot_ok(p + Vector2(0, 3)) and wl.foot_ok(p - Vector2(0, 3))


func _near(c: Vector2i, ok: Callable) -> Vector2i:
	for r in 24:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and ok.call(c + Vector2i(dx, dy)):
					return c + Vector2i(dx, dy)
	return c


## A way from one place to another over ground that passes the test, as points CELL apart.
func find_route(from: Vector2, to: Vector2, ok: Callable) -> PackedVector2Array:
	var a := _near(_grid(from), ok)
	var b := _near(_grid(to), ok)
	var prev := {a: a}
	var queue: Array[Vector2i] = [a]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == b:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not prev.has(n) and ok.call(n):
				prev[n] = c
				queue.append(n)
	var out := PackedVector2Array()
	if not prev.has(b):
		return out
	var cur := b
	while true:
		out.append(Vector2(cur) * CELL)
		if cur == a:
			break
		cur = prev[cur]
	out.reverse()
	return out


func slide(p: Vector2, m: Vector2) -> Vector2:
	if wl.foot_ok(p + Vector2(m.x, 0)):
		p.x += m.x
	if wl.foot_ok(p + Vector2(0, m.y)):
		p.y += m.y
	return p


func toward(from: Vector2, to: Vector2) -> Vector2:
	return (to - from).normalized()


func reachable_near(p: Vector2) -> Vector2:
	return Vector2(_near(_grid(p), _pavement)) * CELL


func reset_partner() -> void:
	partner = pos + Vector2(10, 0)
	trail.reset(pos)


# ---------- one tick ----------

## Moves the world on. Returns the door gone through, as WorldLogic.step does.
func step(delta: float, inp: Dictionary) -> String:
	t += delta
	var i := inp.duplicate()
	if phase in ["stuck", "flash"]:
		i = {}
	if brawl != null and brawl.locked():
		i["x"] = 0.0
		i["y"] = 0.0
	var went := wl.step(delta, i)
	match phase:
		"wait":
			if done.has("airport") and not done.has("alley"):
				_set_chase()
		"ready":
			if wl.mode == "truck" and wl.truck.distance_to(car) < float(cfg["chase"]["start_within"]):
				chase_from = [wl.truck, wl.truck_dir]
				phase = "chase"
		"chase":
			_step_chase(delta)
		"stuck":
			if t >= float(cfg["scene"]["go_at"]):
				phase = "go"
				wl.truck_locked = false
				say.append("go")
		"go":
			if wl.truck_has(target, 4.0):
				sounds.append("crash")
				phase = "flash"
				t = 0.0
				wl.truck_locked = true
		"flash":
			if t >= float(cfg["scene"]["flash"]):
				_set_escort()
		"escort":
			_step_escort(delta, inp)
		"over":
			# After the restaurant there is a car to use, and from then until Gracie's he is on his own.
			if done.has("dragon") and wl.truck_gone:
				_give_car()
			alone = done.has("dragon") and not done.has("gracie")
			# A drive out, where the data sets one: "drive_out": {when, sets, from, ram, secs, say_start, say_end}
			var dcfg: Dictionary = cfg.get("drive_out", {})
			if not dcfg.is_empty() and done.has(dcfg["when"]) and not done.has(dcfg["sets"]):
				_set_breakout(dcfg)
		"breakout":
			# it comes out through the wall on its own; then it is yours
			if t >= float(cfg["drive_out"].get("secs", 1.2)):
				wl.truck_locked = false
				phase = "ram"
				if cfg["drive_out"].has("say_start"):
					say.append(cfg["drive_out"]["say_start"])
		"ram":
			if wl.truck_has(car, 6.0):
				car_gone = true
				sounds.append("crash")
				hit_flash = 0.4
				done[cfg["drive_out"]["sets"]] = true
				if cfg["drive_out"].has("say_end"):
					say.append(cfg["drive_out"]["say_end"])
				phase = "over"
	_follow(delta)
	if phase in ["stuck", "go", "flash", "escort", "breakout", "ram"]:
		return ""
	return went


func _follow(delta: float) -> void:
	var to: Vector2
	if wl.mode == "truck":
		to = wl.truck - partner
		if to.length() < 10.0 or partner_hidden:
			partner_hidden = true
			partner = wl.truck
			trail.reset(partner)
			partner_moving = false
			return
	else:
		if partner_hidden:
			partner_hidden = false
			partner = wl.truck
			trail.reset(pos)
		trail.push(pos)
		to = trail.at(16.0) - partner
	if alone:
		partner_hidden = true
		partner = wl.truck
		partner_moving = false
		return
	partner_moving = to.length() > 1.0
	if partner_moving:
		partner += to.limit_length(float(wl.cfg["jack"]["speed"]) * 1.15 * delta)
		partner_dir = WorldLogic.heading(to)


func _give_car() -> void:
	var door: Vector2 = wl.entrance(cfg["escort"]["to"])["access_v"]
	for r in range(2, 40):
		for a in 16:
			var p := door + Vector2.from_angle(TAU * a / 16.0) * (r * 8.0)
			for d in [2, 0]:
				if wl.truck_ok(p, d) and not wl.truck_has(wl.jack, 12.0):
					wl.truck = p
					wl.truck_dir = d
					wl.truck_gone = false
					car_lent = true
					return


## The truck starts on the road outside one entrance, with you in it, and there is a car to drive into at another.
func _set_breakout(d: Dictionary) -> void:
	var door: Vector2 = wl.entrance(d["from"])["access_v"]
	var placed := false
	for r in range(0, 40):
		for a in 16:
			var p := door + Vector2.from_angle(TAU * a / 16.0) * (r * 8.0)
			for dir in [2, 0]:
				if not placed and wl.truck_ok(p, dir):
					wl.truck = p
					wl.truck_dir = dir
					placed = true
	wl.truck_gone = false
	wl.mode = "truck"
	wl.truck_locked = true
	car_lent = false
	var to: Vector2 = wl.entrance(d["ram"])["access_v"]
	var way := find_route(wl.truck, to, _road)
	car = way[way.size() - 1] if way.size() > 0 else to
	car_gone = false
	phase = "breakout"
	t = 0.0


# ---------- the chase ----------

func _set_chase() -> void:
	var from: Vector2 = wl.entrance(cfg["chase"]["from"])["access_v"]
	var to: Vector2 = wl.entrance(cfg["chase"]["to"])["access_v"]
	route = find_route(from, to, _road)
	car_s = 0.0
	car = route[0]
	car_gone = false
	phase = "ready"
	say.append("chase_start")


func _along(path: PackedVector2Array, s: float) -> Vector2:
	var i := clampi(int(s / CELL), 0, path.size() - 1)
	var j := mini(i + 1, path.size() - 1)
	return path[i].lerp(path[j], clampf(s / CELL - i, 0.0, 1.0))


func _step_chase(delta: float) -> void:
	var c: Dictionary = cfg["chase"]
	var length := (route.size() - 1) * CELL
	var gap := wl.truck.distance_to(car)
	var real_gap := gap
	if car_s < length:
		var speed: float = c["speed"]
		# It only eases off, and can only be lost, while the truck is behind it.
		var near_i := 0
		for i in route.size():
			if route[i].distance_squared_to(wl.truck) < route[near_i].distance_squared_to(wl.truck):
				near_i = i
		var behind := near_i * CELL < car_s
		if not behind:
			gap = 0.0
		if gap > float(c["wait_beyond"]):
			speed = c["slow"]
		var before := car
		car_s = minf(length, car_s + speed * delta)
		car = _along(route, car_s)
		if car != before:
			car_dir = WorldLogic.heading(car - before)
		if gap > float(c["lose_beyond"]):
			# Lost it: back to where the chase began.
			lost += 1
			wl.truck = chase_from[0]
			wl.truck_dir = chase_from[1]
			wl.mode = "truck"
			car_s = 0.0
			car = route[0]
			phase = "ready"
			say.append("chase_lost")
		return
	car_gone = true
	if real_gap < float(c["arrive_within"]):
		_set_scene()


# ---------- the scene in the road ----------

func _set_scene() -> void:
	phase = "stuck"
	t = 0.0
	wl.truck_locked = true
	wl.no_exit = true
	wl.mode = "truck"
	# It plays out in the road ahead of the truck, whichever way the truck is pointing.
	centre = wl.truck
	ahead = WorldLogic.DIRS[wl.truck_dir].normalized()
	# The one to drive at stands straight ahead if there is road there; if not, back along the way the truck came.
	var reach: float = cfg["scene"]["stretch"]
	target = centre + ahead * reach
	if not wl.truck_ok(centre + ahead * (reach - wl._thl), wl.truck_dir):
		var end := route[route.size() - 1]
		var back := route[maxi(0, route.size() - 1 - int(reach / CELL))]
		target = end if wl.truck.distance_to(end) >= wl.truck.distance_to(back) else back
	say.append("stuck")


## Everyone in the scene as it stands now: [{role, name, sheet, pos, facing, moving}].
func figures() -> Array:
	var out: Array = []
	if not phase in ["stuck", "go", "flash"]:
		return out
	var now := t if phase == "stuck" else float(cfg["scene"]["go_at"])
	for g in cfg["scene"]["groups"]:
		var cast: Dictionary = cfg["cast"][g["role"]]
		if now < float(g["from"]) or (g.has("until") and now >= float(g["until"]) and phase == "stuck"):
			continue
		if g.has("until") and phase != "stuck":
			continue
		for n in int(g["count"]):
			# "at", "step" and "walk" are [ahead of the truck, across the road]; "facing" is a turn from the truck's heading
			var across := Vector2(-ahead.y, ahead.x)
			var rel := Vector2(g["at"][0], g["at"][1]) + Vector2(g["step"][0], g["step"][1]) * n
			var facing := (wl.truck_dir + int(g["facing"])) % 8
			var moving := false
			if g.has("walk"):
				rel += Vector2(g["walk"][0], g["walk"][1]) * (now - float(g["from"]))
				moving = true
			var at := centre + ahead * rel.x + across * rel.y
			if g.get("fights", false):
				at += Vector2(facing_v(facing)) * (3.0 * sin(now * 7.0 + n * 1.7))     # back and forth at each other
			if g["role"] == "leader":
				at = target
				facing = WorldLogic.heading(wl.truck - target)
			out.append({"role": g["role"], "name": cast["name"] if n == 0 else "", "sheet": cast["sheet"], "pos": at, "facing": facing, "moving": moving})
	return out


static func facing_v(d: int) -> Vector2:
	return WorldLogic.DIRS[d]


# ---------- the walk ----------

func _set_escort() -> void:
	phase = "escort"
	done["chase"] = true
	hero = "wang"
	wl.truck_locked = false
	wl.no_exit = false
	wl._get_out()
	wl.mode = "foot"
	wl.truck_gone = true
	partner_hidden = false
	reset_partner()
	var to: Vector2 = wl.entrance(cfg["escort"]["to"])["access_v"]
	arrows = find_route(pos, to, _pavement)
	waves = []
	for f in cfg["escort"]["fights_at"]:
		waves.append(int(float(f) * (arrows.size() - 1)))
	wave_i = 0
	_next_wave()
	say.append("blinded")


func _next_wave() -> void:
	info["entry"] = [pos.x, pos.y]
	brawl = null
	if wave_i >= waves.size():
		return
	var at := int(waves[wave_i])
	var e: Dictionary = cfg["escort"]
	var spawns: Array = []
	for off in e["spawn_offsets"][wave_i % e["spawn_offsets"].size()]:
		var p := arrows[clampi(at + int(off), 0, arrows.size() - 1)]
		spawns.append([p.x, p.y])
	brawl = Brawl.open(self, {"spawns": spawns, "foe": e["foe"]}, level)
	brawl.hero_kind = "wang"
	brawl.partner_fights = false
	brawl.k = float(e["figure_scale"])


## How far along the arrows he is.
func progress() -> int:
	var best := 0
	var bd := 1e12
	for i in arrows.size():
		var d := arrows[i].distance_squared_to(pos)
		if d < bd:
			bd = d
			best = i
	return best


func _step_escort(delta: float, inp: Dictionary) -> void:
	if brawl != null:
		if brawl.phase == "idle" and progress() >= int(waves[wave_i]):
			brawl._begin()
		brawl.step(delta, inp)
		if brawl.phase == "won":
			wave_i += 1
			_next_wave()
		return
	var to: Vector2 = wl.entrance(cfg["escort"]["to"])["access_v"]
	if pos.distance_to(to) <= float(cfg["escort"]["arrive_within"]) and partner.distance_to(pos) < 40.0:
		done["alley"] = true
		phase = "over"
		hero = "jack"
		# He can see again: the two change places so the one you move is where you are standing.
		var mine := pos
		pos = partner if wl.foot_ok(partner) else mine
		partner = mine
		trail.reset(pos)
		say.append("dragon")
