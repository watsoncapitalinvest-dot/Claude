extends Node2D
## One top-down room on screen: the painting, Jack, a line of text. The rules are in RoomLogic.

var entrance: Dictionary = {}
var at_mark := 0          # come in at this numbered marker instead of the door
var way_down := ""       # the route under the marker Jack is standing by, if there is one
var logic: RoomLogic
var jack: AnimatedSprite2D
var hint: Label
var figures: Array = []   # one Sprite2D per person in the room, in logic.people order


func _ready() -> void:
	logic = RoomLogic.open(entrance["id"])
	if at_mark > 0:
		logic.place_at_mark(at_mark)
	var all: Dictionary = (load("res://data/rooms.json") as JSON).data
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(960, 540)
	add_child(bg)
	# The room is shown one painted pixel to one screen pixel, centred.
	var stage := Node2D.new()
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
	jack.scale = Vector2(s, s)
	stage.add_child(jack)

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


func _physics_process(delta: float) -> void:
	var inp := Game.read_input()
	if way_down != "" and inp.get("action", false):
		Game.show_under(way_down, entrance)
		return
	if logic.step(delta, inp):
		Game.leave_interior(entrance)
		return
	_sync()


func _sync() -> void:
	jack.position = logic.pos
	jack.z_index = 2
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
	if logic.at_threshold():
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
