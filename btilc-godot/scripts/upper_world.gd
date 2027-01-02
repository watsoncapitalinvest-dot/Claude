extends Node2D
## The upper world on screen: the painted map, Jack, the truck, a camera, a line of text.
## All the rules are in WorldLogic; this only draws what it says.

const ART_SCALE := 0.5  # the map art is two pixels per world unit

var logic: WorldLogic
var jack: AnimatedSprite2D
var truck: Sprite2D
var cam: Camera2D
var hint: Label
var place: Label


func _ready() -> void:
	logic = Game.world
	for r in 2:
		for c in 2:
			var tile := Sprite2D.new()
			tile.texture = load("res://map/upper_%d_%d.png" % [r, c])
			tile.centered = false
			tile.scale = Vector2(ART_SCALE, ART_SCALE)
			tile.position = Vector2(c * logic.w / 2.0, r * logic.h / 2.0)
			add_child(tile)

	truck = Sprite2D.new()
	truck.texture = load("res://" + logic.cfg["truck"]["sheet"])
	truck.region_enabled = true
	var ts: float = logic.cfg["truck"]["sprite_scale"]
	truck.scale = Vector2(ts, ts)
	add_child(truck)

	jack = AnimatedSprite2D.new()
	jack.sprite_frames = load("res://lantern/overhead.tres")
	jack.offset = Vector2(0, 64 - 120)  # the sheets pivot at the feet: (64, 120) in a 128 cell
	var js: float = logic.cfg["jack"]["sprite_scale"]
	jack.scale = Vector2(js, js)
	add_child(jack)

	cam = Camera2D.new()
	cam.zoom = Vector2(1.0 / ART_SCALE, 1.0 / ART_SCALE)  # one art pixel to one screen pixel at 960 x 540
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = logic.w
	cam.limit_bottom = logic.h
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	add_child(cam)

	var ui := CanvasLayer.new()
	add_child(ui)
	place = _label(ui, Vector2(16, 12), 20)
	hint = _label(ui, Vector2(16, 500), 16)
	var goal := _label(ui, Vector2(16, 36), 16)
	goal.text = Game.objective()
	goal.add_theme_color_override("font_color", Color("d8b45a"))
	ui.add_child(TouchControls.new())

	_sync()
	cam.position = _focus()
	cam.reset_smoothing()


func _label(parent: Node, at: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _focus() -> Vector2:
	return logic.truck if logic.mode == "truck" else logic.jack


func _physics_process(delta: float) -> void:
	var went_in := logic.step(delta, Game.read_input())
	if went_in != "":
		Game.show_interior(logic.entrance(went_in))
		return
	_sync()


func _sync() -> void:
	truck.position = logic.truck
	# One drawn sprite per heading (vehicle/atlas.json): N NE E SE on the top row, S SW W NW below.
	var cell: float = logic.cfg["truck"]["cell"]
	var at := Vector2(logic.truck_dir % 4, logic.truck_dir / 4)
	truck.region_rect = Rect2(at * cell, Vector2(cell, cell))
	jack.visible = logic.mode == "foot"
	jack.position = logic.jack
	# Whoever is lower on screen is drawn in front.
	jack.z_index = 1 if logic.jack.y >= logic.truck.y else 0
	truck.z_index = 1 - jack.z_index
	var clip: String = ["north", "east", "south", "west"][logic.jack_dir]
	if jack.animation != clip:
		jack.animation = clip
	if logic.jack_moving:
		if not jack.is_playing():
			jack.play()
	else:
		jack.stop()
		jack.frame = 0
	cam.position = _focus()

	if logic.mode == "truck":
		place.text = ""
		hint.text = "Z: get out"
	elif not logic.near.is_empty():
		var e := logic.near
		place.text = "%s  %s" % [e["id"], e["name"]]
		hint.text = "push toward the door to go in" if logic.rooms.has(e["id"]) else "locked"
	else:
		place.text = ""
		hint.text = "walk into the truck to drive" if logic.truck_has(logic.jack, 30.0) else ""
