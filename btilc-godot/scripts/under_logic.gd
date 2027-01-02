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
	# A third fighter, where the data names one: a quick punch, and a strong attack that reaches across the room.
	"third": {"name": "Third", "speed": 200.0, "jump": 700.0, "hp": 8,
		"light": [{"clip": "punch", "time": 0.3, "from": 0.08, "to": 0.2, "reach": 46.0, "damage": 1}],
		"heavy": {"clip": "special", "time": 0.6, "from": 0.25, "to": 0.45, "reach": 260.0, "damage": 3},
		"air": {}, "rest": 1.2},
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
		if state == "away":
			return
		if state != s:
			state = s
			t = 0.0

	func busy() -> bool:
		return state in ["attack", "hurt", "down", "climb", "away"]

	func up() -> bool:
		return not state in ["down", "away"]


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
var stars: Array = []         # everyone who can be played here, in swap order
var revive_t := 0.0
var revived := 0
var jumps := 0                # times control went to another fighter because yours went down
var pending: Array = []       # reflex moments this room opens with
var flags := {}               # what the moments met so far have set
var sent := {}                # fighters a moment has sent off: kind -> the room they are back in
var timeouts := 0
var more: Dictionary = {}     # extra rules handed in by whoever opened this (the tests)



## Rules to try out without putting them in the data file (the screenshot scripts use it).
static var try_out: Dictionary = {}
## plain: the rooms as first built, without what data/under_extra.json adds (the tests of the moves use it).
static func open(chapter_name: String, difficulty := "med", hero_kind := "jack", plain := false, more := {}) -> UnderLogic:
	var u := UnderLogic.new()
	u.more = more if not more.is_empty() else try_out
	u.plain = plain
	u.setup((load("res://data/underworld.json") as JSON).data, chapter_name, difficulty, hero_kind)
	return u


func setup(all: Dictionary, chapter_name: String, difficulty: String, hero_kind: String) -> void:
	data = all
	extra = (load("res://data/under_extra.json") as JSON).data
	if plain:
		extra = {"air_seconds": 1e9, "flood_seconds": 1e9, "prompt_window": 0.75, "rooms": {}, "random_from": [], "bosses": {}, "party": {}, "chapters": {}}
	else:
		extra = extra.duplicate(true)
	for k in more:
		if extra.get(k) is Dictionary and more[k] is Dictionary:
			for k2 in more[k]:
				if extra[k].get(k2) is Dictionary and more[k][k2] is Dictionary:
					extra[k][k2].merge(more[k][k2], true)
				else:
					extra[k][k2] = more[k][k2]
		else:
			extra[k] = more[k]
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
	stars = [hero, partner] if hero.kind == "jack" else [partner, hero]
	for sd in extra.get("stars", {}).get(chapter_name, []):
		var third := Fighter.new()
		third.kind = "third"
		third.def = HEROES["third"].duplicate()
		third.def["name"] = sd.get("name", "Third")
		third.def["member"] = sd.get("member", "")
		stars.append(third)
		break                   # one more is as many as there are buttons and sheets for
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
	if stars.size() > 2:
		var drawn := false
		for m in party:
			drawn = drawn or m["id"] == stars[2].def["member"]
		if not drawn:
			# nobody in the party is named as him: he is drawn as a labelled stand-in
			stars[2].def["member"] = stars[2].def["name"]
			party.append({"id": stars[2].def["name"], "art": {"id": stars[2].def["name"], "kind": "standin", "name": stars[2].def["name"]}, "fights": false,
				"from_i": 0, "until_i": 9999, "group": "", "pos": Vector2.ZERO, "facing": 1, "state": "idle", "t": 0.0, "cool": 1.0, "slot": party.size()})
	_enter_room(0)
	if chapter.has("arrive"):
		trans = {"phase": "ride", "kind": "lift", "t": 0.0, "dur": RIDE, "going": chapter["arrive"].get("going", "down"),
			"floods": chapter["arrive"].get("floods", false), "start": true}
	else:
		_come_in()


func _full(kind: String) -> int:
	return int(ceil(HEROES[kind]["hp"] * LEVELS[level][2]))


## Change who you are playing, on the spot, round everyone who can be played and is on his feet.
func swap() -> void:
	var n := _next_star()
	if n == null or in_transition() or hero.busy() or n.busy() or room.has("hide"):
		return
	_take(n)
	partner.rest = 0.4


func _next_star() -> Fighter:
	var at := stars.find(hero)
	for i in range(1, stars.size()):
		var f: Fighter = stars[(at + i) % stars.size()]
		if f.up():
			return f
	return null


func _take(f: Fighter) -> void:
	hps[hero.kind] = hp
	var was := hero
	hero = f
	max_hp = _full(hero.kind)
	hp = hps[hero.kind]
	var n := _next_star()
	partner = n if n != null else was


func _between(r: Array) -> bool:
	return r.size() == 2 and room_i >= keys.find(r[0]) and room_i < keys.find(r[1])


## Is this fighter somewhere else for this room?
func _absent(f: Fighter) -> bool:
	if sent.has(f.kind) and room_i < int(sent[f.kind]):
		return true
	return _between(extra.get("absent", {}).get(chapter_id, {}).get(f.kind, []))


## Rooms taken without the rest of the party.
func _solo() -> bool:
	return _between(extra.get("solo", {}).get(chapter_id, []))


## A boost from a set room on: the fighters it covers jump higher and hit harder.
func boosted(f: Fighter) -> bool:
	var b: Dictionary = extra.get("boost", {}).get(chapter_id, {})
	return not b.is_empty() and room_i >= keys.find(b["from"]) and keys.find(b["from"]) >= 0 and not f.kind in b.get("not", [])


func _boost(what: String, otherwise: float) -> float:
	return float(extra["boost"][chapter_id].get(what, otherwise))


## A fighter lying near enough to be helped up, if there is one.
func fallen_near() -> Fighter:
	for f in stars:
		if f != hero and f.state == "down" and absf(f.pos.x - hero.pos.x) < 50.0:
			return f
	return null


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
	var back := 0
	for f in stars:
		f.pos = Vector2(entry_x(), floor_y)
		f.vel = Vector2.ZERO
		f.facing = flow()
		if f.state == "down":
			hps[f.kind] = maxi(hps[f.kind], int(ceil(_full(f.kind) / 2.0)))   # carried to the next room, half mended
		f.state = "idle" if on_land else "swim"
		f.t = 0.0
		f.atk = {}
		f.combo = 0
		if _absent(f) or (room.has("hide") and f != hero and not _absent(hero)):
			f.state = "away"        # in a room to hide in, the others hide on their own
	if hero.state == "away":
		for f in stars:
			if f.up():
				_take(f)
				break
	if not partner.up() and _next_star() != null:
		partner = _next_star()
	for f in stars:
		if f != hero and f.up():
			back += 1
			f.pos.x = clampf(entry_x() - flow() * 46.0 * back, 30.0, width() - 30.0)
	revive_t = 0.0
	pending = room.get("prompt_in", []).duplicate() if not defeated.has(room["key"] + "/moments") else []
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
		for fl in room.get("fewer_if", {}):
			if flags.has(fl):
				for n in int(room["fewer_if"][fl]):
					waiting.pop_back()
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
		var other := _next_star()
		if stars.size() > 2 and other != null and hero.t >= 0.6:
			# With three to play, going down hands control to the next one standing.
			jumps += 1
			_take(other)
		elif hero.t >= 1.6:
			# Nobody left: back where this room is come into, and whoever holds it starts over.
			for k in HEROES:
				hps[k] = _full(k)
			for f in stars:
				if f.state == "down":
					f.state = "idle"
			hp = _full(hero.kind)
			_enter_room(room_i)
			return ""
		else:
			return ""
	if not pending.is_empty() and prompt.is_empty():
		_start_moment(pending.pop_front())
		return ""
	if room.has("timed") and room_t >= float(room["timed"]):
		timeouts += 1
		_enter_room(room_i)
		_come_in()
		return ""
	if room.has("hide") and looking() and not hidden():
		seen += 1
		_enter_room(room_i)
		_come_in()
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
	_hurdles()
	var helping := false
	for f in stars:
		if f == hero or f.state == "away":
			continue
		if f.state == "down":
			_fall(f, delta)
			# Stand over him and hold down for two seconds: he is back up at half health.
			if fallen_near() == f and inp.get("y", 0.0) > 0.0 and not helping:
				helping = true
				revive_t += delta
				if revive_t >= 2.0:
					hps[f.kind] = int(ceil(_full(f.kind) / 2.0))
					f.go("idle")
					revived += 1
					revive_t = 0.0
					if not partner.up():
						partner = f
			continue
		_step_fighter(f, _partner_input(f) if crawl_done else {}, delta)
	if not helping:
		revive_t = 0.0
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
			_snd("knock")
			punch_t = 0.25
			air -= 0.04
		elif d < 34.0:
			h["up"] = false
			tangled = 0.8
			air -= 0.08


# ---------- under the walkway ----------

## Are the guards looking down just now? And are they about to?
func _watch() -> Dictionary:
	return room["crawl"] if room.has("crawl") else room.get("hide", {})


## In a room where he has to hide: is he tucked into one of the gaps?
func hidden() -> bool:
	for g in room["hide"]["gaps"]:
		if absf(hero.pos.x - float(g)) <= 26.0 and on_floor(hero):
			return true
	return false


## Things lying across the floor: not to be walked through, only jumped.
func _hurdles() -> void:
	for hx in room.get("hurdles", []):
		var x := float(hx)
		if hero.pos.y > floor_y - 46.0 and absf(hero.pos.x - x) < 18.0:
			hero.pos.x = x - 18.0 if hero.pos.x < x else x + 18.0
			hero.vel.x = 0.0


func looking() -> bool:
	var c: Dictionary = _watch()
	if c.is_empty():
		return false
	return fmod(room_t, float(c["every"])) >= float(c["every"]) - float(c["look"])


func about_to_look() -> bool:
	var c: Dictionary = _watch()
	if c.is_empty():
		return false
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


## A reflex moment that is not the end of a boss. data: "moments": {id: {as, must, hit: {...}, miss: {...}}}, where
## hit and miss may each carry: flag (remembered; rooms can thin out on it with fewer_if), say, away + until
## (a fighter who leaves until that room).
func _start_moment(id: String) -> void:
	var d: Dictionary = extra.get("moments", {}).get(id, {})
	if d.has("as"):
		for f in stars:
			if f.kind == d["as"] and f.up() and f != hero:
				_take(f)
	prompt = {"key": PROMPT_KEYS[rng.randi_range(0, 2)], "t": 0.0, "window": float(extra["prompt_window"]), "boss": {}, "on": id, "stage": 0, "stages": 1}


func _moment_over(met: bool) -> void:
	var id: String = prompt["on"]
	var d: Dictionary = extra.get("moments", {}).get(id, {})
	prompt = {}
	if not met and d.get("must", false):
		pending.push_front(id)          # this one has to be met: it comes again
		return
	var r: Dictionary = d.get("hit" if met else "miss", {})
	if r.has("flag"):
		flags[r["flag"]] = true
	if r.has("say"):
		say.append(r["say"])
	if r.has("away"):
		sent[r["away"]] = keys.find(r.get("until", "")) if keys.has(r.get("until", "")) else 9999
		for f in stars:
			if f.kind == r["away"]:
				if hero == f and _next_star() != null:
					_take(_next_star())
				if hero != f:
					f.state = "away"
					if partner == f and _next_star() != null:
						partner = _next_star()
	if pending.is_empty():
		defeated[room["key"] + "/moments"] = true


func _step_prompt(delta: float, inp: Dictionary) -> void:
	prompt["t"] += delta
	var right: bool = inp.get(prompt["key"], false)
	var wrong := false
	for k in PROMPT_KEYS:
		wrong = wrong or (k != prompt["key"] and inp.get(k, false))
	if right:
		prompt_tap()
	elif wrong or prompt["t"] >= prompt["window"]:
		prompt_misses += 1
		_snd("prompt_miss")
		if prompt.has("on"):
			_moment_over(false)
			return
		# Missed: he gets a quarter of his health back and the fight goes on.
		var b: Dictionary = prompt["boss"]
		b["hp"] = mini(b["max_hp"], _threshold(b) + int(ceil(b["max_hp"] / 4.0)))
		prompt = {}


## The moment was met (the right button, or a tap on the big one on a touch screen).
func prompt_tap() -> void:
	if prompt.is_empty():
		return
	var b: Dictionary = prompt["boss"]
	prompt_hits += 1
	_snd("prompt_ok")
	if prompt.has("on"):
		_moment_over(true)
		return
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
			f.vel.y = -float(f.def["jump"]) * (_boost("jump", 1.22) if boosted(f) else 1.0)
			if f == hero:
				_snd("jump")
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


## What an enemy's weapon sounds like when it lands, going by the name of its attack strip.
static func weapon_sound(strip: String) -> String:
	for w in ["knife", "knives", "sword", "piercer", "rake", "hatchet"]:
		if w in strip:
			return "blade"
	for w in ["bamboo", "nightstick", "staff"]:
		if w in strip:
			return "wood"
	return ""


var sounds: Array = []         # what should be heard this tick; whoever shows this plays them and empties it

func _snd(n: String) -> void:
	if sounds.size() < 16:
		sounds.append(n)


func _attack(f: Fighter, a: Dictionary) -> void:
	_snd("kick" if "kick" in String(a.get("clip", "")) else ("swing_big" if a == f.def["heavy"] else "swing"))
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
	if boosted(f):
		damage = int(ceil(damage * _boost("hit", 1.5)))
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
	_snd("hit_big" if damage >= 2 else "hit")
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
	_snd("boss_down" if b["boss"] else "down")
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
func _partner_input(p: Fighter) -> Dictionary:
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
		var a: Dictionary = p.def["heavy"] if p.kind != "wang" else p.def["light"][0]
		if absf(dx) > float(a["reach"]) * scale * 0.8:
			return {"x": signf(dx)}
		if p.facing != int(signf(dx)) and dx != 0.0:
			return {"x": signf(dx)}
		if p.state == "attack":
			return {"action": p.kind == "wang" and p.combo < 3}
		if p.rest > 0.0:
			return {}
		p.rest = float(p.def["rest"]) + float(a["time"]) * 1.5
		return {"alt": true} if p.kind != "wang" else {"action": true}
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
	if room.has("hide"):
		m["state"] = "away"
		return
	m["edge"] = m["fights"] and fighting() and extra.get("edge", {}).get(chapter_id, false) and not _solo()
	if stars.size() > 2 and m["id"] == stars[2].def["member"]:
		# He is one of the three to play: this is only what is drawn of him.
		var e: Fighter = stars[2]
		m["pos"] = e.pos
		m["facing"] = e.facing
		m["state"] = {"away": "away", "run": "run", "swim": "swim", "attack": "special", "down": "down", "hurt": "hurt"}.get(e.state, "idle")
		m["t"] = e.t
		return
	if m["fights"] and _solo():
		m["state"] = "away"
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
	if m["fights"] and fighting() and extra.get("edge", {}).get(chapter_id, false):
		# Edge battles: each of the rest has a man of his own at the side of the room. It is for show; the room
		# is won by the ones you play.
		m["edge"] = true
		var ex: float = 46.0 + (slot / 2) * 64.0 if slot % 2 == 0 else width() - 46.0 - (slot / 2) * 64.0
		if absf(ex - m["pos"].x) > 10.0:
			m["facing"] = 1 if ex > m["pos"].x else -1
			m["pos"].x += m["facing"] * 220.0 * delta
			m["state"] = "run"
		else:
			m["facing"] = 1 if slot % 2 == 1 else -1
			if m["cool"] <= 0.0:
				m["state"] = "special"
				m["t"] = 0.0
				m["cool"] = 1.1 + slot * 0.13
				_snd("swing" if slot % 2 == 0 else "ally_hit")     # the edge battles: a swing, or one landing
			elif m["state"] != "special":
				m["state"] = "idle"
		return
	if m["fights"] and fighting() and not foe.is_empty():
		var side := 1.0 if slot % 2 == 0 else -1.0
		tx = foe["pos"].x + side * (70.0 + slot * 12.0)
		if absf(tx - m["pos"].x) < 22.0 and m["cool"] <= 0.0:
			m["facing"] = 1 if foe["pos"].x >= m["pos"].x else -1
			m["state"] = "special"
			m["t"] = 0.0
			m["cool"] = 4.5 + slot * 0.5
			_snd("swing")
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
	# With three to play, most come for whoever you are playing and every third goes for one of the others.
	var tgt: Fighter = hero
	if stars.size() > 2 and not b["boss"] and foes.find(b) % 3 == 2:
		for f in stars:
			if f != hero and f.up():
				tgt = f
				break
	var dx: float = tgt.pos.x - b["pos"].x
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
				_snd("foe_swing")
				b["t"] = 0.0
				b["hit_done"] = false
		"strike":
			var reach: float = dx * b["facing"]
			var dodged: bool = atk.get("high", false) and tgt.state == "duck"
			if not b["hit_done"] and reach > -8.0 and reach <= atk["reach"] and tgt.pos.y > floor_y - 70.0 * scale and not dodged \
					and (safe_t <= 0.0 or tgt != hero) and tgt.state != "swim":
				b["hit_done"] = true
				var dmg := int(ceil(atk["damage"] * LEVELS[level][1]))
				var with: String = weapon_sound(String(atk.get("strip", "")))
				if with != "":
					_snd(with)
				if tgt == hero:
					_hurt(dmg, b["facing"])
				else:
					_snd("hurt")
					# one of the others takes it, and can go down
					hps[tgt.kind] -= dmg
					tgt.vel = Vector2(b["facing"] * 160.0, -260.0)
					tgt.go("hurt")
					if hps[tgt.kind] <= 0:
						hps[tgt.kind] = 0
						tgt.go("down")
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
	_snd("hurt")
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
	for f in stars:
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
		for f in stars:
			f.go("climb")


func _step_trans(delta: float, inp: Dictionary = {}) -> String:
	trans["t"] += delta
	var done: bool = trans["t"] >= trans["dur"]
	match trans["phase"]:
		"out":
			if trans["kind"] == "climb":
				for f in stars:
					f.pos.y -= 300.0 * delta
					f.t += delta
			if done:
				if room_i == keys.size() - 1:
					return "end"
				if trans["kind"] == "lift":
					var ex: Dictionary = room["exit"]
					trans = {"phase": "ride", "kind": "lift", "t": 0.0, "dur": _ride_time(ex), "going": trans["going"],
						"floods": ex.get("floods", false), "inside": ex.get("inside", [])}
					for f in stars:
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
			for f in stars:
				f.pos = Vector2(385.0, floor_y)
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
				for f in stars:
					f.pos.y = lerpf(-30.0, floor_y, clampf(k * 1.25 - 0.25, 0.0, 1.0))
					f.t += delta
				hero.pos.y = lerpf(-30.0, floor_y, k)
			if done:
				trans = {}
				var wet := float(room["swim_top"]) > 0.0
				for f in stars:
					f.pos.y = floor_y
					f.go("swim" if wet else "idle")
	return ""
