extends Node2D
## The title menu, laid out from menu/layout.json: a 1920 x 1080 reference canvas,
## drawn here at half size because the game's own canvas is 960 x 540.

const K := 0.5

var layout: Dictionary
var page := "main"          # "main" or "new_game"
var ids: Array = []         # the choices on this page, top to bottom
var focus := 0
var pressed := false
var sprites := {}           # id -> Sprite2D
var rects := {}             # id -> Rect2 in game canvas units
var note: Label


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layout = (load("res://menu/layout.json") as JSON).data
	var bg := Sprite2D.new()
	bg.texture = load("res://menu/" + layout["background"])
	bg.centered = false
	bg.scale = Vector2(K, K)
	add_child(bg)
	note = Label.new()
	note.position = Vector2(711, 420)
	note.size = Vector2(240, 40)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_outline_color", Color.BLACK)
	note.add_theme_constant_override("outline_size", 6)
	add_child(note)
	_show_page("main")


func _show_page(p: String) -> void:
	page = p
	for s in sprites.values():
		s.queue_free()
	sprites = {}
	rects = {}
	note.text = ""
	ids = layout["main"] if p == "main" else layout["new_game"]["choices"]
	var shown: Array = ids.duplicate()
	if p != "main":
		shown.push_front(layout["new_game"]["heading"])
	for id in shown:
		var r: Array = layout["items"][id]["rect_xywh"]
		var s := Sprite2D.new()
		s.centered = false
		s.position = Vector2(r[0], r[1]) * K
		s.scale = Vector2(K, K) / float(layout["texture_scale"])
		add_child(s)
		sprites[id] = s
		rects[id] = Rect2(r[0] * K, r[1] * K, r[2] * K, r[3] * K)
	focus = 0
	pressed = false
	_paint()


func _paint() -> void:
	for id in sprites:
		var files: Dictionary = layout["items"][id]["files"]
		var state := "normal"
		if ids.has(id) and ids[focus] == id:
			state = "pressed" if pressed else "focused"
		sprites[id].texture = load("res://menu/" + files[state])


func _at(pos: Vector2) -> int:
	for i in ids.size():
		if rects[ids[i]].has_point(pos):
			return i
	return -1


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion or ev is InputEventMouseButton or ev is InputEventScreenTouch:
		var i := _at(get_global_mouse_position() if not ev is InputEventScreenTouch else get_canvas_transform().affine_inverse() * ev.position)
		if i >= 0 and (i != focus or ev is InputEventMouseMotion):
			focus = i
		var down: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed)
		var up: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed) or (ev is InputEventScreenTouch and not ev.pressed)
		if down and i >= 0:
			pressed = true
		elif up and pressed:
			pressed = false
			if i == focus:
				activate()
				return
		_paint()
	elif ev.is_action_pressed("ui_down"):
		move(1)
	elif ev.is_action_pressed("ui_up"):
		move(-1)
	elif ev.is_action_pressed("ui_accept") or ev.is_action_pressed("action"):
		pressed = true
		_paint()
	elif (ev.is_action_released("ui_accept") or ev.is_action_released("action")) and pressed:
		pressed = false
		activate()
	elif ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("alt"):
		back()


func move(by: int) -> void:
	focus = posmod(focus + by, ids.size())
	note.text = ""
	_paint()


func back() -> void:
	if page != "main":
		_show_page("main")


## Do whatever the focused choice does.
func activate() -> void:
	var id: String = ids[focus]
	match id:
		"new_game":
			_show_page("new_game")
		"load_game":
			note.position.y = rects[id].end.y - 8
			note.text = "No saved game yet"
			_paint()
		"options":
			note.position.y = rects[id].end.y - 8
			note.text = "Nothing to set yet"
			_paint()
		"quit":
			get_tree().quit()
		_:
			Game.new_game(id)
