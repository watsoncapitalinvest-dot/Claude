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
var marker: Polygon2D
var clock := 0.0
var street: Street
var goal: Label
var car: Node2D
var people: Array = []       # sprites for the scene in the road and for the men in a street fight
var arrow_nodes: Array = []
var arrows_for := 0
var white: ColorRect
var bar: Label
var blind: Label


func _ready() -> void:
	logic = Game.world
	street = Game.street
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
	wang_pos = street.partner
	# The car to follow. Nobody has drawn one, so it is a plain box with its name on it.
	car = Node2D.new()
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-9, -18), Vector2(9, -18), Vector2(9, 18), Vector2(-9, 18)])
	body.color = Color(0.1, 1.0, 0.2)
	car.add_child(body)
	var tag := Label.new()
	tag.text = "CAR"
	tag.add_theme_font_size_override("font_size", 10)
	tag.position = Vector2(-12, -34)
	car.add_child(tag)
	car.z_index = 1
	add_child(car)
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
	goal = _label(ui, Vector2(16, 36), 16)
	bar = _label(ui, Vector2(16, 60), 16)
	white = ColorRect.new()
	white.size = Vector2(960, 540)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.visible = false
	ui.add_child(white)
	blind = Label.new()
	blind.text = "CAN'T SEE"
	blind.add_theme_font_size_override("font_size", 9)
	blind.z_index = 6
	add_child(blind)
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
	var went_in := street.step(delta, Game.read_input())
	Game.play_all(street.sounds)
	if street.brawl != null:
		Game.play_all(street.brawl.sounds)
	if street.phase == "escort":
		Game.hero = "wang"
	elif street.phase == "over" and not street.say.is_empty():
		Game.hero = "jack"
	while not street.say.is_empty():
		Game.say_more(street.say.pop_front())
	wang_pos = street.partner
	wang_dir = street.partner_dir
	wang_walking = street.partner_moving
	if went_in != "":
		Game.show_interior(logic.entrance(went_in))
		return
	_sync()


## A figure on the map: an overhead sheet of eight rows, a strip of eight headings, or a green Jack.
func _person(sheet: String, name: String) -> Sprite2D:
	var f := Sprite2D.new()
	var js: float = logic.cfg["jack"]["sprite_scale"]
	f.texture = load("res://" + (sheet if sheet != "" else "round2/Heroes/Jack_Additions/overhead.png"))
	f.region_enabled = true
	f.offset = Vector2(0, 64 - 120)
	f.scale = Vector2(js, js)
	f.set_meta("strip", f.texture.get_height() == 128)
	f.set_meta("green", sheet == "")
	if name != "":
		var l := Label.new()
		l.text = name
		l.add_theme_font_size_override("font_size", 26)
		l.position = Vector2(-50, -150)
		f.add_child(l)
	add_child(f)
	return f


func _stand(f: Sprite2D, at: Vector2, heading: int, walking: bool, tint := Color.WHITE) -> void:
	f.visible = true
	f.position = at
	f.z_index = 1 if at.y >= logic.truck.y else 0
	if f.get_meta("strip"):
		f.region_rect = Rect2(heading * 128, 0, 128, 128)
	else:
		f.region_rect = Rect2((1 + int(clock * 8.0) % 4 if walking else 0) * 128, heading * 128, 128, 128)
	f.modulate = (Color(0.1, 1.0, 0.2) if f.get_meta("green") else Color.WHITE) * tint


func _sync_street() -> void:
	car.visible = street.phase in ["ready", "chase", "breakout", "ram"] and not street.car_gone
	car.position = street.car
	car.rotation = WorldLogic.DIRS[street.car_dir].angle() + PI / 2.0
	car.get_child(1).rotation = -car.rotation
	truck.visible = not logic.truck_gone and not street.car_lent
	# The borrowed car. John: "it should be the brown car from the movie." Nobody has drawn it: a brown box.
	if street.car_lent and street.phase == "over":
		car.visible = true
		car.position = logic.truck
		car.rotation = WorldLogic.DIRS[logic.truck_dir].angle() + PI / 2.0
		car.get_child(0).color = Color(0.45, 0.28, 0.14)
		car.get_child(0).scale = Vector2(1.3, 1.5)
		car.get_child(1).rotation = -car.rotation
	# everyone standing in the road, then the men in the fight
	var want: Array = street.figures()
	var fight: Array = street.brawl.foes if street.brawl != null else []
	var foe: Dictionary = street.cfg["escort"]["foe"]
	var keys: Array = []
	for w in want:
		keys.append([w["sheet"], w["name"]])
	for f in fight:
		keys.append([foe["sheet"], foe["name"]])
	var same := people.size() == keys.size()
	for i in mini(people.size(), keys.size()):
		same = same and people[i].get_meta("key") == keys[i]
	if not same:
		for p in people:
			p.queue_free()
		people = []
		for key in keys:
			var p := _person(key[0], key[1])
			p.set_meta("key", key)
			people.append(p)
	for i in want.size():
		_stand(people[i], want[i]["pos"], want[i]["facing"], want[i]["moving"])
	for i in fight.size():
		var f: Dictionary = fight[i]
		var tint := Color(3, 3, 3) if f["flash"] > 0.0 else (Color(0.35, 0.35, 0.35) if f["state"] == "down" else Color.WHITE)
		var lunge: Vector2 = WorldLogic.DIRS[f["facing"]] * (5.0 if f["state"] == "strike" else 0.0)
		_stand(people[want.size() + i], f["pos"] + lunge, f["facing"], f["state"] == "walk", tint)
	# the way to go: green tubes, three chasing, one now and then going dark as an old sign does
	if arrows_for != street.arrows.size():
		arrows_for = street.arrows.size()
		for n in arrow_nodes:
			n.queue_free()
		arrow_nodes = []
		var i := 6
		while i + 3 < street.arrows.size():
			var a := Node2D.new()
			for wide in [[9.0, 0.3], [3.0, 1.0]]:
				var ln := Line2D.new()
				ln.points = PackedVector2Array([Vector2(-8, 7), Vector2(0, -5), Vector2(8, 7)])
				ln.width = wide[0]
				ln.default_color = Color(0.25, 1.0, 0.35, wide[1])
				ln.joint_mode = Line2D.LINE_JOINT_ROUND
				ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
				ln.end_cap_mode = Line2D.LINE_CAP_ROUND
				a.add_child(ln)
			a.position = street.arrows[i]
			a.rotation = (street.arrows[i + 3] - street.arrows[i]).angle() + PI / 2.0
			add_child(a)
			arrow_nodes.append(a)
			i += 5
	var lit := street.phase == "escort"
	for i in arrow_nodes.size():
		var n: Node2D = arrow_nodes[i]
		n.visible = lit
		var chase := 1.0 if posmod(i - int(clock * 6.0), 3) == 0 else 0.5
		var dead := 0.15 if int(clock * 9.0 + i * 37) % 53 == 0 else 1.0
		n.modulate = Color(1.0, 1.0, 1.0, chase * dead)
		n.z_index = 0
	white.visible = street.phase == "flash" or (street.phase == "escort" and street.t < 0.6)
	white.color = Color(1, 1, 1, minf(1.0, street.t * 4.0) if street.phase == "flash" else 1.0 - street.t / 0.6)
	blind.visible = street.phase == "escort"
	blind.position = street.partner + Vector2(-20, -52)
	bar.text = ""
	if street.brawl != null and street.phase == "escort":
		bar.text = "WANG " + "■".repeat(maxi(0, street.brawl.hp)) + "□".repeat(maxi(0, street.brawl.max_hp - street.brawl.hp))


func _sync() -> void:
	# Whoever you are moving is at logic.jack; the other walks behind.
	var led := street.hero == "wang"
	var wang_at := logic.jack if led else wang_pos
	var wang_go := logic.jack_moving if led else wang_walking
	wang.visible = logic.mode == "foot" if led else not street.partner_hidden
	wang.position = wang_at
	wang.region_rect = Rect2((1 + int(clock * 8.0) % 4 if wang_go else 0) * 128, (logic.jack_dir * 2 if led else wang_dir) * 128, 128, 128)
	wang.z_index = 1 if wang_at.y >= logic.truck.y else 0
	goal.text = Game.objective()
	_sync_street()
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
	jack.position = wang_pos if led else logic.jack
	jack.modulate = Color(0.55, 0.55, 0.7) if led else Color.WHITE
	# Whoever is lower on screen is drawn in front.
	jack.z_index = 1 if logic.jack.y >= logic.truck.y else 0
	truck.z_index = 1 - jack.z_index
	var clip: String = ["north", "east", "south", "west"][logic.jack_dir]
	if led:
		clip = ["north", "east", "east", "east", "south", "west", "west", "west"][wang_dir]
	if jack.animation != clip:
		jack.animation = clip
	if wang_walking if led else logic.jack_moving:
		if not jack.is_playing():
			jack.play()
	else:
		jack.stop()
		jack.frame = 0
	cam.position = _focus()

	if street.phase == "escort":
		place.text = ""
		hint.text = "Z: strike     X: kick" if street.brawl != null and street.brawl.phase == "fight" else "follow the arrows"
	elif logic.mode == "truck":
		place.text = ""
		hint.text = "" if logic.no_exit else "Z: get out"
	elif not logic.near.is_empty():
		var e := logic.near
		place.text = "%s  %s" % [e["id"], e["name"]]
		hint.text = "push toward the door to go in" if logic.rooms.has(e["id"]) else "locked"
	else:
		place.text = ""
		hint.text = "walk into the truck to drive" if not logic.truck_gone and logic.truck_has(logic.jack, 30.0) else ""
