extends Node2D
## One top-down room on screen: the painting, Jack, a line of text. The rules are in RoomLogic.

var entrance: Dictionary = {}
var at_mark := 0          # come in at this numbered marker instead of the door
var way_down := ""       # the route under the marker Jack is standing by, if there is one
var logic: RoomLogic
var jack: AnimatedSprite2D
var hint: Label
var figures: Array = []   # one Sprite2D per person in the room, in logic.people order
var stage: Node2D
var wang: Sprite2D
var wang_t := 0.0
var standers: Array = []  # the fight's bystanders
var foes: Array = []      # the fight's men: placeholder figures until they are drawn
var bar: Label
var scale_k := 0.75
var talk_nodes: Array = []
var sheeted: Array = []      # men in a fight who have art of their own
var leaving_to := ""


func _ready() -> void:
	logic = RoomLogic.open(entrance["id"], Game.done, Game.difficulty)
	if at_mark > 0:
		logic.place_at_mark(at_mark)
	var all: Dictionary = (load("res://data/rooms.json") as JSON).data
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(960, 540)
	add_child(bg)
	# The room is shown one painted pixel to one screen pixel, centred.
	stage = Node2D.new()
	stage.position = Vector2((960 - logic.w) / 2.0, (540 - logic.h) / 2.0)
	add_child(stage)
	var art := Sprite2D.new()
	art.texture = load("res://" + logic.info["art"])
	art.centered = false
	stage.add_child(art)
	var cast: Dictionary = (load("res://data/cast.json") as JSON).data
	for c in logic.people:
		var f := Sprite2D.new()
		f.texture = load("res://cast/%s_overhead.png" % c["id"])  # eight headings in a row, clockwise from north
		f.region_enabled = true
		f.offset = Vector2(0, 64 - 120)
		f.scale = Vector2(cast["sprite_scale"], cast["sprite_scale"])
		f.position = c["pos"]
		stage.add_child(f)
		figures.append(f)
	jack = AnimatedSprite2D.new()
	jack.sprite_frames = load("res://lantern/overhead.tres")
	jack.offset = Vector2(0, 64 - 120)  # feet pivot, as on the map
	var s: float = all["sprite_scale"]
	scale_k = s
	jack.scale = Vector2(s, s)
	stage.add_child(jack)
	wang = _eight("res://round2/Heroes/Wang_Fedora/overhead.png")
	if logic.brawl != null:
		for st in logic.brawl.stand:
			standers.append(_eight("res://" + st["sheet"]))
	for t in logic.talkers:
		talk_nodes.append(_figure(t["sheet"], t["name"]))
	bar = _label("", Vector2(16, 36), 16)

	_label("%s  %s" % [entrance["id"], logic.info["name"]], Vector2(16, 12), 20)
	hint = _label("", Vector2(16, 506), 16)
	add_child(TouchControls.new())
	_sync()


func _label(text: String, at: Vector2, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l


## A figure from an overhead sheet: eight rows (N NE E SE S SW W NW), stand then four walk cells.
func _eight(path: String) -> Sprite2D:
	var f := Sprite2D.new()
	f.texture = load(path)
	f.region_enabled = true
	f.region_rect = Rect2(0, 4 * 128, 128, 128)
	f.offset = Vector2(0, 64 - 120)
	f.scale = Vector2(scale_k, scale_k)
	stage.add_child(f)
	return f


func _pose(f: Sprite2D, heading: int, walking: bool, at: Vector2) -> void:
	f.region_rect = Rect2((1 + int(wang_t * 8.0) % 4 if walking else 0) * 128, heading * 128, 128, 128)
	f.position = at
	f.z_index = 3 if at.y > logic.pos.y else 1


## Anyone from a sheet: eight rows of five, a strip of eight headings, or (no sheet) a green Jack with his name up.
func _figure(sheet: String, name: String) -> Sprite2D:
	var f := Sprite2D.new()
	f.texture = load("res://" + (sheet if sheet != "" else "round2/Heroes/Jack_Additions/overhead.png"))
	f.region_enabled = true
	f.offset = Vector2(0, 64 - 120)
	f.scale = Vector2(scale_k, scale_k)
	f.set_meta("strip", f.texture.get_height() == 128)
	f.set_meta("green", sheet == "")
	if name != "" and sheet == "":
		var l := Label.new()
		l.text = name
		l.add_theme_font_size_override("font_size", 14)
		l.position = Vector2(-30, -150)
		f.add_child(l)
	stage.add_child(f)
	return f


func _put(f: Sprite2D, at: Vector2, heading: int, walking: bool, tint := Color.WHITE) -> void:
	f.position = at
	f.z_index = 3 if at.y > logic.pos.y else 1
	if f.get_meta("strip"):
		f.region_rect = Rect2(heading * 128, 0, 128, 128)
	else:
		f.region_rect = Rect2((1 + int(wang_t * 8.0) % 4 if walking else 0) * 128, heading * 128, 128, 128)
	f.modulate = (Color(0.1, 1.0, 0.2) if f.get_meta("green") else Color.WHITE) * tint


## A character nobody has drawn yet. John: "for characters we don't have yet use an all green Jack, and that
## will be a note to replace it." His name goes over his head.
func _placeholder(name: String) -> AnimatedSprite2D:
	var f := AnimatedSprite2D.new()
	f.sprite_frames = load("res://lantern/overhead.tres")
	f.offset = Vector2(0, 64 - 120)
	f.scale = Vector2(scale_k, scale_k)
	f.modulate = Color(0.1, 1.0, 0.2)
	stage.add_child(f)
	var l := Label.new()
	l.text = name
	l.add_theme_font_size_override("font_size", 14)
	l.position = Vector2(-26, -150)
	f.add_child(l)
	return f


func _physics_process(delta: float) -> void:
	wang_t += delta
	var was := logic.brawl != null and logic.brawl.phase == "fight"
	if leaving_to != "" and Game.talk.is_empty():
		# the scene is over and the story picks up somewhere else
		Game.world.place_at_entrance(leaving_to)
		Game.show_interior(Game.world.entrance(leaving_to))
		return
	var inp := Game.read_input()
	if way_down != "" and logic.near_talker.is_empty() and inp.get("action", false):
		Game.show_under(way_down, entrance)
		return
	if logic.step(delta, inp):
		Game.leave_interior(entrance)
		return
	while not logic.say.is_empty():
		Game.say_more(logic.say.pop_front())
	if logic.brawl != null:
		Game.play_all(logic.brawl.sounds)
	if was and logic.brawl.phase == "won":
		Game.done[logic.brawl.def["id"]] = true
		Game.say_more(logic.brawl.def["after"])
		leaving_to = logic.brawl.def.get("then", "")
	_sync()


func _sync() -> void:
	jack.position = logic.pos
	jack.z_index = 2
	_pose(wang, logic.partner_dir, logic.partner_moving, logic.partner)
	wang.visible = not logic.alone
	for i in talk_nodes.size():
		var t: Dictionary = logic.talkers[i]
		talk_nodes[i].visible = logic.here(t)
		_put(talk_nodes[i], t["pos"], t["facing"], false)
	var b := logic.brawl
	bar.text = ""
	if b != null:
		jack.visible = not (b.safe_t > 0.0 and int(b.safe_t * 20.0) % 2 == 1)
		if b.locked():
			# no top-down attack art yet: he lunges the way he is facing
			jack.position += b.face * 10.0 * sin(PI * b.atk_t / float(b.atk["time"]))
		if b.partner_swing > 0.0:
			wang.position += Vector2.from_angle(logic.partner_dir * PI / 4.0 - PI / 2.0) * 8.0
		for i in standers.size():
			var st: Dictionary = b.stand[i]
			standers[i].visible = st["state"] != "gone"
			_pose(standers[i], st["facing"], st["state"] == "carried", st["pos"])
			standers[i].modulate = Color(0.6, 0.6, 0.6) if st["state"] == "down" else Color.WHITE   # no art for her on the ground yet
		if b.fell:
			jack.modulate = Color(0.5, 0.5, 0.5)      # no art for him on the floor yet
		while sheeted.size() < b.foes.size() and b.foes[sheeted.size()]["sheet"] != "":
			sheeted.append(_figure(b.foes[sheeted.size()]["sheet"], ""))
		for i in sheeted.size():
			var sf: Dictionary = b.foes[i] if i < b.foes.size() else {}
			sheeted[i].visible = not sf.is_empty() and sf["state"] != "gone" and not b.fell
			if not sf.is_empty():
				var push := Vector2.from_angle(sf["facing"] * PI / 4.0 - PI / 2.0) * (12.0 if sf["state"] == "strike" else 0.0)
				_put(sheeted[i], sf["pos"] + push, sf["facing"], sf["state"] == "walk", Color(3, 3, 3) if sf["flash"] > 0.0 else Color.WHITE)
		while sheeted.is_empty() and foes.size() < b.foes.size():
			foes.append(_placeholder(b.def["foe"]["name"]))
		for i in foes.size():
			if i >= b.foes.size():
				foes[i].visible = false
				continue
			var f: Dictionary = b.foes[i]
			var s: AnimatedSprite2D = foes[i]
			s.visible = f["state"] != "gone"
			s.position = f["pos"]
			s.z_index = 3 if f["pos"].y > logic.pos.y else 1
			s.animation = ["north", "east", "east", "east", "south", "west", "west", "west"][f["facing"]]
			s.modulate = Color(3, 3, 3) if f["flash"] > 0.0 else (Color(0.05, 0.4, 0.1) if f["state"] == "down" else Color(0.1, 1.0, 0.2))
			if f["state"] == "walk":
				if not s.is_playing():
					s.play()
			else:
				s.stop()
				s.frame = 0
			if f["state"] in ["windup", "strike"]:
				s.position += Vector2.from_angle(f["facing"] * PI / 4.0 - PI / 2.0) * (4.0 if f["state"] == "windup" else 12.0)
		if b.phase == "fight":
			var luck := "     missed %d, %d by accident" % [b.whiffs, b.accidental] if b.whiffs > 0 else ""
			bar.text = "JACK  %s%s%s" % ["■".repeat(b.hp), "□".repeat(b.max_hp - b.hp), luck]
	for i in figures.size():
		var c: Dictionary = logic.people[i]
		figures[i].region_rect = Rect2(c["facing"] * 128, 0, 128, 128)
		# whoever is lower on screen is drawn in front
		figures[i].z_index = 3 if c["pos"].y > logic.pos.y else 1
	var clip: String = ["north", "east", "south", "west"][logic.dir]
	if jack.animation != clip:
		jack.animation = clip
	if logic.moving:
		if not jack.is_playing():
			jack.play()
	else:
		jack.stop()
		jack.frame = 0
	way_down = Game.route_from(entrance["id"], int(logic.near["number"])) if not logic.near.is_empty() else ""
	if b != null and b.phase == "fight":
		hint.text = "Z: jab     X: big punch"
	elif not logic.near_talker.is_empty() and not logic.finished:
		hint.text = "Z: talk to %s" % String(logic.near_talker["name"]).capitalize()
	elif logic.at_threshold():
		hint.text = "%s — keep walking to leave" % logic.info["threshold"]["label"]
	elif way_down == "" and not logic.near_person.is_empty():
		hint.text = logic.near_person["name"]
	elif not logic.near.is_empty():
		if way_down != "":
			hint.text = logic.near["label"] + "  —  Z: go down"
		else:
			if Game.chapter_at(entrance["id"], int(logic.near["number"])) != "":
				hint.text = logic.near["label"] + "  —  not yet: %s comes first" % Game.locked_by(entrance["id"], int(logic.near["number"]))
			else:
				hint.text = logic.near["label"] + ("  (not built yet)" if logic.near["future"] else "")
	else:
		hint.text = ""
