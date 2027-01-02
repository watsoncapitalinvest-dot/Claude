class_name Brawl
extends RefCounted
## A fight in a top-down room: the one you play, his partner, and whoever comes at them.
## John: "as you approach you get attacked from all angles by 6 guys, 2 take Miao Yin"; she "always gets taken
## away"; "Gracie gets shoved to the ground". Where people stand and come in is data/encounters.json.
## Every number in here is mine.

const JAB := {"time": 0.3, "at": 0.1, "reach": 40.0, "damage": 1}
const BIG := {"time": 0.55, "at": 0.25, "reach": 46.0, "damage": 4, "whiff": 0.25, "luck": 0.35}
const WANG_JAB := {"time": 0.2, "at": 0.07, "reach": 40.0, "damage": 1}
const WANG_KICK := {"time": 0.4, "at": 0.15, "reach": 52.0, "damage": 2}
const WIND_UP := 0.45
const RECOVER := 0.7

var room                   # a RoomLogic, or the Street: pos, partner, slide, toward, reachable_near, info, reset_partner
var hero_kind := "jack"
var partner_fights := true # false: he cannot see, and a man who reaches him hurts you
var k := 1.0               # the size of the figures here against a room's
var begun := 0
var fight_t := 0.0
var fell := false           # a fight that cannot be won ended with him on the floor
var def: Dictionary
var level := "med"
var phase := "idle"        # idle, fight, won
var hp := 12
var max_hp := 12
var safe_t := 0.0
var face := Vector2.UP
var atk: Dictionary = {}
var atk_t := 0.0
var atk_done := false
var whiffs := 0
var accidental := 0
var stand: Array = []      # the people who are there before it starts
var foes: Array = []
var partner_cool := 0.0
var partner_swing := 0.0
var restarts := 0
var way_out := Vector2.ZERO   # where she is carried out
var rng := RandomNumberGenerator.new()


static func open(r, d: Dictionary, level: String) -> Brawl:
	var b := Brawl.new()
	b.room = r
	b.def = d
	b.level = level
	b.max_hp = int(round(12 * UnderLogic.LEVELS[level][2]))
	b.rng.seed = 1986
	b.reset()
	return b


func reset() -> void:
	phase = "idle"
	hp = max_hp
	foes = []
	stand = []
	atk = {}
	for s in def.get("stand", []):
		stand.append({"id": s["id"], "name": s["name"], "sheet": s["sheet"], "pos": room.reachable_near(Vector2(s["x"], s["y"])), "facing": 4, "state": "stand", "t": 0.0})


func locked() -> bool:
	return not atk.is_empty()


func _who(id: String) -> Dictionary:
	for s in stand:
		if s["id"] == id:
			return s
	return {}


func _begin() -> void:
	phase = "fight"
	begun += 1
	fight_t = 0.0
	if def.has("exit"):
		way_out = room.reachable_near(Vector2(def["exit"][0], def["exit"][1]))
	var grabbers: Array = []
	for g in def.get("grabbers", []):
		grabbers.append(int(g))       # numbers out of a JSON file are not whole numbers until told to be
	for i in def["spawns"].size():
		var p: Array = def["spawns"][i]
		foes.append({"pos": room.reachable_near(Vector2(p[0], p[1])), "facing": 4, "hp": int(def["foe"]["hp"]), "state": "walk", "t": 0.0,
			"grab": grabbers.has(i), "slot": i, "hit_done": false, "flash": 0.0,
			"sheet": def["sheets"][i] if def.has("sheets") else def["foe"].get("sheet", "")})


func alive(f: Dictionary) -> bool:
	return not f["state"] in ["down", "gone"]


## One tick, after the room has moved the hero. inp is the same input the room had.
func step(delta: float, inp: Dictionary) -> void:
	var v := Vector2(inp.get("x", 0.0), inp.get("y", 0.0))
	if v != Vector2.ZERO and atk.is_empty():
		face = v.normalized()
	safe_t = maxf(0.0, safe_t - delta)
	if phase == "idle":
		if not def.has("trigger"):
			return            # whoever owns this fight says when it starts
		var tr: Dictionary = def["trigger"]
		if room.pos.distance_to(Vector2(tr["x"], tr["y"])) <= float(tr["r"]):
			_begin()
		return
	if phase == "won":
		return
	# the hero's own swing
	if atk.is_empty():
		if inp.get("action", false):
			_swing(WANG_JAB if hero_kind == "wang" else JAB)
		elif inp.get("alt", false):
			_swing(WANG_KICK if hero_kind == "wang" else BIG)
	else:
		atk_t += delta
		if not atk_done and atk_t >= float(atk["at"]):
			atk_done = true
			_land()
		if atk_t >= float(atk["time"]):
			atk = {}
	_step_partner(delta)
	for f in foes:
		_step_foe(f, delta)
	for s in stand:
		s["t"] += delta
	var left := 0
	for f in foes:
		if not f["grab"] and alive(f):
			left += 1
	var taken: Dictionary = _who(def.get("taken", ""))
	fight_t += delta
	if def.has("rigged"):
		# This one cannot be won. It ends when they have what they came for and he has had enough.
		if (taken.is_empty() or taken["state"] == "gone") and (fight_t >= float(def["rigged"]["after"]) or hp <= 1):
			fell = true
			phase = "won"
		return
	if left == 0 and (taken.is_empty() or taken["state"] == "gone"):
		phase = "won"


var sounds: Array = []         # what should be heard this tick; whoever shows this plays them and empties it

func _snd(n: String) -> void:
	if sounds.size() < 16:
		sounds.append(n)


func _swing(a: Dictionary) -> void:
	_snd("swing")
	atk = a.duplicate()
	atk_t = 0.0
	atk_done = false
	atk["miss"] = a.has("whiff") and rng.randf() < float(a["whiff"])
	atk["lucky"] = atk["miss"] and rng.randf() < float(a["luck"])


func _land() -> void:
	var best := {}
	for f in foes:
		var to: Vector2 = f["pos"] - room.pos
		if alive(f) and to.length() <= float(atk["reach"]) * k and (to.length() < 8.0 or to.normalized().dot(face) > 0.3):
			if best.is_empty() or to.length() < (best["pos"] - room.pos).length():
				best = f
	if best.is_empty():
		return
	var damage: int = atk["damage"]
	if atk["miss"]:
		whiffs += 1
		if not atk["lucky"]:
			return
		accidental += 1
		damage = 999
	hit(best, damage, face)


## The two carrying her off cannot be stopped.
func hit(f: Dictionary, damage: int, from: Vector2) -> void:
	_snd("hit_big" if damage >= 2 else "hit")
	f["flash"] = 0.15
	if f["grab"]:
		return
	if def.has("rigged"):
		damage = 0            # he can hit them all he likes
	f["hp"] -= damage
	f["pos"] = room.slide(f["pos"], from * 10.0 * k)
	f["state"] = "down" if f["hp"] <= 0 else "hurt"
	f["t"] = 0.0


func _step_partner(delta: float) -> void:
	partner_cool = maxf(0.0, partner_cool - delta)
	partner_swing = maxf(0.0, partner_swing - delta)
	if not partner_fights:
		return
	# He takes a man of his own: not the one nearest the hero, unless there is only one left.
	var yours := {}
	for f in foes:
		if alive(f) and not f["grab"] and (yours.is_empty() or f["pos"].distance_to(room.pos) < yours["pos"].distance_to(room.pos)):
			yours = f
	var his := {}
	for f in foes:
		if alive(f) and not f["grab"] and f != yours and (his.is_empty() or f["pos"].distance_to(room.partner) < his["pos"].distance_to(room.partner)):
			his = f
	if his.is_empty():
		his = yours
	if his.is_empty():
		return
	var to: Vector2 = his["pos"] - room.partner
	room.partner_dir = WorldLogic.heading(to)
	if to.length() > 30.0 * k:
		room.partner = room.slide(room.partner, room.toward(room.partner, his["pos"]) * 130.0 * k * delta)
		room.partner_moving = true
	elif partner_cool <= 0.0:
		partner_cool = 0.6
		partner_swing = 0.2
		_snd("swing")
		hit(his, 1, to.normalized())


func _step_foe(f: Dictionary, delta: float) -> void:
	f["t"] += delta
	f["flash"] = maxf(0.0, f["flash"] - delta)
	var speed: float = def["foe"]["speed"]
	if f["grab"]:
		var girl: Dictionary = _who(def["taken"])
		var out := way_out
		if f["state"] == "gone":
			return
		if girl["state"] == "stand":
			_walk(f, girl["pos"], speed * 1.3, delta)
			var both := true
			for g in foes:
				both = both and (not g["grab"] or g["pos"].distance_to(girl["pos"]) < 26.0)
			if f["pos"].distance_to(girl["pos"]) < 60.0:
				var other: Dictionary = _who(def.get("shoved", ""))
				if not other.is_empty() and other["state"] == "stand":
					other["state"] = "down"
			if both:
				girl["state"] = "carried"
		else:
			_walk(f, out, speed, delta)
			if f["slot"] == int(def["grabbers"][0]):
				girl["pos"] = f["pos"] + Vector2(12, 0)
				girl["facing"] = f["facing"]
			if f["pos"].distance_to(out) < 8.0:
				f["state"] = "gone"
				var all_out := true
				for g in foes:
					all_out = all_out and (not g["grab"] or g["state"] == "gone")
				if all_out:
					girl["state"] = "gone"
		return
	match f["state"]:
		"walk":
			var target: Vector2 = room.pos if f["slot"] % 2 == 0 or def.has("rigged") else room.partner
			var to: Vector2 = target - f["pos"]
			if to.length() > 26.0 * k:
				_walk(f, target, speed, delta)
			elif _turn_free(f):
				f["facing"] = WorldLogic.heading(to)
				f["state"] = "windup"
				f["t"] = 0.0
		"windup":
			if f["t"] >= WIND_UP:
				f["state"] = "strike"
				_snd("foe_swing")
				f["t"] = 0.0
				var at_him: bool = (f["slot"] % 2 == 0 or def.has("rigged")) and f["pos"].distance_to(room.pos) <= 34.0 * k
				var at_blind: bool = f["slot"] % 2 == 1 and not partner_fights and f["pos"].distance_to(room.partner) <= 34.0 * k
				if (at_him or at_blind) and safe_t <= 0.0:
					_hurt(int(ceil(float(def["foe"]["damage"]) * UnderLogic.LEVELS[level][1])))
		"strike":
			if f["t"] >= 0.2:
				f["state"] = "recover"
				f["t"] = 0.0
		"recover":
			if f["t"] >= RECOVER:
				f["state"] = "walk"
		"hurt":
			if f["t"] >= 0.3:
				f["state"] = "walk"


## One man swings at the hero at a time.
func _turn_free(f: Dictionary) -> bool:
	for o in foes:
		if o != f and o["slot"] % 2 == f["slot"] % 2 and o["state"] in ["windup", "strike"]:
			return false
	return true


func _walk(f: Dictionary, to: Vector2, speed: float, delta: float) -> void:
	var d: Vector2 = to - f["pos"]
	if d.length() < 1.0:
		return
	var way: Vector2 = room.toward(f["pos"], to)
	f["facing"] = WorldLogic.heading(way)
	f["pos"] = room.slide(f["pos"], way * minf(speed * delta, d.length()))


func _hurt(damage: int) -> void:
	_snd("hurt")
	hp -= damage
	if def.has("rigged"):
		hp = maxi(hp, 1)
	safe_t = 0.8
	if hp <= 0:
		# Knocked out: it starts again from the walk in.
		restarts += 1
		room.pos = Vector2(room.info["entry"][0], room.info["entry"][1])
		room.reset_partner()
		reset()
