extends Node2D
## The underground on screen: one painted room, the two heroes, the party, whoever holds the room, and the bars.
## The rules are in UnderLogic. Nothing here is drawn by the program except the lift's floor counter, the water
## that comes up in the first lift, and the fade between rooms: stand-ins until that art arrives.

const ORIGIN := Vector2(96, 14)   # a 768 x 512 room centred on the 960 x 540 screen

var logic: UnderLogic
var stage: Node2D
var art: Sprite2D
var shown_room := ""
var actors := {}                 # "jack" and "wang"
var members: Array = []
var extras: Array = []            # people, and the duel's figures
var boss_sprite: Sprite2D
var swim_ms: Array = []
var duel: Dictionary = {}
var clock := 0.0
var title: Label
var hearts: Label
var hint: Label
var boss_name: Label
var boss_back: ColorRect
var boss_bar: ColorRect
var black: ColorRect
var water: ColorRect
var lift_text: Label


func _ready() -> void:
	logic = Game.under
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(960, 540)
	add_child(bg)
	stage = Node2D.new()
	stage.position = ORIGIN
	add_child(stage)
	art = Sprite2D.new()
	art.centered = false
	art.region_enabled = true
	stage.add_child(art)
	for f in (load("res://swim/swim.json") as JSON).data["frames"]:
		swim_ms.append(f["ms"])
	for m in logic.party:
		members.append(_sheet_sprite(3))
	boss_sprite = _sheet_sprite(4)
	actors[logic.partner.kind] = _actor(logic.partner, 5)
	actors[logic.hero.kind] = _actor(logic.hero, 5)

	var ui := CanvasLayer.new()
	add_child(ui)
	black = ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(960, 540)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	water = ColorRect.new()
	water.color = Color(0.1, 0.35, 0.45, 0.6)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(water)
	lift_text = _label(ui, Vector2(0, 220), 44)
	lift_text.size = Vector2(960, 80)
	lift_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title = _label(ui, Vector2(16, 12), 18)
	hint = _label(ui, Vector2(0, 40), 18)
	hint.size = Vector2(960, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hearts = _label(ui, Vector2(16, 506), 18)
	boss_name = _label(ui, Vector2(620, 500), 16)
	boss_back = ColorRect.new()
	boss_back.color = Color(0, 0, 0, 0.7)
	boss_back.position = Vector2(618, 522)
	boss_back.size = Vector2(324, 10)
	ui.add_child(boss_back)
	boss_bar = ColorRect.new()
	boss_bar.color = Color("c20f16")
	boss_bar.position = Vector2(620, 524)
	ui.add_child(boss_bar)
	ui.add_child(TouchControls.new())
	_sync(0.0)


func _label(parent: Node, at: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _sheet_sprite(z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.region_enabled = true
	s.z_index = z
	s.scale = Vector2(logic.scale, logic.scale)
	stage.add_child(s)
	return s


## Jack is an animated sheet plus his swim sheet; everyone from the allies pack is one 20-column sheet.
func _actor(f: UnderLogic.Fighter, z: int) -> Dictionary:
	var a := {"anim": null, "swim": null, "spr": null, "swim_t": 0.0}
	if f.def["sheet"] == "":
		var an := AnimatedSprite2D.new()
		an.sprite_frames = load("res://lantern/side.tres")
		an.offset = Vector2(0, 64 - 120)
		an.z_index = z
		an.scale = Vector2(logic.scale, logic.scale)
		stage.add_child(an)
		a["anim"] = an
		var sw := _sheet_sprite(z)
		sw.texture = load("res://swim/Jack_Swim.png")
		a["swim"] = sw
	else:
		var s := _sheet_sprite(z)
		s.texture = load("res://" + f.def["sheet"])
		a["spr"] = s
	return a


func _physics_process(delta: float) -> void:
	var r := logic.step(delta, Game.read_input())
	if r != "":
		Game.leave_under(r)
		return
	_sync(delta)


## Which column of an allies-pack sheet shows this state.
func _column(state: String, t: float, clip := "", time := 1.0, moving := true) -> int:
	match state:
		"run":
			return 1 + int(t * 9.5) % 4
		"duck":
			return 8
		"jump", "climb":
			return 9
		"hurt":
			return 13
		"down":
			return 14
		"swim":
			return 15 + (int(t * 6.0) % 5 if moving else 0)
		"special":
			return 10 + mini(2, int(t / 0.18))
		"attack":
			if clip == "punch":
				return 6
			if clip == "kick":
				return 7
			return 10 + mini(2, int(t / time * 3.0))
	return 0


func _place_sheet(s: Sprite2D, col: int, facing: int, pos: Vector2, swimming: bool) -> void:
	s.region_rect = Rect2(col * 128, 0 if facing > 0 else 128, 128, 128)
	# feet at (64, 120) on land; the swim cells hang from (64, 64)
	s.offset = Vector2.ZERO if swimming else Vector2(0, 64 - 120)
	s.position = pos + (Vector2(0, -40 * logic.scale) if swimming else Vector2.ZERO)


func _draw_fighter(a: Dictionary, f: UnderLogic.Fighter, delta: float, blink: bool) -> void:
	var swimming := f.state == "swim"
	if a["spr"] != null:
		var clip: String = f.atk.get("clip", "")
		_place_sheet(a["spr"], _column(f.state, f.t, clip, f.atk.get("time", 1.0), f.swim_moving), f.facing, f.pos, swimming)
		a["spr"].visible = not blink
		return
	var an: AnimatedSprite2D = a["anim"]
	var sw: Sprite2D = a["swim"]
	sw.visible = swimming
	an.visible = not swimming and not blink
	if swimming:
		if f.swim_moving:
			a["swim_t"] += delta * 1000.0
		var total := 0.0
		for ms in swim_ms:
			total += ms
		var t := fmod(a["swim_t"], total)
		var frame := 0
		for i in swim_ms.size():
			if t < swim_ms[i]:
				frame = i
				break
			t -= swim_ms[i]
		sw.region_rect = Rect2(frame * 128, 0 if f.facing > 0 else 128, 128, 128)
		sw.offset = Vector2.ZERO
		sw.position = f.pos + Vector2(0, -40 * logic.scale)
		return
	an.position = f.pos
	an.flip_h = f.facing < 0
	var name: String = f.state
	if name == "attack":
		name = f.atk.get("clip", "punch")
	name = {"down": "fall"}.get(name, name)
	if not an.sprite_frames.has_animation(name):
		name = "idle"
	if an.animation != name or (f.state == "attack" and f.t < delta * 1.5):
		an.play(name)
		an.frame = 0
	elif not an.is_playing() and an.sprite_frames.get_animation_loop(name):
		an.play(name)


func _new_room() -> void:
	shown_room = logic.room["key"]
	art.texture = load("res://" + logic.room["art"])
	art.region_rect = Rect2(logic.room["x"], 0, 768, 512)
	for e in extras:
		e.queue_free()
	extras = []
	duel = {}
	for p in logic.people:
		var s := _sheet_sprite(2)
		s.texture = load("res://cast/%s_%s.png" % [p["id"], "right" if int(p["facing"]) > 0 else "left"])
		s.region_rect = Rect2(0, 0, 128, 128)
		s.offset = Vector2(0, 64 - 120)
		s.position = Vector2(p["x"], logic.floor_y)
		extras.append(s)
	if logic.room["duel"]:
		# Egg's beam and knight against Lo Pan's, as the allies pack lays the exchange out.
		var fl := logic.flow()
		for side in ["violet", "green"]:
			var k := _sheet_sprite(1)
			k.texture = load("res://allies/Duel/%s_knight.png" % side)
			k.offset = Vector2(0, 64 - 120)
			var b := Sprite2D.new()
			b.texture = load("res://allies/Duel/%s_beam.png" % side)
			b.centered = false
			b.offset = Vector2(0, -16)
			b.z_index = 1
			stage.add_child(b)
			extras.append(k)
			extras.append(b)
			duel[side] = {"knight": k, "beam": b}
		var lp := _sheet_sprite(2)
		lp.texture = load("res://allies/Duel/lo_pan_cast.png")
		lp.region_rect = Rect2(0 if fl < 0 else 128, 0, 128, 128)   # he faces back along the room, at Egg
		lp.offset = Vector2(0, 64 - 120)
		lp.position = Vector2(384.0 + fl * 300.0, logic.floor_y)
		extras.append(lp)
		duel["lo_pan"] = lp


func _sync(delta: float) -> void:
	clock += delta
	if shown_room != logic.room["key"]:
		_new_room()
	_draw_fighter(actors[logic.hero.kind], logic.hero, delta, logic.safe_t > 0.0 and int(logic.safe_t * 20.0) % 2 == 1)
	_draw_fighter(actors[logic.partner.kind], logic.partner, delta, false)
	for i in members.size():
		var m: Dictionary = logic.party[i]
		var s: Sprite2D = members[i]
		if m["state"] == "cast":
			s.texture = load("res://allies/Egg_Shen/side_extended.png")
			_place_sheet(s, [22, 23, 24, 23][int(clock * 8.0) % 4], m["facing"], m["pos"], false)
		else:
			s.texture = load("res://allies/%s/side.png" % m["id"])
			_place_sheet(s, _column(m["state"], m["t"]), m["facing"], m["pos"], m["state"] == "swim")
	if not duel.is_empty():
		var fl := logic.flow()
		var beat := int(clock / 0.4) % 4     # violet winds up, thrusts; green winds up, thrusts
		var cols := {"violet": [1, 2, 0, 3][beat], "green": [0, 3, 1, 2][beat]}
		var hands := {"violet": Vector2(384.0 - fl * 300.0 + fl * 38.0 * logic.scale, logic.floor_y - 60.0 * logic.scale),
			"green": Vector2(384.0 + fl * 300.0 - fl * 30.0 * logic.scale, logic.floor_y - 70.0 * logic.scale)}
		for side in ["violet", "green"]:
			var dir: int = fl if side == "violet" else -fl
			var k: Sprite2D = duel[side]["knight"]
			k.region_rect = Rect2(cols[side] * 128, 0 if dir > 0 else 128, 128, 128)
			k.position = Vector2(384.0 - dir * 56.0, logic.floor_y)
			var b: Sprite2D = duel[side]["beam"]
			var to: Vector2 = k.position + Vector2(0, -60.0 * logic.scale) - hands[side]
			b.position = hands[side]
			b.rotation = to.angle()
			b.scale = Vector2(to.length() / 192.0, 1.0)

	var b: Dictionary = logic.boss
	boss_sprite.visible = not b.is_empty() and b["state"] != "gone"
	if boss_sprite.visible:
		var d: Dictionary = b["def"]
		var side := "right" if b["facing"] > 0 else "left"
		var fading: bool = b["state"] == "dying" and not d.has("defeat_strip")
		boss_sprite.modulate = Color(3, 3, 3) if b["flash"] > 0.0 else Color(1, 1, 1, clampf(1.6 - b["t"], 0.0, 1.0) if fading else 1.0)
		var atk: Dictionary = d["attacks"][b["attack"] % d["attacks"].size()]
		var strip_name := ""
		var frame := 0
		if b["state"] == "windup":
			strip_name = atk["strip"]
			frame = 0 if b["t"] < UnderLogic.WIND_UP * 0.5 else 1
		elif b["state"] == "strike":
			strip_name = atk["strip"]
			frame = 2 if b["t"] < UnderLogic.STRIKE * 0.5 else 3
		elif b["state"] == "dying" and d.has("defeat_strip"):
			strip_name = d["defeat_strip"]
			frame = mini(3, int(b["t"] / 0.3))
		if strip_name != "":
			# attack strips: four 192 x 128 cells, feet at (96, 120)
			boss_sprite.texture = load("res://cast/attacks/%s_%s.png" % [strip_name, side])
			boss_sprite.region_rect = Rect2(frame * 192, 0, 192, 128)
		else:
			# side sheets: idle, four walk frames, action, front, back, signature
			boss_sprite.texture = load("res://cast/%s_%s.png" % [d["id"], side])
			boss_sprite.region_rect = Rect2((1 + int(b["t"] * 8.0) % 4 if b["state"] == "walk" else 0) * 128, 0, 128, 128)
		boss_sprite.offset = Vector2(0, 64 - 120)
		boss_sprite.position = b["pos"]

	# Between rooms, and inside a lift.
	var riding: bool = logic.in_transition() and logic.trans["phase"] == "ride"
	black.color.a = logic.fade()
	lift_text.visible = riding
	water.visible = riding and logic.trans.get("floods", false)
	if riding:
		var k: float = clampf(logic.trans["t"] / logic.trans["dur"], 0.0, 1.0)
		var down: bool = logic.trans.get("going", "down") == "down"
		lift_text.text = "%s  %d" % ["▼" if down else "▲", 1 + int((k if down else 1.0 - k) * 6.99)]
		var rise := clampf(k * 2.0 - 0.8, 0.0, 1.0) * 540.0   # script: the car stalls between 3 and 4, then the water comes
		water.position = Vector2(0, 540.0 - rise)
		water.size = Vector2(960, rise)

	title.text = "%s  %s" % [logic.room["key"], logic.room["title"]]
	hint.text = "" if logic.in_transition() else logic.hint
	var luck := ""
	if logic.hero.kind == "jack" and logic.whiffs > 0:
		luck = "     missed %d, %d by accident" % [logic.whiffs, logic.accidental]
	luck += "     C: play %s" % String(logic.partner.def["name"]).split(" ")[0]
	hearts.text = "%s  %s%s%s" % [String(logic.hero.def["name"]).to_upper().split(" ")[0], "■".repeat(logic.hp), "□".repeat(logic.max_hp - logic.hp), luck]
	var fight: bool = not b.is_empty() and b["state"] != "wait" and b["state"] != "gone"
	boss_name.visible = fight
	boss_back.visible = fight
	boss_bar.visible = fight
	if fight:
		boss_name.text = b["def"]["name"]
		boss_bar.size = Vector2(320.0 * maxf(0.0, b["hp"]) / b["max_hp"], 6)
