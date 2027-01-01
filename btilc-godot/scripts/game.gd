extends Node
## Autoload. Owns the game state, the input map, and which screen is up.

var main: Node = null
var world: WorldLogic = null
var screen: Node = null
## Tests put a Dictionary here to drive the game without a keyboard.
var fake_input = null
## "easy", "med", "hard" or "call_the_president". Chosen on the menu; nothing reads it yet.
var difficulty := "med"

var _prev_action := false
var _prev_jump := false
var _prev_alt := false


func _ready() -> void:
	_setup_input()
	world = WorldLogic.load_default()


## Arrows, d-pad and left stick already move (Godot's ui_* actions). This adds WASD and the buttons.
func _setup_input() -> void:
	var keys := {
		"ui_left": [KEY_A], "ui_right": [KEY_D], "ui_up": [KEY_W], "ui_down": [KEY_S],
		"action": [KEY_Z, KEY_J, KEY_ENTER], "jump": [KEY_SPACE, KEY_K], "alt": [KEY_X, KEY_L],
	}
	keys["menu"] = [KEY_ESCAPE]
	var pads := {"action": JOY_BUTTON_X, "jump": JOY_BUTTON_A, "alt": JOY_BUTTON_B, "menu": JOY_BUTTON_START}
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
	var inp := {
		"x": signf(snappedf(Input.get_axis("ui_left", "ui_right"), 1.0)),
		"y": signf(snappedf(Input.get_axis("ui_up", "ui_down"), 1.0)),
		"action": a and not _prev_action, "jump": j and not _prev_jump, "alt": k and not _prev_alt,
		"jump_held": j,
	}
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


func new_game(level: String) -> void:
	difficulty = level
	world.reset()
	show_world()


func _unhandled_input(ev: InputEvent) -> void:
	# Escape (or Start on a pad) in the game goes back to the menu.
	if ev.is_action_pressed("menu") and screen != null and not screen.get_script().resource_path.ends_with("menu.gd"):
		show_menu()


func show_world() -> void:
	var s := _swap("res://scripts/upper_world.gd")
	main.add_child(s)


func show_interior(entrance: Dictionary) -> void:
	var s := _swap("res://scripts/interior.gd")
	s.entrance = entrance
	main.add_child(s)


## Back out of a building: Jack is put on the pavement in front of the door he went in by.
func leave_interior(entrance: Dictionary) -> void:
	world.place_at_entrance(entrance["id"])
	show_world()
