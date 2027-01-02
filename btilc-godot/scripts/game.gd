extends Node
## Autoload. Owns the game state, the input map, and which screen is up.

var main: Node = null
var world: WorldLogic = null
var street: Street = null
var screen: Node = null
var under: UnderLogic = null
var under_from: Dictionary = {}   # the map door of the room Jack went underground from
## Tests put a Dictionary here to drive the game without a keyboard.
var fake_input = null
## "easy", "med", "hard" or "call_the_president". Chosen on the menu.
var difficulty := "med"
## "jack" or "wang": who you play underground. The other one fights beside you.
var hero := "jack"
## The chapters finished in this game, by id. The second descent opens once the first is done.
var done := {}
## The doors gone through in this game, by id.
var visited := {}

## Talk waiting to be read, a line at a time. While there is any, nothing else gets the buttons.
var talk: Array = []
var _talk_prev := false
var _talk_layer: CanvasLayer
var _talk_label: Label
var _lines := {}

var _prev_action := false
var _prev_jump := false
var _prev_alt := false
var _prev_swap := false


func _ready() -> void:
	_setup_input()
	world = WorldLogic.load_default()
	street = Street.open(world, done, difficulty)
	_load_lines()
	_talk_layer = CanvasLayer.new()
	_talk_layer.layer = 50
	add_child(_talk_layer)
	var box := ColorRect.new()
	box.color = Color(0.05, 0.05, 0.07, 0.92)
	box.position = Vector2(80, 408)
	box.size = Vector2(800, 92)
	_talk_layer.add_child(box)
	_talk_label = Label.new()
	_talk_label.position = Vector2(24, 14)
	_talk_label.size = Vector2(752, 64)
	_talk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_talk_label.add_theme_font_size_override("font_size", 20)
	box.add_child(_talk_label)
	_talk_layer.visible = false


## story/lines.txt: "[name]" starts a block, each line after it is one box of talk.
func _load_lines() -> void:
	var f := FileAccess.open("res://story/lines.txt", FileAccess.READ)
	var key := ""
	while f != null and not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			key = line.substr(1, line.length() - 2)
			_lines[key] = []
		elif key != "":
			_lines[key].append(line)


func say(key: String) -> void:
	talk = _lines.get(key, []).duplicate()
	_talk_prev = true     # the press that caused this does not also dismiss it
	_show_talk()


## The same, after whatever is already being said.
func say_more(key: String) -> void:
	if talk.is_empty():
		say(key)
	else:
		talk.append_array(_lines.get(key, []))


func _show_talk() -> void:
	_talk_layer.visible = not talk.is_empty()
	if not talk.is_empty():
		_talk_label.text = talk[0] + "\n                                                                                     Z ▸"


## The swap comes with the story: John: "just start as Jack and can change after".
func can_swap() -> bool:
	return done.has("alley")


## Arrows, d-pad and left stick already move (Godot's ui_* actions). This adds WASD and the buttons.
func _setup_input() -> void:
	var keys := {
		"ui_left": [KEY_A], "ui_right": [KEY_D], "ui_up": [KEY_W], "ui_down": [KEY_S],
		"action": [KEY_Z, KEY_J, KEY_ENTER], "jump": [KEY_SPACE, KEY_K], "alt": [KEY_X, KEY_L], "swap": [KEY_C, KEY_TAB],
	}
	keys["menu"] = [KEY_ESCAPE]
	var pads := {"action": JOY_BUTTON_X, "jump": JOY_BUTTON_A, "alt": JOY_BUTTON_B, "swap": JOY_BUTTON_Y, "menu": JOY_BUTTON_START}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
		if pads.has(a):
			var jb := InputEventJoypadButton.new()
			jb.button_index = pads[a]
			InputMap.action_add_event(a, jb)


## Sound effects. Each name has one or more files in res://sounds (name_1.ogg, name_2.ogg ...), picked at random.
## A name with no file is silent, so the game runs the same with the folder empty.
var _sfx := {}
var _voices: Array = []
var _voice_i := 0

func sfx(n: String) -> void:
	if not _sfx.has(n):
		_sfx[n] = []
		for i in range(1, 6):
			var p := "res://sounds/%s_%d.ogg" % [n, i]
			if ResourceLoader.exists(p):
				_sfx[n].append(load(p))
	if _sfx[n].is_empty():
		return
	if _voices.is_empty():
		for i in 8:
			var v := AudioStreamPlayer.new()
			add_child(v)
			_voices.append(v)
	var pl: AudioStreamPlayer = _voices[_voice_i]
	_voice_i = (_voice_i + 1) % _voices.size()
	pl.stream = _sfx[n][randi() % _sfx[n].size()]
	pl.pitch_scale = randf_range(0.94, 1.06)
	pl.play()


## Play and empty a list of sounds that some rules have asked for.
func play_all(list: Array) -> void:
	for n in list:
		sfx(n)
	list.clear()


## One frame of input: x and y in -1..1, and which buttons went down this frame.
func read_input() -> Dictionary:
	var inp := _read()
	if not talk.is_empty():
		var held: bool = inp.get("action", false) or Input.is_action_pressed("action")
		if held and not _talk_prev:
			talk.pop_front()
			_show_talk()
		_talk_prev = held
		return {}
	if not can_swap():
		inp["swap"] = false
	return inp


func _read() -> Dictionary:
	if fake_input != null:
		return fake_input.duplicate()
	var a := Input.is_action_pressed("action")
	var j := Input.is_action_pressed("jump")
	var k := Input.is_action_pressed("alt")
	var c := Input.is_action_pressed("swap")
	var inp := {
		"x": signf(snappedf(Input.get_axis("ui_left", "ui_right"), 1.0)),
		"y": signf(snappedf(Input.get_axis("ui_up", "ui_down"), 1.0)),
		"action": a and not _prev_action, "jump": j and not _prev_jump, "alt": k and not _prev_alt,
		"jump_held": j, "swap": c and not _prev_swap,
	}
	_prev_swap = c
	_prev_action = a
	_prev_jump = j
	_prev_alt = k
	return inp


func _swap(script_path: String) -> Node:
	if screen != null:
		screen.queue_free()
	screen = Node2D.new()
	screen.set_script(load(script_path))
	return screen


func show_menu() -> void:
	var s := _swap("res://scripts/menu.gd")
	main.add_child(s)


func new_game(level: String, who := "jack") -> void:
	difficulty = level
	hero = who
	done = {}
	visited = {}
	world.reset()
	street = Street.open(world, done, difficulty)
	talk = []
	# The first scene: at the market with the truck, and the two of them drive out to the airport together.
	show_world()
	say("market")


func _unhandled_input(ev: InputEvent) -> void:
	# Escape (or Start on a pad) in the game goes back to the menu.
	if ev.is_action_pressed("menu") and screen != null and not screen.get_script().resource_path.ends_with("menu.gd"):
		show_menu()


func show_world() -> void:
	var s := _swap("res://scripts/upper_world.gd")
	main.add_child(s)


func show_interior(entrance: Dictionary, at_mark := 0) -> void:
	visited[entrance["id"]] = true
	var s := _swap("res://scripts/room.gd")
	s.entrance = entrance
	s.at_mark = at_mark
	main.add_child(s)


## Back out of a building: Jack is put on the pavement in front of the door he went in by.
func leave_interior(entrance: Dictionary) -> void:
	world.place_at_entrance(entrance["id"])
	show_world()


func _chapters() -> Dictionary:
	return (load("res://data/underworld.json") as JSON).data["chapters"]


## The chapter whose way down is at this marker of this room, whether or not it is open yet.
func chapter_at(room_id: String, mark: int) -> String:
	var all := _chapters()
	for id in all:
		if all[id]["from_room"] == room_id and int(all[id]["from_mark"]) == mark:
			return id
	return ""


## The same, but only once the chapter before it is finished.
func route_from(room_id: String, mark: int) -> String:
	var id := chapter_at(room_id, mark)
	if id == "" or (_chapters()[id]["needs"] != "" and not done.has(_chapters()[id]["needs"])):
		return ""
	return id


func show_under(chapter_id: String, from_entrance: Dictionary) -> void:
	under = UnderLogic.open(chapter_id, difficulty, hero)
	under.auto_cut = false
	if fake_input == null:
		under.rng.randomize()     # John: "obstacles should be random"
	under_from = from_entrance
	var s := _swap("res://scripts/under.gd")
	main.add_child(s)


## Out of the underground: back up where he went down, or out at the far end of the chapter.
func leave_under(how: String) -> void:
	var chapter: Dictionary = under.chapter
	hero = under.hero.kind
	if how == "back":
		show_interior(under_from, int(chapter["from_mark"]))
	else:
		done[under.chapter_id] = true
		var more: Dictionary = under.extra["chapters"].get(under.chapter_id, {})
		if more.get("ends_outside", false):
			leave_interior(world.entrance(chapter["ends"]["room"]))
		else:
			show_interior(world.entrance(chapter["ends"]["room"]), int(chapter["ends"]["mark"]))
		if more.has("say_end"):
			say_more(more["say_end"])


## What the story is waiting for, shown on the map. Script order: the airport, then under the Wing Kong, then Egg's.
func objective() -> String:
	var s := next_step()
	return "" if s.is_empty() else String(s["goal"])


## What the story is waiting for: {id, goal, room, name}. The surface scenes are here; the rest are chapters.
const SURFACE := [
	{"id": "airport", "goal": "Drive Wang to the airport", "room": "X03", "name": "The airport"},
	{"id": "chase", "goal": "Follow that car", "room": "", "name": "The chase"},
	{"id": "alley", "goal": "Lead Jack to the Dragon of the Black Pool", "room": "U07", "name": "The road to the Dragon"},
	{"id": "dragon", "goal": "Talk to everyone in the Dragon of the Black Pool", "room": "U07", "name": "The Dragon"},
	{"id": "white_tiger", "goal": "Drive to the White Tiger. Jack goes in alone", "room": "U08", "name": "The White Tiger"},
	{"id": "gracie", "goal": "Talk to everyone at Gracie's place", "room": "U10", "name": "Gracie's place"},
]


func next_step() -> Dictionary:
	for s in SURFACE:
		if not done.has(s["id"]):
			return s
	var all := _chapters()
	for id in all:
		if not done.has(id):
			return {"id": id, "goal": all[id]["goal"], "room": all[id]["from_room"], "name": all[id]["name"]}
	return {}


func step_name(id: String) -> String:
	for s in SURFACE:
		if s["id"] == id:
			return s["name"]
	return _chapters()[id]["name"]


## Why the way down at this marker is shut, or "".
func locked_by(room_id: String, mark: int) -> String:
	var id := chapter_at(room_id, mark)
	if id == "" or route_from(room_id, mark) != "":
		return ""
	return step_name(_chapters()[id]["needs"])
