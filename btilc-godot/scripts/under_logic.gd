class_name UnderLogic
extends RefCounted
## The rules underground, side on, with no nodes in it.
##
## A chapter is a run of rooms (768 x 512 each) taken in the script's order. Each room is come into and left by
## what is painted in it: a door, a lift, a ladder, a rope, the surface of the water, or its open end.
## You play Jack or Wang and the other one fights beside you. Coordinates are room pixels; a position is feet.

const GRAVITY := 1800.0
const SWIM_SPEED := 130.0
const WIND_UP := 0.5           # every enemy attack shows this long before it lands
const STRIKE := 0.25
const RECOVER := 0.75
const HURT_SAFE := 1.0
const RIDE := 2.4              # seconds inside a lift
## Enemy hit points, enemy damage, and the hero's hit points, by the menu's difficulty.
const LEVELS := {"easy": [0.7, 0.5, 1.4], "med": [1.0, 1.0, 1.0], "hard": [1.4, 1.0, 0.8], "call_the_president": [2.0, 1.5, 0.6]}
## The design plan: "Jack is unreliable and lucky. Wang is reliable and skilled. The contrast must be felt in
## the controls." Jack: a weak jab that always lands, and a big punch that misses a quarter of the time, and
## a third of those misses floor the man anyway. Wang: a three-hit combo, a kick that never misses, a flying kick.
## Reach is in the sheet's own pixels and grows with how big the figures are drawn.
const HEROES := {
	"jack": {"name": "Jack Burton", "speed": 215.0, "jump": 740.0, "hp": 12,
		"light": [{"clip": "jab", "time": 0.34, "from": 0.08, "to": 0.24, "reach": 50.0, "damage": 1}],
		"heavy": {"clip": "big_punch", "time": 0.62, "from": 0.2, "to": 0.42, "reach": 66.0, "damage": 4, "whiff": 0.25, "luck": 0.35},
		"air": {}, "rest": 0.9},
	"wang": {"name": "Wang Chi", "speed": 275.0, "jump": 800.0, "hp": 8,
		"light": [{"clip": "combo1", "time": 0.22, "from": 0.05, "to": 0.16, "reach": 48.0, "damage": 1},
			{"clip": "combo2", "time": 0.26, "from": 0.06, "to": 0.2, "reach": 60.0, "damage": 1},
			{"clip": "combo3", "time": 0.4, "from": 0.1, "to": 0.32, "reach": 74.0, "damage": 2}],
		"heavy": {"clip": "spin_kick", "time": 0.34, "from": 0.08, "to": 0.24, "reach": 64.0, "damage": 2},
		"air": {"clip": "flying_kick", "time": 0.45, "from": 0.05, "to": 0.4, "reach": 70.0, "damage": 2, "dash": 380.0}, "rest": 0.35},
}


## Jack or Wang: the one you play, or the one beside you. Both run on the same rules and the same kind of input.
class Fighter extends RefCounted:
	var kind := "jack"
	var def: Dictionary
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var facing := 1
	var state := "idle"       # idle run jump duck attack hurt down swim climb
	var t := 0.0
	var atk: Dictionary = {}
	var hit_done := false
	var miss := false
	var lucky := false
	var combo := 0
	var since := 9.0          # seconds since his last attack ended
	var queued := false
	var air_used := false
	var swim_moving := false
	var rest := 0.0

	func go(s: String) -> void:
		if state != s:
			state = s
			t = 0.0

	func busy() -> bool:
		return state in ["attack", "hurt", "down", "climb"]


var data: Dictionary
var chapter_id := ""
var chapter: Dictionary
var level := "med"
var keys: Array = []          # this chapter's rooms, in order
var room_i := 0
var room: Dictionary = {}
var room_t := 0.0
var floor_y := 470.0
var scale := 1.0              # how big the figures are drawn, against their sheets
var hero: Fighter
var partner: Fighter
var party: Array = []         # Egg and the fighters: {id, pos, facing, state, t, cool, slot}
var people: Array = []        # whoever stands in this room and is not fought
var boss: Dictionary = {}     # the named one who holds this room, if anyone; he is one of foes
var foes: Array = []          # everyone to be fought in this room who has come in so far
var waiting: Array = []       # the kinds still to come in, as the ones before them go down
var had_foes := false
var defeated := {}
var hp := 10
var max_hp := 10
var hps := {}               # each hero's own hit points, kept while the other is being played
var safe_t := 0.0
var trans: Dictionary = {}    # a door, lift, ladder or rope being gone through: {phase, kind, t, dur}
var hint := ""                # what pressing up would do here
var whiffs := 0               # big punches that missed
var accidental := 0           # ...and floored him anyway
var rng := RandomNumberGenerator.new()
var plain := false
var extra: Dictionary = {}    # data/under_extra.json: what the agreed plan adds to the rooms
var air := 1.0                # 1 full, 0 drowned; only runs down under water
var drowned := 0
var hangers: Array = []       # what hangs in the water to be swum round or knocked aside: {pos, up}
var tangled := 0.0
var punch_t := 0.0
var prompt: Dictionary = {}   # the reflex moment: {key, t, window, boss, stage, stages}
var prompt_misses := 0
var prompt_hits := 0
var cut: Array = []           # stills with a line each, shown before the story picks up elsewhere
var auto_cut := true          # nobody is watching (tests): stills are skipped
var say: Array = []           # talk for the screen to put up
var said := {}
var crawl_done := false
var seen := 0
var freed := {}               # which locks have been opened, by what they free


## plain: the rooms as first built, without what data/under_extra.json adds (the tests of the moves use it).
static func open(chapter_name: String, difficulty := "med", hero_kind := "jack", plain := false) -> UnderLogic:
	var u := UnderLogic.new()
	u.plain = plain
	u.setup((load("res://data/underworld.json") as JSON).data, chapter_name, difficulty, hero_kind)
	return u


func setup(all: Dictionary, chapter_name: String, difficulty: String, hero_kind: String) -> void:
	data = all
	extra = (load("res://data/under_extra.json") as JSON).data
	if plain:
		extra = {"air_seconds": 1e9, "flood_seconds": 1e9, "prompt_window": 0.75, "rooms": {}, "random_from": [], "bosses": {}, "party": {}, "chapters": {}}
	chapter_id = chapter_name
	chapter = all["chapters"][chapter_name]
	keys = chapter["rooms"]
	level = difficulty if LEVELS.has(difficulty) else "med"
	floor_y = all["floor_y"]
	scale = all["figure_scale"]
	rng.seed = 1986
	hero = Fighter.new()
	hero.kind = hero_kind if HEROES.has(hero_kind) else "jack"
	hero.def = HEROES[hero.kind]
	partner = Fighter.new()
	partner.kind = "wang" if hero.kind == "jack" else "jack"
	partner.def = HEROES[partner.kind]
	for k in HEROES:
		hps[k] = _full(k)
	max_hp = _full(hero.kind)
	hp = max_hp
	var all_party: Array = chapter["party"] + extra["party"].get(chapter_name, [])
	for i in all_party.size():
		var pm: Dictionary = all_party[i]
		party.append({"id": pm["id"], "art": pm, "fights": pm.get("fights", pm["kind"] != "bride"), "from_i": keys.find(pm["from"]) if pm.has("from") else 0,
			"until_i": keys.find(pm["until"]) if pm.has("until") else 9999, "group": pm.get("group", ""),
			"pos": Vector2.ZERO, "facing": 1, "state": "idle", "t": 0.0, "cool": 1.0 + i * 0.6, "slot": i})
	_enter_room(0)
	if chapter.has("arrive"):
		trans = {"phase": "ride", "kind": "lift", "t": 0.0, "dur": RIDE, "going": chapter["arrive"].get("going", "down"),
			"floods": chapter["arrive"].get("floods", false), "start": true}
	else:
		_come_in()


func _full(kind: String) -> int:
	return int(ceil(HEROES[kind]["hp"] * LEVELS[level][2]))


## Change who you are playing, on the spot. The one you leave carries on beside you.
func swap() -> void:
	if in_transition() or hero.busy() or partner.busy():
		return
	hps[hero.kind] = hp
	var was := hero
	hero = partner
	partner = was
	partner.rest = 0.4
	max_hp = _full(hero.kind)
	hp = hps[hero.kind]


## +1 where the room is walked left to right, -1 where the pack says it reads the other way.
func flow() -> int:
	return -1 if room["west"] else 1


## How wide this room is. Most are 768; the wedding hall is two rooms wide.
func width() -> float:
	return float(room.get("w", 768.0))


func entry_x() -> float:
	return float(room["entry"].get("x", width() - 60.0 if room["west"] else 60.0))


func exit_x() -> float:
	return float(room["exit"].get("x", 0.0 if room["west"] else width()))


func _enter_room(i: int) -> void:
	room_i = i
	room = data["rooms"][keys[i]].duplicate()
	room.merge(extra["rooms"].get(keys[i], {}), true)
	room_t = 0.0
	crawl_done = not room.has("crawl")
	tangled = 0.0
	prompt = {}
	if room.has("say_in") and not said.has(room["key"]):
		said[room["key"]] = true
		say.append(room["say_in"])
	# What hangs in the water is somewhere else every time. There is always a way round each one.
	hangers = []
	var top := float(room["swim_top"])
	for n in int(room.get("hanging", 0)):
		var count := int(room["hanging"])
		var hx := lerpf(150.0, width() - 190.0, (n + 0.5) / count) + rng.randf_range(-18.0, 18.0)
		hangers.append({"pos": Vector2(hx, rng.randf_range(top + 70.0, floor_y - 40.0)), "up": true})
	hint = ""
	var on_land := float(room["swim_top"]) <= 0.0
	for f in [hero, partner]:
		f.pos = Vector2(entry_x(), floor_y)
		f.vel = Vector2.ZERO
		f.facing = flow()
		f.state = "idle" if on_land else "swim"
		f.t = 0.0
		f.atk = {}
		f.combo = 0
	partner.pos.x = clampf(entry_x() - flow() * 46.0, 30.0, width() - 30.0)
	for m in party:
		m["pos"] = Vector2(clampf(entry_x() - flow() * (80.0 + m["slot"] * 30.0), 30.0, width() - 30.0), floor_y)
		m["facing"] = flow()
		m["state"] = "idle"
	people = []
	for p in data["people"]:
		if p["room"] == room["key"]:
			people.append(p)
	boss = {}
	foes = []
	waiting = []
	if not defeated.has(room["key"]):
		for b in data["bosses"]:
			if b["room"] == room["key"]:
				boss = _foe(b, true)
				boss["rule"] = extra["bosses"].get("%s@%s" % [b["id"], room["key"]], {})
				foes.append(boss)
		waiting = room["foes"].duplicate()
		for n in rng.randi_range(0, int(room.get("random_foes", 0))):
			waiting.append(extra["random_from"][rng.randi_range(0, extra["random_from"].size() - 1)])
		while foes.size() < 3 and not waiting.is_empty():
			foes.append(_foe(data["foe_types"][waiting.pop_front()], false))
	had_foes = not foes.is_empty()


func _foe(def: Dictionary, is_boss: bool) -> Dictionary:
	var full := int(ceil(def["hp"] * LEVELS[level][0])) if is_boss else int(def["hp"])
	var n := foes.size()
	var x := clampf(width() * 0.5 + flow() * (200.0 + n * 56.0), 60.0, width() - 60.0) if room_t == 0.0 else (width() - 60.0 if flow() > 0 else 60.0)
	return {"def": def, "boss": is_boss, "pos": Vector2(x, floor_y), "facing": -flow(), "hp": full, "max_hp": full,
		"state": "wait" if room_t == 0.0 else "walk", "t": 0.0, "attack": 0, "hit_done": false, "flash": 0.0, "slot": n}


func alive(b: Dictionary) -> bool:
	return not b["state"] in ["dying", "gone"]


## The nearest one still standing, or {}.
func nearest_foe(x: float) -> Dictionary:
	var best := {}
	for b in foes:
		if alive(b) and (best.is_empty() or absf(b["pos"].x - x) < absf(best["pos"].x - x)):
			best = b
	return best


## Whoever holds the room has been dealt with, so its way out is open.
func clear() -> bool:
	if not waiting.is_empty():
		return false
	for b in foes:
		if b["state"] != "gone":
			return false
	return true


func fighting() -> bool:
	for b in foes:
		if alive(b) and b["state"] != "wait":
			return true
	return false


func in_transition() -> bool:
	return not trans.is_empty()


## 0 = the room is seen, 1 = black. The screen fades with it.
func fade() -> float:
	if trans.is_empty():
		return 0.0
	var k := clampf(trans["t"] / trans["dur"], 0.0, 1.0)
	match trans["phase"]:
		"out":
			return k if trans["kind"] != "climb" else clampf(k * 2.0 - 1.0, 0.0, 1.0)
		"in":
			return 1.0 - k if trans["kind"] != "rope" else clampf(1.0 - k * 3.0, 0.0, 1.0)
	return 1.0


func on_floor(f: Fighter) -> bool:
	return f.state != "swim" and f.vel.y == 0.0 and (f.pos.y >= floor_y or _on_ledge(f.pos))


func _on_ledge(p: Vector2) -> bool:
	for l in room["ledges"]:
		if p.x >= l[0] and p.x <= l[0] + l[2] and absf(p.y - l[1]) < 0.5:
			return true
	return false


## One tick. inp is {"x", "y", "jump", "jump_held", "action", "alt"}.
## Returns "" to carry on, "back" when the hero goes back up the way he came, "end" when the chapter is done.
func step(delta: float, inp: Dictionary) -> String:
	safe_t = maxf(0.0, safe_t - delta)
	room_t += delta
	punch_t = maxf(0.0, punch_t - delta)
	if not cut.is_empty():
		if auto_cut:
			cut = []
			_after_cut()
		return ""
	if not trans.is_empty():
		return _step_trans(delta, inp)
	if not prompt.is_empty():
		_step_prompt(delta, inp)
		return ""
	var wet := float(room["swim_top"]) > 0.0
	if wet:
		air -= delta / float(extra["air_seconds"])
		if air <= 0.0:
			_drown()
			return ""
	else:
		air = 1.0
	if hero.state == "down":
		hero.t += delta
		hero.vel.x = 0.0
		_fall(hero, delta)
		if hero.t >= 1.6:
			# Back on his feet where this room is come into, and whoever holds it starts over.
			for k in HEROES:
				hps[k] = _full(k)
			hp = max_hp
			_enter_room(room_i)
		return ""
	if inp.get("swap", false):
		swap()
	if not crawl_done:
		_step_crawl(delta, inp)
	elif tangled > 0.0:
		tangled -= delta
	else:
		_step_fighter(hero, inp, delta)
		_step_hangers(inp)
	_step_fighter(partner, _partner_input() if crawl_done else {}, delta)
	for m in party:
		_step_member(m, delta)
	for b in foes:
		_step_foe(b, delta)
	if had_foes and clear() and not defeated.has(room["key"]):
		defeated[room["key"]] = true
		hp = mini(max_hp, hp + 2)   # a breath once the room is won
	return _ways_out(inp)


# ---------- air, and what hangs in the water ----------

func _drown() -> void:
	drowned += 1
	air = 1.0
	var flooded: bool = room_i > 0 and data["rooms"][keys[room_i - 1]]["exit"].get("floods", false)
	_enter_room(room_i)
	if flooded:
		# John: out of air starts again "from the lift stalling".
		var ex: Dictionary = data["rooms"][keys[room_i - 1]]["exit"]
		trans = {"phase": "ride", "kind": "lift", "t": 0.0, "dur": _ride_time(ex), "going": ex.get("going", "down"),
			"floods": true, "inside": ex.get("inside", []), "start": true, "from": 0.5}
		trans["t"] = trans["dur"] * 0.5
	else:
		_come_in()


func _ride_time(ex: Dictionary) -> float:
	if not ex.get("floods", false):
		return RIDE
	return RIDE * 1.6 if plain else RIDE + float(extra["flood_seconds"]) * 2.0


func _step_hangers(inp: Dictionary) -> void:
	for h in hangers:
		if not h["up"]:
			continue
		var d: float = h["pos"].distance_to(hero.pos + Vector2(0, -20.0))
		if inp.get("action", false) and d < 80.0:
			# knocked out of the way; it costs a breath
			h["up"] = false
			punch_t = 0.25
			air -= 0.04
		elif d < 34.0:
			h["up"] = false
			tangled = 0.8
			air -= 0.08


# ---------- under the walkway ----------

## Are the guards looking down just now? And are they about to?
func looking() -> bool:
	var c: Dictionary = room["crawl"]
	return fmod(room_t, float(c["every"])) >= float(c["every"]) - float(c["look"])


func about_to_look() -> bool:
	var c: Dictionary = room["crawl"]
	return not looking() and fmod(room_t, float(c["every"])) >= float(c["every"]) - float(c["look"]) - 0.7


func _step_crawl(delta: float, inp: Dictionary) -> void:
	var c: Dictionary = room["crawl"]
	var x: float = inp.get("x", 0.0)
	hero.go("climb")
	hero.pos.y = float(c["y"])
	hero.vel = Vector2.ZERO
	if x != 0.0:
		if looking():
			seen += 1
			_enter_room(room_i)
			_come_in()
			return
		hero.facing = 1 if x > 0.0 else -1
		hero.pos.x = clampf(hero.pos.x + x * float(c["speed"]) * delta, 24.0, width() - 24.0)
		hero.t += delta
	if hero.pos.x * flow() >= float(c["to"]) * flow():
		crawl_done = true
		hero.go("jump")


# ---------- the reflex moment ----------

const PROMPT_KEYS := ["action", "jump", "alt"]

func _start_prompt(b: Dictionary, stage := 0) -> void:
	prompt = {"key": PROMPT_KEYS[rng.randi_range(0, 2)], "t": 0.0, "window": float(extra["prompt_window"]), "boss": b,
		"stage": stage, "stages": int(b["rule"].get("prompts", 1))}


func _step_prompt(delta: float, inp: Dictionary) -> void:
	prompt["t"] += delta
	var right: bool = inp.get(prompt["key"], false)
	var wrong := false
	for k in PROMPT_KEYS:
		wrong = wrong or (k != prompt["key"] and inp.get(k, false))
	if right:
		prompt_tap()
	elif wrong or prompt["t"] >= prompt["window"]:
		# Missed: he gets a quarter of his health back and the fight goes on.
		var b: Dictionary = prompt["boss"]
		prompt_misses += 1
		b["hp"] = mini(b["max_hp"], _threshold(b) + int(ceil(b["max_hp"] / 4.0)))
		prompt = {}


## The moment was met (the right button, or a tap on the big one on a touch screen).
func prompt_tap() -> void:
	if prompt.is_empty():
		return
	var b: Dictionary = prompt["boss"]
	prompt_hits += 1
	if prompt["stage"] + 1 < prompt["stages"]:
		_start_prompt(b, prompt["stage"] + 1)
		return
	prompt = {}
	_kill(b)


func _threshold(b: Dictionary) -> int:
	if not b.has("rule"):
		return 0
	return int(b["max_hp"] / 2) if b["rule"].get("mode", "") == "half" else 0


# ---------- Jack and Wang ----------

func _step_fighter(f: Fighter, inp: Dictionary, delta: float) -> void:
	f.t += delta
	f.since += delta
	f.rest = maxf(0.0, f.rest - delta)
	var x: float = inp.get("x", 0.0)
	var y: float = inp.get("y", 0.0)
	if float(room["swim_top"]) > 0.0 and f.state != "hurt":
		f.go("swim")
		if x != 0.0:
			f.facing = 1 if x > 0.0 else -1
		var v := Vector2(x, y).limit_length(1.0) * SWIM_SPEED
		f.swim_moving = v != Vector2.ZERO
		f.vel = Vector2.ZERO
		f.pos += v * delta
		# a position is his feet on land; in the water the sheet hangs from his waist
		f.pos.y = clampf(f.pos.y, float(room["swim_top"]) + 40.0 * scale, floor_y)
		f.pos.x = clampf(f.pos.x, 24.0, width() - 24.0)
		return
	var grounded := on_floor(f)
	if grounded:
		f.air_used = false
	if f.state == "swim":
		f.state = "jump"
	if f.state == "hurt":
		if f.t >= 0.35:
			f.go("idle")
	elif f.state == "attack":
		if grounded:
			f.vel.x = 0.0
		if inp.get("action", false):
			f.queued = true
		_strike(f)
		if f.t >= f.atk["time"]:
			f.since = 0.0
			var chain: Array = f.def["light"]
			if f.queued and grounded and f.combo > 0 and f.combo < chain.size():
				_attack(f, chain[f.combo])
				f.combo += 1
			else:
				f.go("idle" if grounded else "jump")
	else:
		var duck: bool = y > 0.0 and grounded
		f.vel.x = 0.0 if duck else x * float(f.def["speed"])
		if x != 0.0:
			f.facing = 1 if x > 0.0 else -1
		if grounded and inp.get("jump", false) and not duck:
			f.vel.y = -float(f.def["jump"])
			grounded = false
		var air: Dictionary = f.def["air"]
		if grounded and inp.get("action", false):
			var chain: Array = f.def["light"]
			var i: int = f.combo if (f.since < 0.4 and f.combo < chain.size()) else 0
			_attack(f, chain[i])
			f.combo = i + 1
		elif grounded and inp.get("alt", false):
			f.combo = 0
			_attack(f, f.def["heavy"])
		elif not grounded and not air.is_empty() and not f.air_used and (inp.get("action", false) or inp.get("alt", false)):
			f.air_used = true
			f.combo = 0
			_attack(f, air)
			f.vel.x = float(air["dash"]) * f.facing
		elif not grounded:
			f.go("jump")
		elif duck:
			f.go("duck")
		elif x != 0.0:
			f.go("run")
		else:
			f.go("idle")
	if not inp.get("jump_held", false) and f.vel.y < -240.0:
		f.vel.y = -240.0  # let go early for a short hop
	f.pos.x = clampf(f.pos.x + f.vel.x * delta, 24.0, width() - 24.0)
	_fall(f, delta)


func _attack(f: Fighter, a: Dictionary) -> void:
	f.atk = a
	f.state = "attack"
	f.t = 0.0
	f.hit_done = false
	f.queued = false
	f.miss = a.has("whiff") and rng.randf() < float(a["whiff"])
	f.lucky = f.miss and rng.randf() < float(a["luck"])


func _strike(f: Fighter) -> void:
	if f.hit_done or f.t < f.atk["from"] or f.t > f.atk["to"]:
		return
	# the nearest one in front of him and in reach
	var target := {}
	var near := 1e9
	for b in foes:
		var dx: float = (b["pos"].x - f.pos.x) * f.facing
		if alive(b) and dx >= -10.0 and dx <= float(f.atk["reach"]) * scale and absf(b["pos"].y - f.pos.y) <= 90.0 * scale and dx < near:
			near = dx
			target = b
	if target.is_empty():
		return
	f.hit_done = true
	var damage: int = f.atk["damage"]
	if f.miss:
		if f == hero:
			whiffs += 1
		if not f.lucky:
			return
		# the swing missed and something else about it did the job: an ordinary man goes straight down
		damage = int(ceil(damage * 1.5)) if target["boss"] else 999
		if f == hero:
			accidental += 1
	_hit(target, damage)


func _hit(b: Dictionary, damage: int) -> void:
	b["hp"] -= damage
	b["flash"] = 0.15
	if b["boss"] and not b.get("rule", {}).is_empty():
		# John: "injure the boss half way then special moment that prompts a button push reflex".
		if b["hp"] <= _threshold(b):
			b["hp"] = _threshold(b)
			if prompt.is_empty():
				_start_prompt(b)
		return
	if b["hp"] <= 0:
		_kill(b)
	elif not b["boss"]:
		b["state"] = "hurt"     # an ordinary man is stopped by a hit; the named ones are not
		b["t"] = 0.0


func _kill(b: Dictionary) -> void:
	if true:
		b["hp"] = 0 if _threshold(b) == 0 else b["hp"]
		b["state"] = "dying"
		b["t"] = 0.0
		if b["def"].has("finisher"):
			# However he was brought down, it is Jack who ends it.
			var jack: Fighter = hero if hero.kind == "jack" else partner
			if jack.state != "down":
				jack.facing = 1 if b["pos"].x >= jack.pos.x else -1
				_attack(jack, {"clip": b["def"]["finisher"], "time": 0.6, "from": 9.0, "to": 9.0, "reach": 0.0, "damage": 0})


func _fall(f: Fighter, delta: float) -> void:
	if on_floor(f) and f.vel.y >= 0.0:
		return
	var before := f.pos.y
	f.vel.y += GRAVITY * delta
	f.pos.y += f.vel.y * delta
	if f.vel.y > 0.0:
		# Ledges are landed on from above and jumped up through from below.
		var land := floor_y
		for l in room["ledges"]:
			if f.pos.x >= l[0] and f.pos.x <= l[0] + l[2] and before <= l[1] and f.pos.y >= l[1]:
				land = minf(land, l[1])
		if f.pos.y >= land:
			f.pos.y = land
			f.vel.y = 0.0


## What the one beside you does: keeps up, and when there is a fight, fights it his own way.
func _partner_input() -> Dictionary:
	var p := partner
	if p.state == "swim" or float(room["swim_top"]) > 0.0:
		var to := hero.pos + Vector2(-hero.facing * 60.0, 26.0) - p.pos
		return {"x": signf(to.x) if absf(to.x) > 16.0 else 0.0, "y": signf(to.y) if absf(to.y) > 12.0 else 0.0}
	# John: "I don't want the AI player to just follow you, I want him to attack the other enemies."
	# He takes a man of his own: whoever is up and is not the one the player is nearest to. Only when there is
	# one left do they share him.
	var yours := nearest_foe(hero.pos.x)
	var foe := {}
	for o in foes:
		if alive(o) and o != yours and (foe.is_empty() or absf(o["pos"].x - p.pos.x) < absf(foe["pos"].x - p.pos.x)):
			foe = o
	if foe.is_empty():
		foe = yours
	if not foe.is_empty() and foe["state"] != "wait":
		var dx: float = foe["pos"].x - p.pos.x
		var a: Dictionary = p.def["heavy"] if p.kind == "jack" else p.def["light"][0]
		if absf(dx) > float(a["reach"]) * scale * 0.8:
			return {"x": signf(dx)}
		if p.facing != int(signf(dx)) and dx != 0.0:
			return {"x": signf(dx)}
		if p.state == "attack":
			return {"action": p.kind == "wang" and p.combo < 3}
		if p.rest > 0.0:
			return {}
		p.rest = float(p.def["rest"]) + float(a["time"]) * 1.5
		return {"alt": true} if p.kind == "jack" else {"action": true}
	var tx: float = hero.pos.x - hero.facing * 70.0
	if absf(tx - p.pos.x) > 26.0:
		return {"x": signf(tx - p.pos.x)}
	return {}


## Egg and the fighters: they keep up behind, and in a fight each steps in and uses his own move now and then.
func _step_member(m: Dictionary, delta: float) -> void:
	m["t"] += delta
	m["cool"] = maxf(0.0, m["cool"] - delta)
	var slot: int = m["slot"]
	if room_i < m["from_i"] or room_i >= m["until_i"] or (m["group"] != "" and not freed.has(m["group"])):
		m["state"] = "away"     # not with the party yet, or not any more, or still locked in
		return
	if room["potion"] and m["id"] == "Egg_Shen":
		m["pos"] = Vector2(width() * 0.5, floor_y)
		m["facing"] = -flow()
		m["state"] = "potion"
		return
	if room["duel"] and m["id"] == "Egg_Shen":
		# He holds his spell against Lo Pan's from the near end of the room.
		m["pos"] = Vector2(width() * 0.5 - flow() * 300.0, floor_y)
		m["facing"] = flow()
		m["state"] = "cast"
		return
	if float(room["swim_top"]) > 0.0:
		var to: Vector2 = hero.pos + Vector2(-hero.facing * (110.0 + slot * 34.0), 20.0 + (slot % 3) * 26.0) - m["pos"]
		m["state"] = "swim"
		if to.length() > 14.0:
			m["pos"] += to.normalized() * SWIM_SPEED * delta
			m["facing"] = 1 if to.x >= 0.0 else -1
		m["pos"].y = clampf(m["pos"].y, float(room["swim_top"]) + 40.0 * scale, floor_y)
		m["pos"].x = clampf(m["pos"].x, 24.0, width() - 24.0)
		return
	m["pos"].y = floor_y
	if m["state"] == "special":
		if m["t"] >= 0.54:
			m["state"] = "idle"
		return
	var tx: float = hero.pos.x - hero.facing * (120.0 + slot * 34.0)
	var foe := nearest_foe(m["pos"].x)
	if m["fights"] and fighting() and not foe.is_empty():
		var side := 1.0 if slot % 2 == 0 else -1.0
		tx = foe["pos"].x + side * (70.0 + slot * 12.0)
		if absf(tx - m["pos"].x) < 22.0 and m["cool"] <= 0.0:
			m["facing"] = 1 if foe["pos"].x >= m["pos"].x else -1
			m["state"] = "special"
			m["t"] = 0.0
			m["cool"] = 4.5 + slot * 0.5
			_hit(foe, 1)
			return
	tx = clampf(tx, 30.0, width() - 30.0)
	if absf(tx - m["pos"].x) > 14.0:
		m["facing"] = 1 if tx > m["pos"].x else -1
		m["pos"].x += m["facing"] * 200.0 * delta
		if m["state"] != "run":
			m["state"] = "run"
			m["t"] = 0.0
	else:
		m["state"] = "idle"
		if not fighting():
			m["facing"] = hero.facing


# ---------- whoever is in the way ----------

## Only one ordinary man swings at a time; the rest hang back and wait their turn.
func _turn_free(b: Dictionary) -> bool:
	for o in foes:
		if o != b and not o["boss"] and o["state"] in ["windup", "strike", "recover"]:
			return false
	return true


func _step_foe(b: Dictionary, delta: float) -> void:
	b["t"] += delta
	b["flash"] = maxf(0.0, b["flash"] - delta)
	var d: Dictionary = b["def"]
	var dx: float = hero.pos.x - b["pos"].x
	var atk: Dictionary = d["attacks"][b["attack"] % d["attacks"].size()]
	match b["state"]:
		"wait":
			# They come alive once the hero has stepped into the room.
			# A named one lets his men go first, and comes on when they are down.
			var men := not waiting.is_empty()
			for o in foes:
				men = men or (not o["boss"] and alive(o))
			if (b["boss"] and men) or not crawl_done:
				pass
			elif absf(hero.pos.x - entry_x()) > 60.0 or room_t > 1.5:
				b["state"] = "walk"
				b["t"] = 0.0
		"walk":
			b["facing"] = 1 if dx >= 0.0 else -1
			var want: float = atk["reach"] - 20.0
			var mine: bool = b["boss"] or _turn_free(b)
			if not mine:
				want = 150.0 + b["slot"] % 3 * 45.0
			if absf(dx) > want:
				b["pos"].x = clampf(b["pos"].x + b["facing"] * d["speed"] * delta, 60.0, width() - 60.0)
			elif mine:
				b["state"] = "windup"
				b["t"] = 0.0
			elif absf(dx) < want - 30.0:
				b["pos"].x = clampf(b["pos"].x - b["facing"] * d["speed"] * 0.6 * delta, 60.0, width() - 60.0)
		"windup":
			if b["t"] >= WIND_UP:
				b["state"] = "strike"
				b["t"] = 0.0
				b["hit_done"] = false
		"strike":
			var reach: float = dx * b["facing"]
			var dodged: bool = atk.get("high", false) and hero.state == "duck"
			if not b["hit_done"] and reach > -8.0 and reach <= atk["reach"] and hero.pos.y > floor_y - 70.0 * scale and not dodged \
					and safe_t <= 0.0 and hero.state != "swim":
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
		"hurt":
			if b["t"] >= 0.3:
				b["state"] = "walk"
				b["t"] = 0.0
		"dying":
			if b["t"] >= (float(b["def"].get("dying", 1.2)) if b["boss"] else 0.8):
				b["state"] = "gone"
				if not waiting.is_empty():
					foes.append(_foe(data["foe_types"][waiting.pop_front()], false))


func _hurt(damage: int, from_dir: int) -> void:
	hp -= damage
	safe_t = HURT_SAFE
	hero.vel = Vector2(from_dir * 160.0, -260.0)
	hero.combo = 0
	if hp <= 0:
		hp = 0
		hero.go("down")
	else:
		hero.go("hurt")


# ---------- doors, lifts, ladders, ropes ----------

func _ways_out(inp: Dictionary) -> String:
	hint = ""
	var up: bool = inp.get("y", 0.0) < 0.0
	var x: float = inp.get("x", 0.0)
	var ex: Dictionary = room["exit"]
	var grounded := on_floor(hero) and hero.pos.y >= floor_y
	# The way back up, from the first room only.
	if room_i == 0 and room["entry"].has("x") and grounded and absf(hero.pos.x - entry_x()) < 30.0 and not hero.busy():
		hint = "↑  %s — back up" % room["entry"].get("label", "Way up")
		if up:
			return "back"
	if not clear() and not (room.get("pass", false) and boss.is_empty()):
		return ""
	for l in room.get("locks", []):
		if not freed.has(l["frees"]):
			# every lock in the room has to be opened before anyone leaves
			if grounded and absf(hero.pos.x - float(l["x"])) < 30.0 and not hero.busy():
				hint = "↑  %s" % l["label"]
				if up:
					freed[l["frees"]] = true
					say.append(l["say"])
					for m in party:
						if m["group"] == l["frees"]:
							m["pos"] = Vector2(float(l["x"]), floor_y)
			else:
				hint = "→  %s" % l["label"] if float(l["x"]) > hero.pos.x else "←  %s" % l["label"]
			return ""
	match ex["kind"]:
		"edge":
			var at_end: bool = hero.pos.x <= 26.0 if room["west"] else hero.pos.x >= width() - 26.0
			if at_end and x * flow() > 0.0:
				_leave()
		"swim_up":
			if hero.state == "swim" and hero.pos.y <= float(room["swim_top"]) + 40.0 * scale + 1.0 \
					and (not room.has("exit_x") or absf(hero.pos.x - float(room["exit_x"])) < 60.0):
				hint = "↑  %s" % ex.get("label", "Up")
				if up:
					_leave()
		_:
			if grounded and absf(hero.pos.x - exit_x()) < 30.0 and not hero.busy():
				hint = "↑  %s" % ex.get("label", "Door")
				if up:
					_leave()
	return ""


func _leave() -> void:
	var kind: String = room["exit"]["kind"]
	var dur: float = {"edge": 0.25, "door": 0.4, "lift": 0.6, "climb": 1.1, "swim_up": 0.35}[kind]
	trans = {"phase": "out", "kind": kind, "t": 0.0, "dur": dur, "going": room["exit"].get("going", "")}
	hint = ""
	for f in [hero, partner]:
		f.vel = Vector2.ZERO
		f.go("climb" if kind == "climb" else ("swim" if kind == "swim_up" else "idle"))
	if kind == "climb":
		partner.pos.x = hero.pos.x


func cut_next() -> void:
	if cut.is_empty():
		return
	cut.pop_front()
	if cut.is_empty():
		_after_cut()


func _after_cut() -> void:
	var to := keys.find(room.get("skip_to", ""))
	_enter_room(to if to >= 0 else room_i + 1)
	_come_in()


func _come_in() -> void:
	var kind: String = room["entry"]["kind"]
	trans = {"phase": "in", "kind": kind, "t": 0.0, "dur": 0.9 if kind == "rope" else 0.3}
	if kind == "rope":
		for f in [hero, partner]:
			f.go("climb")


func _step_trans(delta: float, inp: Dictionary = {}) -> String:
	trans["t"] += delta
	var done: bool = trans["t"] >= trans["dur"]
	match trans["phase"]:
		"out":
			if trans["kind"] == "climb":
				for f in [hero, partner]:
					f.pos.y -= 300.0 * delta
					f.t += delta
			if done:
				if room_i == keys.size() - 1:
					return "end"
				if trans["kind"] == "lift":
					var ex: Dictionary = room["exit"]
					trans = {"phase": "ride", "kind": "lift", "t": 0.0, "dur": _ride_time(ex), "going": trans["going"],
						"floods": ex.get("floods", false), "inside": ex.get("inside", [])}
					for f in [hero, partner]:
						f.go("idle")
				elif room.has("cut_out"):
					# The story is told in stills from here, and picks up in another room.
					cut = room["cut_out"].duplicate()
					trans = {}
				else:
					_enter_room(room_i + 1)
					_come_in()
		"ride":
			if trans.get("floods", false) and trans["t"] >= trans["dur"] * 0.5:
				# John: "while the elevator is flooding you should have to stay above to get air".
				var up: bool = inp.get("y", 0.0) < 0.0 or inp.get("jump_held", false)
				trans["up"] = up
				if not up:
					air -= delta / float(extra["flood_seconds"])
					if air <= 0.0:
						drowned += 1
						air = 1.0
						trans["t"] = trans["dur"] * 0.5
						return ""
			hero.pos = Vector2(330.0, floor_y)
			partner.pos = Vector2(440.0, floor_y)
			if trans.get("floods", false) and trans["t"] >= trans["dur"] * 0.5:
				# up at the air gap while he holds up; he sinks when he lets go
				partner.pos.y -= 170.0
				if trans.get("up", false):
					hero.pos.y -= 170.0
			hero.facing = 1
			partner.facing = -1
			if done:
				if not trans.get("start", false):
					_enter_room(room_i + 1)
				_come_in()
		"in":
			if trans["kind"] == "rope":
				var k := clampf(trans["t"] / trans["dur"], 0.0, 1.0)
				hero.pos.y = lerpf(-30.0, floor_y, k)
				partner.pos.y = lerpf(-30.0, floor_y, clampf(k * 1.25 - 0.25, 0.0, 1.0))
				hero.t += delta
				partner.t += delta
			if done:
				trans = {}
				var wet := float(room["swim_top"]) > 0.0
				for f in [hero, partner]:
					f.pos.y = floor_y
					f.go("swim" if wet else "idle")
	return ""
