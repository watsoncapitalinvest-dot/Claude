class_name UnderLogic
extends RefCounted
## The rules underground, side on, with no nodes in it.
##
## A route is a run of painted strips (3072 x 512, four rooms each). Jack walks the open lane along
## the bottom of each strip, jumps onto the pack's ledges, swims the flooded rooms, and fights
## whoever holds a room. Coordinates are strip pixels; Jack's position is his feet.

const SPEED := 250.0
const GRAVITY := 1800.0
const JUMP := 740.0            # reaches about 150 px: the pack's lowest ledges are up to 140 above the lane
const SWIM_SPEED := 130.0
## Reach is in the sheet's own pixels and grows with how big the figures are drawn.
const PUNCH := {"time": 0.4, "from": 0.1, "to": 0.3, "reach": 54.0, "damage": 1}
const KICK := {"time": 0.55, "from": 0.15, "to": 0.4, "reach": 68.0, "damage": 2}
const WIND_UP := 0.5           # every enemy attack shows this long before it lands
const STRIKE := 0.25
const RECOVER := 0.75
const HURT_SAFE := 1.0
## Enemy hit points and damage by the menu's difficulty; Jack's hit points.
const LEVELS := {"easy": [0.7, 0.5, 14], "med": [1.0, 1.0, 10], "hard": [1.4, 1.0, 8], "call_the_president": [2.0, 1.5, 6]}

var data: Dictionary
var route_id := ""
var route: Dictionary
var level := "med"
var strip_i := 0
var strip: Dictionary
var code := ""
var floor_y := 470.0
var scale := 1.0              # how big the figures are drawn, against their sheets
var defeated := {}            # boss room keys beaten on this visit underground

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := 1
var state := "idle"           # idle run jump duck punch kick hurt down swim
var state_t := 0.0
var hp := 10
var max_hp := 10
var safe_t := 0.0
var hit_done := false
var swimming := false
var swim_moving := false
var room: Dictionary = {}
var bosses: Array = []        # the fights in this strip
var boss: Dictionary = {}     # the one Jack is shut in with, if any


static func open(route_name: String, difficulty := "med") -> UnderLogic:
	var u := UnderLogic.new()
	u.setup((load("res://data/underworld.json") as JSON).data, route_name, difficulty)
	return u


func setup(all: Dictionary, route_name: String, difficulty: String) -> void:
	data = all
	route_id = route_name
	route = all["routes"][route_name]
	level = difficulty if LEVELS.has(difficulty) else "med"
	floor_y = all["floor_y"]
	scale = all["figure_scale"]
	max_hp = LEVELS[level][2]
	hp = max_hp
	_enter_strip(0, false)


## Strips read left to right, or right to left where the pack says they run west.
func _dir() -> int:
	return -1 if strip["west"] else 1


func span() -> Array:
	return strip["span"]


func _enter_strip(i: int, from_far_end: bool) -> void:
	strip_i = i
	code = route["strips"][i]
	strip = data["strips"][code]
	var x0: float = span()[0] + 40.0
	var x1: float = span()[1] - 40.0
	var start: float = (x1 if strip["west"] else x0)
	var far: float = (x0 if strip["west"] else x1)
	pos = Vector2(far if from_far_end else start, floor_y)
	vel = Vector2.ZERO
	facing = _dir() * (-1 if from_far_end else 1)
	state = "idle"
	swimming = false
	boss = {}
	bosses = []
	for b in data["bosses"]:
		if b["strip_code"] == code and not defeated.has(b["room"]):
			var r := _room_by_key(b["room"])
			bosses.append({"def": b, "room": r, "pos": Vector2(r["x"] + 384.0 + 200.0 * _dir(), floor_y), "facing": -_dir(),
				"hp": int(ceil(b["hp"] * LEVELS[level][0])), "max_hp": int(ceil(b["hp"] * LEVELS[level][0])),
				"state": "wait", "t": 0.0, "attack": 0, "hit_done": false, "flash": 0.0})
	_find_room()


func _room_by_key(key: String) -> Dictionary:
	for r in strip["rooms"]:
		if r["key"] == key:
			return r
	return {}


func _find_room() -> void:
	for r in strip["rooms"]:
		if pos.x >= r["x"] and pos.x < r["x"] + 768.0:
			room = r
			return


func on_floor() -> bool:
	return not swimming and vel.y == 0.0 and (pos.y >= floor_y or _ledge_under(pos) >= 0.0)


## The top of a ledge Jack is standing on, or -1.
func _ledge_under(p: Vector2) -> float:
	for r in strip["rooms"]:
		for l in r["ledges"]:
			if p.x >= l[0] and p.x <= l[0] + l[2] and absf(p.y - l[1]) < 0.5:
				return l[1]
	return -1.0


func ducking() -> bool:
	return state == "duck"


func busy() -> bool:
	return state in ["punch", "kick", "hurt", "down"]


## One tick. inp is {"x", "y", "jump", "jump_held", "action", "alt"}.
## Returns "" to carry on, "back" when Jack leaves the way he came in, "end" at the far end of the route.
func step(delta: float, inp: Dictionary) -> String:
	state_t += delta
	safe_t = maxf(0.0, safe_t - delta)
	var x: float = inp.get("x", 0.0)
	var y: float = inp.get("y", 0.0)

	if state == "down":
		vel.x = 0.0
		_fall(delta)
		if state_t >= 1.6:
			# Back to where this strip is entered, on his feet, and the fights here start over.
			hp = max_hp
			_enter_strip(strip_i, false)
		return ""

	swimming = room.get("swim_top", 0) > 0 and state != "hurt"
	if swimming:
		_swim(delta, x, y)
	else:
		_walk(delta, x, y, inp)
	_strike_bosses()
	for b in bosses:
		_step_boss(b, delta)

	# Shut in with whoever holds this room until they are beaten.
	if not boss.is_empty():
		pos.x = clampf(pos.x, boss["room"]["x"] + 30.0, boss["room"]["x"] + 738.0)
		if boss["state"] == "gone":
			defeated[boss["def"]["room"]] = true
			boss = {}
	# The ends of the strip.
	var s := span()
	var at_far: bool = (pos.x <= s[0] + 10.0) if strip["west"] else (pos.x >= s[1] - 10.0)
	var at_near: bool = (pos.x >= s[1] - 10.0) if strip["west"] else (pos.x <= s[0] + 10.0)
	if at_far and x * _dir() > 0.0:
		if strip_i == route["strips"].size() - 1:
			return "end"
		_enter_strip(strip_i + 1, false)
	elif at_near and x * _dir() < 0.0:
		if strip_i == 0:
			return "back"
		_enter_strip(strip_i - 1, true)
	pos.x = clampf(pos.x, s[0] + 8.0, s[1] - 8.0)
	_find_room()
	return ""


func _walk(delta: float, x: float, y: float, inp: Dictionary) -> void:
	var grounded := on_floor()
	if state == "swim":
		state = "jump"  # out of the water: he drops to the lane
	if state == "hurt":
		if state_t >= 0.35:
			state = "idle"
	elif state in ["punch", "kick"]:
		vel.x = 0.0
		var a: Dictionary = PUNCH if state == "punch" else KICK
		if state_t >= a["time"]:
			state = "idle"
	else:
		var duck: bool = y > 0.0 and grounded
		vel.x = 0.0 if duck else x * SPEED
		if x != 0.0:
			facing = 1 if x > 0.0 else -1
		if grounded and inp.get("jump", false) and not duck:
			vel.y = -JUMP
			grounded = false
		if grounded and inp.get("action", false):
			_go("punch")
			hit_done = false
			vel.x = 0.0
		elif grounded and inp.get("alt", false):
			_go("kick")
			hit_done = false
			vel.x = 0.0
		elif not grounded:
			_go("jump")
		elif duck:
			_go("duck")
		elif x != 0.0:
			_go("run")
		else:
			_go("idle")
	if not inp.get("jump_held", false) and vel.y < -240.0:
		vel.y = -240.0  # let go early for a short hop
	pos.x += vel.x * delta
	_fall(delta)


func _fall(delta: float) -> void:
	if on_floor() and vel.y >= 0.0:
		return
	var before := pos.y
	vel.y += GRAVITY * delta
	pos.y += vel.y * delta
	if vel.y > 0.0:
		# Ledges are landed on from above and jumped up through from below.
		var land := floor_y
		for r in strip["rooms"]:
			for l in r["ledges"]:
				if pos.x >= l[0] and pos.x <= l[0] + l[2] and before <= l[1] and pos.y >= l[1]:
					land = minf(land, l[1])
		if pos.y >= land:
			pos.y = land
			vel.y = 0.0


func _swim(delta: float, x: float, y: float) -> void:
	_go("swim")
	if x != 0.0:
		facing = 1 if x > 0.0 else -1
	var v := Vector2(x, y).limit_length(1.0) * SWIM_SPEED
	swim_moving = v != Vector2.ZERO
	vel = Vector2.ZERO
	pos += v * delta
	# pos is his feet on land; in the water the sheet hangs from his waist, 40 above that
	pos.y = clampf(pos.y, float(room["swim_top"]) + 40.0 * scale, floor_y)


func _go(s: String) -> void:
	if state != s:
		state = s
		state_t = 0.0


func _strike_bosses() -> void:
	if not state in ["punch", "kick"] or hit_done:
		return
	var a: Dictionary = PUNCH if state == "punch" else KICK
	if state_t < a["from"] or state_t > a["to"]:
		return
	for b in bosses:
		if b["state"] in ["wait", "dying", "gone"]:
			continue
		var dx: float = (b["pos"].x - pos.x) * facing
		if dx > -10.0 and dx <= a["reach"] * scale and absf(b["pos"].y - pos.y) < 60.0 * scale:
			hit_done = true
			b["hp"] -= a["damage"]
			b["flash"] = 0.15
			if b["hp"] <= 0:
				b["state"] = "dying"
				b["t"] = 0.0
			return


func _step_boss(b: Dictionary, delta: float) -> void:
	b["t"] += delta
	b["flash"] = maxf(0.0, b["flash"] - delta)
	var d: Dictionary = b["def"]
	var r: Dictionary = b["room"]
	var dx: float = pos.x - b["pos"].x
	var atk: Dictionary = d["attacks"][b["attack"] % d["attacks"].size()]
	match b["state"]:
		"wait":
			# He wakes when Jack is well inside his room, and the room shuts.
			if pos.x > r["x"] + 110.0 and pos.x < r["x"] + 658.0 and state != "down":
				b["state"] = "walk"
				b["t"] = 0.0
				boss = b
		"walk":
			b["facing"] = 1 if dx >= 0.0 else -1
			if state == "down":
				pass
			elif absf(dx) > atk["reach"] - 20.0:
				b["pos"].x = clampf(b["pos"].x + b["facing"] * d["speed"] * delta, r["x"] + 60.0, r["x"] + 708.0)
			else:
				b["state"] = "windup"
				b["t"] = 0.0
		"windup":
			if b["t"] >= WIND_UP:
				b["state"] = "strike"
				b["t"] = 0.0
				b["hit_done"] = false
		"strike":
			var reach: float = (pos.x - b["pos"].x) * b["facing"]
			var dodged: bool = atk.get("high", false) and ducking()
			if not b["hit_done"] and reach > -8.0 and reach <= atk["reach"] and pos.y > floor_y - 70.0 * scale and not dodged \
					and safe_t <= 0.0 and state != "down" and not swimming:
				b["hit_done"] = true
				_hurt(int(ceil(atk["damage"] * LEVELS[level][1])), b["facing"])
			if b["t"] >= STRIKE:
				b["state"] = "recover"
				b["t"] = 0.0
		"recover":
			if b["t"] >= RECOVER:
				b["state"] = "walk"
				b["t"] = 0.0
				b["attack"] += 1
		"dying":
			if b["t"] >= 1.2:
				b["state"] = "gone"


func _hurt(damage: int, from_dir: int) -> void:
	hp -= damage
	safe_t = HURT_SAFE
	vel = Vector2(from_dir * 160.0, -260.0)
	if hp <= 0:
		hp = 0
		_go("down")
	else:
		_go("hurt")
