extends Node2D
## Draws the stand-in room for whichever door was used. See InteriorLogic.

var entrance: Dictionary = {}
var logic := InteriorLogic.new()
var jack: AnimatedSprite2D


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("141828")
	bg.size = Vector2(960, 540)
	add_child(bg)
	var floor_rect := ColorRect.new()
	floor_rect.color = Color("2a2d3c")
	floor_rect.position = Vector2(0, InteriorLogic.FLOOR_Y)
	floor_rect.size = Vector2(960, 540 - InteriorLogic.FLOOR_Y)
	add_child(floor_rect)
	var door := ColorRect.new()
	door.color = Color("d8b45a")
	door.position = Vector2(0, InteriorLogic.FLOOR_Y - 150)
	door.size = Vector2(InteriorLogic.LEFT - 12, 150)
	add_child(door)

	_text("%s  %s" % [entrance.get("id", ""), entrance.get("name", "")], Vector2(60, 40), 28)
	_text("%s  (scenes %s)" % [entrance.get("event", ""), entrance.get("scenes", "")], Vector2(60, 80), 16)
	_text("Nothing is built in here yet. Walk left to go back out.", Vector2(60, 110), 16)
	_text("move arrows/WASD · jump Space · punch Z · kick X", Vector2(60, 500), 14)

	jack = AnimatedSprite2D.new()
	jack.sprite_frames = load("res://lantern/side.tres")
	jack.offset = Vector2(0, 64 - 120)
	jack.scale = Vector2(1.5, 1.5)
	add_child(jack)
	add_child(TouchControls.new())
	_sync()


func _text(s: String, at: Vector2, size: int) -> void:
	var l := Label.new()
	l.text = s
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	add_child(l)


func _physics_process(delta: float) -> void:
	if logic.step(delta, Game.read_input()):
		Game.leave_interior(entrance)
		return
	_sync()


func _sync() -> void:
	jack.position = logic.pos
	jack.flip_h = logic.facing < 0
	if jack.animation != logic.clip or not jack.is_playing():
		if jack.animation != logic.clip or jack.sprite_frames.get_animation_loop(logic.clip):
			jack.play(logic.clip)
