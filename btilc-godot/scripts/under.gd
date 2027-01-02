extends Node2D
## The underground on screen: one painted strip, Jack, whoever he is fighting, and the bars.
## The rules are in UnderLogic.

const TOP := 14.0  # strips are 512 tall on a 540 screen

var route_id := ""
var logic: UnderLogic
var strip_art: Sprite2D
var cam: Camera2D
var jack: AnimatedSprite2D
var swimmer: Sprite2D
var swim_ms: Array = []
var swim_t := 0.0
var figures: Array = []
var shown_code := ""
var title: Label
var hearts: Label
var boss_name: Label
var boss_back: ColorRect
var boss_bar: ColorRect


func _ready() -> void:
	logic = Game.under
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(3200, 540)
	bg.position = Vector2(-64, 0)
	add_child(bg)
	strip_art = Sprite2D.new()
	strip_art.centered = false
	strip_art.position = Vector2(0, TOP)
	add_child(strip_art)
	jack = AnimatedSprite2D.new()
	jack.sprite_frames = load("res://lantern/side.tres")
	jack.offset = Vector2(0, 64 - 120)
	jack.z_index = 5
	jack.scale = Vector2(logic.scale, logic.scale)
	add_child(jack)
	swimmer = Sprite2D.new()
	swimmer.texture = load("res://swim/Jack_Swim.png")
	swimmer.region_enabled = true
	swimmer.z_index = 5
	swimmer.scale = Vector2(logic.scale, logic.scale)
	add_child(swimmer)
	for f in (load("res://swim/swim.json") as JSON).data["frames"]:
		swim_ms.append(f["ms"])
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)

	var ui := CanvasLayer.new()
	add_child(ui)
	title = _label(ui, Vector2(16, 12), 18)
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


func _physics_process(delta: float) -> void:
	var r := logic.step(delta, Game.read_input())
	if r != "":
		Game.leave_under(r)
		return
	_sync(delta)


func _new_strip() -> void:
	shown_code = logic.code
	strip_art.texture = load("res://" + logic.strip["art"])
	for f in figures:
		f.queue_free()
	figures = []
	for b in logic.bosses:
		var f := Sprite2D.new()
		f.region_enabled = true
		f.z_index = 4
		f.scale = Vector2(logic.scale, logic.scale)
		add_child(f)
		figures.append(f)


func _sync(delta: float) -> void:
	if shown_code != logic.code or figures.size() != logic.bosses.size():
		_new_strip()
	var at := logic.pos + Vector2(0, TOP)
	var s := logic.span()
	cam.position = Vector2(clampf(logic.pos.x - 480.0, s[0], s[1] - 960.0), 0)

	# Jack: the side sheet on land, the swim sheet in the water.
	swimmer.visible = logic.state == "swim"
	jack.visible = not swimmer.visible and (logic.safe_t <= 0.0 or int(logic.safe_t * 20.0) % 2 == 0)
	if swimmer.visible:
		if logic.swim_moving:
			swim_t += delta * 1000.0
		var total := 0.0
		for ms in swim_ms:
			total += ms
		var t := fmod(swim_t, total)
		var frame := 0
		for i in swim_ms.size():
			if t < swim_ms[i]:
				frame = i
				break
			t -= swim_ms[i]
		swimmer.region_rect = Rect2(frame * 128, 0 if logic.facing > 0 else 128, 128, 128)  # row 1 is already mirrored
		swimmer.position = at + Vector2(0, -40 * logic.scale)  # the swim sheet is anchored at the waist
	else:
		jack.position = at
		jack.flip_h = logic.facing < 0
		var clip: String = {"down": "fall", "swim": "idle"}.get(logic.state, logic.state)
		if jack.animation != clip:
			jack.play(clip)
		elif not jack.is_playing() and jack.sprite_frames.get_animation_loop(clip):
			jack.play(clip)

	# Whoever holds a room in this strip.
	for i in figures.size():
		var b: Dictionary = logic.bosses[i]
		var f: Sprite2D = figures[i]
		var d: Dictionary = b["def"]
		var side := "right" if b["facing"] > 0 else "left"
		f.visible = b["state"] != "gone"
		f.modulate = Color(3, 3, 3) if b["flash"] > 0.0 else Color(1, 1, 1, clampf(1.6 - b["t"], 0.0, 1.0) if b["state"] == "dying" and not d.has("defeat_strip") else 1.0)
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
			f.texture = load("res://cast/attacks/%s_%s.png" % [strip_name, side])
			f.region_rect = Rect2(frame * 192, 0, 192, 128)
		else:
			# side sheets: idle, four walk frames, action, front, back, signature
			f.texture = load("res://cast/%s_%s.png" % [d["id"], side])
			var col := 0
			if b["state"] == "walk":
				col = 1 + int(b["t"] * 8.0) % 4
			f.region_rect = Rect2(col * 128, 0, 128, 128)
		f.offset = Vector2(0, 64 - 120)
		f.position = b["pos"] + Vector2(0, TOP)

	title.text = "%s%d  %s" % [logic.code, logic.strip["rooms"].find(logic.room) + 1, logic.room.get("title", "")]
	hearts.text = "JACK  " + "■".repeat(logic.hp) + "□".repeat(logic.max_hp - logic.hp)
	var fight := not logic.boss.is_empty()
	boss_name.visible = fight
	boss_back.visible = fight
	boss_bar.visible = fight
	if fight:
		boss_name.text = logic.boss["def"]["name"]
		boss_bar.size = Vector2(320.0 * maxf(0.0, logic.boss["hp"]) / logic.boss["max_hp"], 6)
