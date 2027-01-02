extends Node2D
## The underground on screen: one painted room, the two heroes, the party, whoever holds the room, and the bars.
## The rules are in UnderLogic. Nothing here is drawn by the program except the lift's floor counter, the water
## that comes up in the first lift, and the fade between rooms: stand-ins until that art arrives.

const ORIGIN := Vector2(96, 14)   # a 768 x 512 room centred on the 960 x 540 screen
## Where each hero's pictures are. Jack's everyday moves are his first sheet; everything else is the Round 2 pack.
const ART := {
	"jack": {"dir": "res://round2/Heroes/Jack_Additions/", "swim": "res://swim/Jack_Swim.png", "slide": 9},
	"wang": {"dir": "res://round2/Heroes/Wang_Fedora/", "swim": "res://round2/Heroes/Wang_Fedora/swim.png", "slide": 15},
}

var logic: UnderLogic
var stage: Node2D
var art: Sprite2D
var shown_room := ""
var actors := {}                 # "jack" and "wang"
var members: Array = []
var extras: Array = []            # people, and the duel's figures
var foe_sprites: Array = []
var swim_ms: Array = []
var duel: Dictionary = {}
var people_sprites: Array = []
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
var air_back: ColorRect
var air_bar: ColorRect
var air_name: Label
var prompt_box: Button
var hanger_nodes: Array = []
var name_tags: Array = []
var cut_shown := ""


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
		var ms := _sheet_sprite(3)
		members.append(ms)
		if m["art"]["kind"] == "standin" and m["art"]["name"] != "":
			# nobody has drawn this one: a green Jack with the name over his head
			var tag := Label.new()
			tag.text = m["art"]["name"]
			tag.add_theme_font_size_override("font_size", 16)
			tag.position = Vector2(-26, -150)
			ms.add_child(tag)
	for f in [logic.stars[1], logic.stars[0]]:
		actors[f.kind] = _actor(f, 5)

	var ui := CanvasLayer.new()
	add_child(ui)
	# The room is a 768 x 512 window; a wide room slides behind it, so everything outside the window is masked.
	for r in [Rect2(0, 0, 96, 540), Rect2(864, 0, 96, 540), Rect2(0, 0, 960, 14), Rect2(0, 526, 960, 14)]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.position = r.position
		bar.size = r.size
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(bar)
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
	air_name = _label(ui, Vector2(16, 64), 14)
	air_name.text = "AIR"
	air_back = ColorRect.new()
	air_back.color = Color(0, 0, 0, 0.7)
	air_back.position = Vector2(54, 68)
	air_back.size = Vector2(204, 12)
	ui.add_child(air_back)
	air_bar = ColorRect.new()
	air_bar.color = Color("0e8ab5")
	air_bar.position = Vector2(56, 70)
	ui.add_child(air_bar)
	ui.add_child(TouchControls.new())
	# The reflex moment: one big button in the middle. A tap on it counts as the right press.
	prompt_box = Button.new()
	prompt_box.position = Vector2(330, 170)
	prompt_box.size = Vector2(300, 140)
	prompt_box.add_theme_font_size_override("font_size", 54)
	prompt_box.focus_mode = Control.FOCUS_NONE
	prompt_box.pressed.connect(func() -> void: logic.prompt_tap())
	prompt_box.visible = false
	ui.add_child(prompt_box)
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


## A hero is drawn from three things: his side sheet, a four-cell strip for each attack, and a swim sheet.
func _actor(f: UnderLogic.Fighter, z: int) -> Dictionary:
	var a := {"kind": f.kind, "anim": null, "body": _sheet_sprite(z), "strip": _sheet_sprite(z), "swim": _sheet_sprite(z), "swim_t": 0.0}
	a["swim"].texture = load(ART[f.kind]["swim"])
	if f.kind == "jack":
		var an := AnimatedSprite2D.new()
		an.sprite_frames = load("res://lantern/side.tres")
		an.offset = Vector2(0, 64 - 120)
		an.z_index = z
		an.scale = Vector2(logic.scale, logic.scale)
		stage.add_child(an)
		a["anim"] = an
	return a


func _physics_process(delta: float) -> void:
	if not logic.cut.is_empty():
		# a still and a line; when the line has been read, the next
		var c: Dictionary = logic.cut[0]
		var tag := "%s/%d" % [c["room"], logic.cut.size()]
		Game.read_input()
		if cut_shown != tag:
			cut_shown = tag
			Game.say(c["say"])
		elif Game.talk.is_empty():
			logic.cut_next()
		_sync(delta)
		return
	var r := logic.step(delta, Game.read_input())
	Game.play_all(logic.sounds)
	while not logic.say.is_empty():
		Game.say_more(logic.say.pop_front())
	if r != "":
		Game.leave_under(r)
		return
	_sync(delta)


## Which column of an allies-pack sheet (20 cells) shows this state.
func _column(state: String, t: float, moving := true) -> int:
	match state:
		"run", "walk":
			return 1 + int(t * 9.5) % 4
		"duck":
			return 8
		"jump", "climb":
			return 9
		"hurt":
			return 13
		"down":
			return 14
		"dying":
			return 13 if t < 0.25 else 14
		"swim":
			return 15 + (int(t * 6.0) % 5 if moving else 0)
		"special":
			return 10 + mini(2, int(t / 0.18))
	return 0


func _place_sheet(s: Sprite2D, col: int, facing: int, pos: Vector2, swimming: bool) -> void:
	s.region_rect = Rect2(col * 128, 0 if facing > 0 else 128, 128, 128)
	# feet at (64, 120) on land; the swim cells hang from (64, 64)
	s.offset = Vector2.ZERO if swimming else Vector2(0, 64 - 120)
	s.position = pos + (Vector2(0, -40 * logic.scale) if swimming else Vector2.ZERO)


## One cell of a Round 2 side sheet, which comes as separate right and left files.
func _place_side(s: Sprite2D, dir: String, col: int, facing: int, pos: Vector2) -> void:
	s.texture = load(dir + ("side_R.png" if facing > 0 else "side_L.png"))
	s.region_rect = Rect2(col * 128, 0, 128, 128)
	s.offset = Vector2(0, 64 - 120)
	s.position = pos


## One cell of a four-cell attack strip: 192 x 128 cells, feet at (96, 120).
func _place_strip(s: Sprite2D, path: String, frame: int, pos: Vector2) -> void:
	s.texture = load(path)
	s.region_rect = Rect2(clampi(frame, 0, 3) * 192, 0, 192, 128)
	s.offset = Vector2(0, 64 - 120)
	s.position = pos


func _draw_fighter(a: Dictionary, f: UnderLogic.Fighter, delta: float, blink: bool) -> void:
	var art: Dictionary = ART[f.kind]
	var body: Sprite2D = a["body"]
	var strip: Sprite2D = a["strip"]
	var sw: Sprite2D = a["swim"]
	var an: AnimatedSprite2D = a["anim"]
	var sliding: bool = logic.in_transition() and logic.trans["phase"] == "in" and logic.trans["kind"] == "rope"
	var mode := "body"
	if f.state == "swim":
		mode = "swim"
	elif f.state == "attack":
		mode = "strip"
	elif an != null and not sliding:
		mode = "anim"
	body.visible = mode == "body" and not blink
	strip.visible = mode == "strip" and not blink
	sw.visible = mode == "swim"
	if an != null:
		an.visible = mode == "anim" and not blink
	match mode:
		"swim":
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
			sw.region_rect = Rect2(frame * 128, 0 if f.facing > 0 else 128, 128, 128)  # row 1 is already mirrored
			sw.offset = Vector2.ZERO
			sw.position = f.pos + Vector2(0, -40 * logic.scale)
		"strip":
			var clip: String = f.atk["clip"]
			if f.miss:
				clip = "lucky" if f.lucky else "miss"    # Jack's big punch going wrong, and going wrong the right way
			_place_strip(strip, "%s%s_%s.png" % [art["dir"], clip, "R" if f.facing > 0 else "L"], int(f.t / f.atk["time"] * 4.0), f.pos)
		"anim":
			an.position = f.pos
			an.flip_h = f.facing < 0
			var name: String = {"down": "fall"}.get(f.state, f.state)
			if not an.sprite_frames.has_animation(name):
				name = "idle"
			if an.animation != name:
				an.play(name)
			elif not an.is_playing() and an.sprite_frames.get_animation_loop(name):
				an.play(name)
		"body":
			var col: int = art["slide"]
			if not sliding:
				# Wang's sheet: 0 idle, 1 guard, 2-7 run, 8 jump, 9 duck, 10 hurt, 11 down, 12 get up, 13 climb
				col = {"run": 2 + int(f.t * 12.0) % 6, "jump": 8, "duck": 9, "hurt": 10, "down": 11, "climb": 13}.get(f.state, 0)
			_place_side(body, art["dir"], col, f.facing, f.pos)


## Anyone to be fought: the named ones from the cast pack, guards (10-cell sheets) and the red fighters (20-cell).
func _draw_foe(s: Sprite2D, b: Dictionary) -> void:
	s.visible = b["state"] != "gone"
	if not s.visible:
		return
	var d: Dictionary = b["def"]
	var kind: String = d["art"]["kind"]
	var right: bool = b["facing"] > 0
	var defeat: Array = d.get("defeat", [])
	var fading: bool = b["state"] == "dying" and defeat.is_empty() and b["t"] > 0.4
	s.modulate = Color(3, 3, 3) if b["flash"] > 0.0 else Color(1, 1, 1, clampf(1.6 - b["t"] * (1.0 if b["boss"] else 1.6), 0.0, 1.0) if fading else 1.0)
	var atk: Dictionary = d["attacks"][b["attack"] % d["attacks"].size()]
	var strip_name := ""
	var frame := 0
	if b["state"] == "windup":
		strip_name = atk["strip"]
		frame = 0 if b["t"] < UnderLogic.WIND_UP * 0.5 else 1
	elif b["state"] == "strike":
		strip_name = atk["strip"]
		frame = 2 if b["t"] < UnderLogic.STRIKE * 0.5 else 3
	elif b["state"] == "recover" and b["t"] < 0.2:
		strip_name = atk["strip"]
		frame = 3
	elif b["state"] == "dying" and not defeat.is_empty():
		# his own ending, one strip after another across the time he takes to go
		var total := 0
		for seg in defeat:
			total += int(seg["frames"])
		var at := mini(total - 1, int(b["t"] / float(d["dying"]) * total))
		for seg in defeat:
			if at < int(seg["frames"]):
				var old: bool = String(seg["dir"]).begins_with("cast")
				s.texture = load("res://%s/%s_%s.png" % [seg["dir"], seg["strip"], ("right" if right else "left") if old else ("R" if right else "L")])
				s.region_rect = Rect2(at * int(seg["cell"]), 0, int(seg["cell"]), 128)
				s.offset = Vector2(0, 64 - 120)
				s.position = b["pos"]
				return
			at -= int(seg["frames"])
	if strip_name != "":
		if atk.has("dir"):
			_place_strip(s, "res://%s/%s_%s.png" % [atk["dir"], strip_name, "R" if right else "L"], frame, b["pos"])
		elif kind == "cast":
			_place_strip(s, "res://cast/attacks/%s_%s.png" % [strip_name, "right" if right else "left"], frame, b["pos"])
		else:
			_place_strip(s, "res://%s/%s_%s.png" % [d["art"]["dir"], strip_name, "R" if right else "L"], frame, b["pos"])
		return
	var walking: bool = b["state"] == "walk"
	match kind:
		"cast":
			# idle, four walk frames, action, front, back, signature
			s.texture = load("res://cast/%s_%s.png" % [d["id"], "right" if right else "left"])
			s.region_rect = Rect2((1 + int(b["t"] * 8.0) % 4 if walking else 0) * 128, 0, 128, 128)
			s.offset = Vector2(0, 64 - 120)
			s.position = b["pos"]
		"guard":
			# 0 idle, 1-4 walk, 5-6 run, 7 hurt, 8 falling, 9 down
			var col := 1 + int(b["t"] * 8.0) % 4 if walking else 0
			if b["state"] == "hurt":
				col = 7
			elif b["state"] == "dying":
				col = 8 if b["t"] < 0.25 else 9
			_place_side(s, "res://%s/" % d["art"]["dir"], col, b["facing"], b["pos"])
		"red":
			_place_side(s, "res://%s/" % d["art"]["dir"], _column(b["state"], b["t"]), b["facing"], b["pos"])


func _new_room() -> void:
	shown_room = logic.room["key"]
	for f in foe_sprites:
		f.queue_free()
	foe_sprites = []
	for e in extras:
		e.queue_free()
	extras = []
	duel = {}
	# plain markers until there is art: boxes to jump, and the gaps to hide in
	for hx in logic.room.get("hurdles", []):
		var box := ColorRect.new()
		box.color = Color(0.45, 0.3, 0.15)
		box.size = Vector2(30, 40)
		box.position = Vector2(float(hx) - 15.0, logic.floor_y - 40.0)
		box.z_index = 4
		stage.add_child(box)
		extras.append(box)
	for gx in logic.room.get("hide", {}).get("gaps", []):
		var gap := ColorRect.new()
		gap.color = Color(0, 0, 0, 0.55)
		gap.size = Vector2(52, 150)
		gap.position = Vector2(float(gx) - 26.0, logic.floor_y - 150.0)
		gap.z_index = 1
		stage.add_child(gap)
		extras.append(gap)
	people_sprites = []
	for p in logic.people:
		var s := _sheet_sprite(2)
		s.texture = load("res://%s_%s.png" % [p["sheet"], "R" if int(p["facing"]) > 0 else "L"])
		s.region_rect = Rect2(0, 0, 128, 128)
		s.offset = Vector2(0, 64 - 120)
		s.position = Vector2(p["x"], logic.floor_y)
		extras.append(s)
		people_sprites.append(s)
	if logic.room["art"] == "":
		# FILLER. No painting exists for this room, so it is a blank box with its name on it.
		var wall := ColorRect.new()
		wall.color = Color(0.13, 0.13, 0.16)
		wall.size = Vector2(logic.width(), 512)
		var ground := ColorRect.new()
		ground.color = Color(0.22, 0.22, 0.26)
		ground.position = Vector2(0, 444)
		ground.size = Vector2(logic.width(), 68)
		var name := Label.new()
		name.text = "%s\nart pending" % String(logic.room["title"]).to_upper()
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.position = Vector2(0, 170)
		name.size = Vector2(logic.width(), 80)
		name.add_theme_font_size_override("font_size", 28)
		name.add_theme_color_override("font_color", Color(0.5, 0.5, 0.55))
		for n in [wall, ground, name]:
			n.z_index = 0
			stage.add_child(n)
			extras.append(n)
	# Openings from the pack's Passages: a pole or rope is tiled from the floor to the top of the room.
	for way in [logic.room["entry"], logic.room["exit"]]:
		if way.has("sprite") and way.has("x"):
			var y: float = logic.floor_y
			while y > -128.0:
				var t := Sprite2D.new()
				t.texture = load("res://round2/Passages/%s.png" % way["sprite"])
				t.region_enabled = true
				t.region_rect = Rect2(0, 0, 128, 128)
				t.offset = Vector2(0, -64)
				t.position = Vector2(way["x"], y)
				t.z_index = 1
				stage.add_child(t)
				extras.append(t)
				y -= 128.0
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
		lp.position = Vector2(logic.width() * 0.5 + fl * 300.0, logic.floor_y)
		extras.append(lp)
		duel["lo_pan"] = lp


func _sync(delta: float) -> void:
	clock += delta
	if shown_room != logic.room["key"]:
		_new_room()
	var stars3: bool = logic.stars.size() > 2
	var blink: bool = logic.safe_t > 0.0 and int(logic.safe_t * 20.0) % 2 == 1
	for f in [logic.stars[0], logic.stars[1]]:
		_draw_fighter(actors[f.kind], f, delta, blink and f == logic.hero)
		if f.state == "away":
			for part in ["anim", "body", "strip", "swim"]:
				if actors[f.kind][part] != null:
					actors[f.kind][part].visible = false
	for i in members.size():
		var m: Dictionary = logic.party[i]
		var s: Sprite2D = members[i]
		var a: Dictionary = m["art"]
		var moving: bool = m["state"] == "run"
		s.visible = m["state"] != "away"
		if stars3 and m["id"] == logic.stars[2].def["member"] and logic.stars[2] == logic.hero:
			s.visible = s.visible and not blink
		if m["state"] == "away":
			pass
		elif a["kind"] == "standin":
			_place_side(s, "res://round2/Heroes/Jack_Additions/", 1 + int(clock * 8.0) % 4 if moving else 0, m["facing"], m["pos"])
			s.modulate = Color(0.1, 1.0, 0.2)
		elif m["state"] == "potion":
			# the Priority 2 Egg: potion is cells 7 to 10
			_place_side(s, "res://film/Allies/Egg_Shen/", 7 + int(clock * 3.0) % 4, m["facing"], m["pos"])
		elif m["state"] == "cast":
			s.texture = load("res://allies/Egg_Shen/side_extended.png")
			_place_sheet(s, [22, 23, 24, 23][int(clock * 8.0) % 4], m["facing"], m["pos"], false)
		elif a["kind"] == "changsing":
			# 0 idle, 1-4 walk, 5-6 run; chop is a four-cell strip
			if m["state"] == "special":
				_place_strip(s, "res://%s/chop_%s.png" % [a["dir"], "R" if m["facing"] > 0 else "L"], int(m["t"] / 0.12), m["pos"])
			else:
				_place_side(s, "res://%s/" % a["dir"], 1 + int(clock * 8.0) % 4 if moving else 0, m["facing"], m["pos"])
		elif a["kind"] == "bride":
			_place_side(s, "res://%s/" % a["dir"], 1 + int(clock * 6.0) % 4 if moving else 0, m["facing"], m["pos"])
		else:
			s.texture = load("res://%s/side.png" % a["dir"])
			_place_sheet(s, _column(m["state"], m["t"]), m["facing"], m["pos"], m["state"] == "swim")
	for i in people_sprites.size():
		var p: Dictionary = logic.people[i]
		people_sprites[i].region_rect = Rect2((int(clock * float(p["fps"])) % int(p["frames"])) * 128, 0, 128, 128)
	var cx: float = logic.width() * 0.5
	if not duel.is_empty():
		var fl := logic.flow()
		var beat := int(clock / 0.4) % 4     # violet winds up, thrusts; green winds up, thrusts
		var cols := {"violet": [1, 2, 0, 3][beat], "green": [0, 3, 1, 2][beat]}
		var hands := {"violet": Vector2(cx - fl * 300.0 + fl * 38.0 * logic.scale, logic.floor_y - 60.0 * logic.scale),
			"green": Vector2(cx + fl * 300.0 - fl * 30.0 * logic.scale, logic.floor_y - 70.0 * logic.scale)}
		for side in ["violet", "green"]:
			var dir: int = fl if side == "violet" else -fl
			var k: Sprite2D = duel[side]["knight"]
			k.region_rect = Rect2(cols[side] * 128, 0 if dir > 0 else 128, 128, 128)
			k.position = Vector2(cx - dir * 56.0, logic.floor_y)
			var b: Sprite2D = duel[side]["beam"]
			var to: Vector2 = k.position + Vector2(0, -60.0 * logic.scale) - hands[side]
			b.position = hands[side]
			b.rotation = to.angle()
			b.scale = Vector2(to.length() / 192.0, 1.0)

	while foe_sprites.size() < logic.foes.size():
		foe_sprites.append(_sheet_sprite(4))
	for i in logic.foes.size():
		_draw_foe(foe_sprites[i], logic.foes[i])
	var b: Dictionary = logic.boss

	# Between rooms, and inside a lift.
	var riding: bool = logic.in_transition() and logic.trans["phase"] == "ride"
	var inside: Array = logic.trans.get("inside", []) if riding else []
	var k: float = clampf(logic.trans["t"] / logic.trans["dur"], 0.0, 1.0) if riding else 0.0
	if not inside.is_empty():
		# The lift's own painting, with the two of them standing in it. Script: the bulb goes as it stalls.
		art.texture = load("res://" + inside[1 if (inside.size() > 1 and k > 0.5) else 0])
		art.region_rect = Rect2(0, 0, 768, 512)
		art.visible = true
		stage.position = ORIGIN
		black.color.a = clampf(maxf(1.0 - k * 10.0, (k - 0.9) * 10.0), 0.0, 1.0)
	else:
		var open: bool = logic.room.has("art_open") and logic.clear() \
				and (logic.room.get("open_on_clear", false) or absf(logic.hero.pos.x - logic.exit_x()) < 240.0)
		art.visible = logic.room["art"] != ""
		if art.visible:
			art.texture = load("res://" + (logic.room["art_open"] if open else logic.room["art"]))
			art.region_rect = Rect2(logic.room["x"], 0, logic.width(), 512)
		# the window follows whoever is being played across a wide room
		stage.position = ORIGIN - Vector2(clampf(logic.hero.pos.x - 384.0, 0.0, logic.width() - 768.0), 0)
		black.color.a = logic.fade()
	for n in members + extras + foe_sprites:
		n.visible = n.visible and not riding
	lift_text.visible = riding
	lift_text.position.y = 30.0 if not inside.is_empty() else 220.0
	water.visible = riding and logic.trans.get("floods", false)
	if riding:
		var down: bool = logic.trans.get("going", "down") == "down"
		var floors: float = clampf(k * 1.6, 0.0, 1.0) if water.visible else k
		lift_text.text = "%s  %d" % ["▼" if down else "▲", 1 + int((floors if down else 1.0 - floors) * 6.99)]
		var rise := clampf(k * 2.2 - 1.1, 0.0, 1.0) * 512.0   # script: it stalls between 3 and 4, then the water comes
		water.position = ORIGIN + Vector2(0, 512.0 - rise)
		water.size = Vector2(768, rise)

	# what hangs in the water: nobody has drawn them, so they are green Jacks upside down
	while hanger_nodes.size() < logic.hangers.size():
		var hs := _sheet_sprite(3)
		hs.texture = load("res://round2/Heroes/Jack_Additions/side_R.png")
		hs.region_rect = Rect2(0, 0, 128, 128)
		hs.flip_v = true
		hs.modulate = Color(0.1, 1.0, 0.2)
		hanger_nodes.append(hs)
	for i in hanger_nodes.size():
		hanger_nodes[i].visible = i < logic.hangers.size() and logic.hangers[i]["up"] and not riding and logic.cut.is_empty()
		if i < logic.hangers.size():
			hanger_nodes[i].position = logic.hangers[i]["pos"] + Vector2(sin(clock * 1.5 + i) * 4.0, 40.0)
	var wet: bool = float(logic.room["swim_top"]) > 0.0 or (riding and logic.trans.get("floods", false) and k >= 0.5)
	air_name.visible = wet
	air_back.visible = wet
	air_bar.visible = wet
	air_bar.size = Vector2(200.0 * clampf(logic.air, 0.0, 1.0), 8)
	air_bar.color = Color("c20f16") if logic.air < 0.3 else Color("0e8ab5")
	prompt_box.visible = not logic.prompt.is_empty()
	if prompt_box.visible:
		var names := {"action": "Z", "jump": "JUMP", "alt": "X"}
		prompt_box.text = names[logic.prompt["key"]]
		prompt_box.modulate = Color(1, 1, 1, 0.6 + 0.4 * sin(clock * 30.0))
	if not logic.cut.is_empty():
		# a still: the room it happened in, and nobody standing about
		var cr: Dictionary = logic.data["rooms"][logic.cut[0]["room"]]
		art.visible = cr["art"] != ""
		if art.visible:
			art.texture = load("res://" + cr["art"])
			art.region_rect = Rect2(cr["x"], 0, 768, 512)
		stage.position = ORIGIN
		black.color.a = 0.0
		for n in members + extras + foe_sprites:
			n.visible = false
		for key in actors:
			for part in ["anim", "body", "strip", "swim"]:
				if actors[key][part] != null:
					actors[key][part].visible = false
	title.text = "Lift" if riding else "%s  %s" % [logic.room["key"], logic.room["title"]]
	if not logic.cut.is_empty():
		title.text = String(logic.data["rooms"][logic.cut[0]["room"]]["title"])
	hint.text = "" if logic.in_transition() else logic.hint
	if riding and logic.trans.get("floods", false) and k >= 0.5:
		hint.text = "HOLD UP to stay in the air"
	elif not logic.crawl_done and not logic.in_transition():
		hint.text = "THEY'RE LOOKING — DON'T MOVE" if logic.looking() else ("they're about to look..." if logic.about_to_look() else "cross under the walkway  →")
	elif logic.tangled > 0.0:
		hint.text = "tangled!"
	elif logic.room.has("hide") and not logic.in_transition():
		hint.text = "THEY'RE LOOKING" if logic.looking() else ("about to look — get into a gap" if logic.about_to_look() else "move from gap to gap")
	elif logic.room.has("timed") and not logic.in_transition():
		hint.text = "%.1f" % maxf(0.0, float(logic.room["timed"]) - logic.room_t)
	elif logic.fallen_near() != null:
		hint.text = "HOLD DOWN to help %s up  %s" % [String(logic.fallen_near().def["name"]).split(" ")[0], "■".repeat(int(logic.revive_t * 4.0))]
	elif not logic.hangers.is_empty() and float(logic.room["swim_top"]) > 0.0:
		hint.text = "swim round them, or Z to knock one aside"
	var luck := ""
	if logic.hero.kind == "jack" and logic.whiffs > 0:
		luck = "     missed %d, %d by accident" % [logic.whiffs, logic.accidental]
	if Game.can_swap():
		luck += "     C: play %s" % String(logic.partner.def["name"]).split(" ")[0]
	hearts.text = "%s  %s%s%s" % [String(logic.hero.def["name"]).to_upper().split(" ")[0], "■".repeat(logic.hp), "□".repeat(logic.max_hp - logic.hp), luck]
	var fight: bool = not b.is_empty() and b["state"] != "wait" and b["state"] != "gone"
	boss_name.visible = fight
	boss_back.visible = fight
	boss_bar.visible = fight
	if fight:
		boss_name.text = b["def"]["name"]
		boss_bar.size = Vector2(320.0 * maxf(0.0, b["hp"]) / b["max_hp"], 6)
