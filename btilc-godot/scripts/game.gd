extends Node
## Autoload. Owns the game state, the input map, and which screen is up.

var main: Node = null
var world: WorldLogic = null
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

var _prev_action := false
var _prev_jump := false
var _prev_alt := false
var _prev_swap := false


func _ready() -> void:
	_setup_input()
	world = WorldLogic.load_default()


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


## One frame of input: x and y in -1..1, and which buttons went down this frame.
func read_input() -> Dictionary:
	if fake_input != null:
		return fake_input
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
	# The first scene: at the market with the truck, and the two of them drive out to the airport together.
	show_world()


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
		show_interior(world.entrance(chapter["ends"]["room"]), int(chapter["ends"]["mark"]))


## What the story is waiting for, shown on the map. Script order: the airport, then under the Wing Kong, then Egg's.
func objective() -> String:
	var all := _chapters()
	for id in all:
		if not done.has(id):
			return all[id]["goal"]
	return ""


## Why the way down at this marker is shut, or "".
func locked_by(room_id: String, mark: int) -> String:
	var id := chapter_at(room_id, mark)
	if id == "" or route_from(room_id, mark) != "":
		return ""
	return _chapters()[_chapters()[id]["needs"]]["name"]
