class_name TouchControls
extends CanvasLayer
## On-screen pad and buttons. They only appear on a touchscreen, and they press the
## same actions the keyboard does, so nothing else needs to know about them.

func _ready() -> void:
	layer = 10
	visible = DisplayServer.is_touchscreen_available()
	var pad := [["ui_left", Vector2(20, 390)], ["ui_right", Vector2(160, 390)], ["ui_up", Vector2(90, 320)], ["ui_down", Vector2(90, 460)]]
	for p in pad:
		_button(p[0], p[1], 34, "")
	_button("action", Vector2(790, 450), 38, "Z")
	_button("swap", Vector2(905, 300), 26, "C")
	_button("jump", Vector2(870, 390), 38, "JUMP")
	_button("alt", Vector2(790, 350), 30, "X")


func _button(action: String, at: Vector2, radius: int, text: String) -> void:
	var b := TouchScreenButton.new()
	b.action = action
	b.position = at
	b.visibility_mode = TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
	b.texture_normal = _disc(radius, Color(1, 1, 1, 0.22))
	b.texture_pressed = _disc(radius, Color(0.85, 0.7, 0.35, 0.6))
	add_child(b)
	if text != "":
		var l := Label.new()
		l.text = text
		l.position = Vector2(radius - 4.0 * text.length(), radius - 10)
		l.add_theme_font_size_override("font_size", 14)
		b.add_child(l)


func _disc(radius: int, color: Color) -> ImageTexture:
	var size := radius * 2
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			if Vector2(x - radius + 0.5, y - radius + 0.5).length() <= radius:
				img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)
