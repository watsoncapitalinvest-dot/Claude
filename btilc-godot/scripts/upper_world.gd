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
var wang: Sprite2D
var wang_pos := Vector2.ZERO
var wang_dir := 4
var wang_walking := false
var trail := Trail.new()
var marker: Polygon2D
var clock := 0.0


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

	# Wang goes where Jack goes. John: "Wang follows in the world ... getting in and out, yes."
	wang = Sprite2D.new()
	wang.texture = load("res://round2/Heroes/Wang_Fedora/overhead.png")
	wang.region_enabled = true
	wang.offset = Vector2(0, 64 - 120)
	wang.scale = Vector2(js, js)
	add_child(wang)
	wang_pos = logic.jack + Vector2(14, 0)
	trail.reset(wang_pos)
	# The mission marker. John: "put a Pork Chop Express logo spinning in front of the target entrance."
	# No logo has been supplied, so it is a plain gold disc until one is.
	marker = Polygon2D.new()
	var ring := PackedVector2Array()
	for i in 20:
		ring.append(Vector2.from_angle(TAU * i / 20.0) * 9.0)
	marker.polygon = ring
	marker.color = Color("d8b45a")
	marker.z_index = 5
	add_child(marker)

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
	clock += delta
	var went_in := logic.step(delta, Game.read_input())
	_follow(delta)
	if went_in != "":
		Game.show_interior(logic.entrance(went_in))
		return
	_sync()


## On foot he walks the way Jack walked, a few steps behind. When Jack is in the truck he walks to it and gets in.
func _follow(delta: float) -> void:
	var to: Vector2
	if logic.mode == "truck":
		to = logic.truck - wang_pos
		if to.length() < 10.0 or not wang.visible:
			wang.visible = false
			wang_pos = logic.truck
			trail.reset(wang_pos)
			return
	else:
		if not wang.visible:
			wang.visible = true
			wang_pos = logic.truck
			trail.reset(logic.jack)
		trail.push(logic.jack)
		to = trail.at(16.0) - wang_pos
	wang_walking = to.length() > 1.0
	if wang_walking:
		wang_pos += to.limit_length(float(logic.cfg["jack"]["speed"]) * 1.15 * delta)
		wang_dir = WorldLogic.heading(to)


func _sync() -> void:
	wang.position = wang_pos
	wang.region_rect = Rect2((1 + int(clock * 8.0) % 4 if wang_walking else 0) * 128, wang_dir * 128, 128, 128)
	wang.z_index = 1 if wang_pos.y >= logic.truck.y else 0
	var step := Game.next_step()
	marker.visible = not step.is_empty() and not logic.entrance(step["room"]).is_empty()
	if marker.visible:
		marker.position = logic.entrance(step["room"])["access_v"] + Vector2(0, -26 + sin(clock * 3.0) * 2.0)
		marker.scale = Vector2(cos(clock * 4.0), 1.0)     # a coin turning on its edge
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
