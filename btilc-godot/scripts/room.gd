extends Node2D
## One top-down room on screen: the painting, Jack, a line of text. The rules are in RoomLogic.

var entrance: Dictionary = {}
var logic: RoomLogic
var jack: AnimatedSprite2D
var hint: Label


func _ready() -> void:
	logic = RoomLogic.open(entrance["id"])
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
	if logic.step(delta, Game.read_input()):
		Game.leave_interior(entrance)
		return
	_sync()


func _sync() -> void:
	jack.position = logic.pos
	var clip: String = ["north", "east", "south", "west"][logic.dir]
	if jack.animation != clip:
		jack.animation = clip
	if logic.moving:
		if not jack.is_playing():
			jack.play()
	else:
		jack.stop()
		jack.frame = 0
	if logic.at_threshold():
		hint.text = "%s — keep walking to leave" % logic.info["threshold"]["label"]
	elif not logic.near.is_empty():
		hint.text = logic.near["label"] + ("  (the way down — not built yet)" if logic.near["future"] else "")
	else:
		hint.text = ""
