class_name RoomLogic
extends RefCounted
## The rules inside one top-down room, with no nodes in it.
## Coordinates are the room painting's own pixels (768 x 512, origin top left).
## Where Jack can stand comes from masks/rooms/<id>.png, which tools/build_rooms.py
## makes from a floor plan read off each painting.

var id := ""
var info: Dictionary = {}
var w := 0
var h := 0
var floor_mask := PackedByteArray()
var pos := Vector2.ZERO
var dir := 0                  # 0 up, 1 right, 2 down, 3 left
var moving := false
var near: Dictionary = {}     # the marked feature Jack is standing by, if any

var _half := Vector2(7, 5)
var _speed := 120.0
var _threshold := Vector2.ZERO


static func open(room_id: String) -> RoomLogic:
	var all: Dictionary = (load("res://data/rooms.json") as JSON).data
	var r := RoomLogic.new()
	var tex: Texture2D = load("res://" + all["rooms"][room_id]["mask"])
	r.setup(room_id, all, tex.get_image())
	return r


func setup(room_id: String, all: Dictionary, mask: Image) -> void:
	id = room_id
	info = all["rooms"][room_id]
	_half = Vector2(all["foot_half"][0], all["foot_half"][1])
	_speed = all["speed"]
	if mask.is_compressed():
		mask.decompress()
	mask.convert(Image.FORMAT_L8)
	w = mask.get_width()
	h = mask.get_height()
	var raw := mask.get_data()
	floor_mask.resize(w * h)
	for i in w * h:
		floor_mask[i] = 1 if raw[i] > 127 else 0
	_threshold = Vector2(info["threshold"]["x"], info["threshold"]["y"])
	pos = Vector2(info["entry"][0], info["entry"][1])
	dir = 0


func _bit(x: float, y: float) -> bool:
	var ix := int(floor(x))
	var iy := int(floor(y))
	return ix >= 0 and iy >= 0 and ix < w and iy < h and floor_mask[iy * w + ix] == 1


func foot_ok(p: Vector2) -> bool:
	return _bit(p.x - _half.x, p.y - _half.y) and _bit(p.x + _half.x, p.y - _half.y) \
		and _bit(p.x - _half.x, p.y + _half.y) and _bit(p.x + _half.x, p.y + _half.y)


## Standing in the doorway, as far out as the room goes.
func at_threshold() -> bool:
	return pos.y >= _threshold.y - 10.0 and absf(pos.x - _threshold.x) <= 60.0


## One tick. inp is {"x", "y"}. Returns true once Jack has walked out of the door he came in by.
func step(delta: float, inp: Dictionary) -> bool:
	var v := Vector2(inp.get("x", 0.0), inp.get("y", 0.0))
	moving = false
	if v != Vector2.ZERO:
		if absf(v.x) > absf(v.y):
			dir = 1 if v.x > 0 else 3
		elif v.y != 0:
			dir = 2 if v.y > 0 else 0
		var m: Vector2 = v.limit_length(1.0) * _speed * delta
		if m.x != 0 and foot_ok(pos + Vector2(m.x, 0)):
			pos.x += m.x
			moving = true
		if m.y != 0 and foot_ok(pos + Vector2(0, m.y)):
			pos.y += m.y
			moving = true
	near = {}
	for mk in info["marks"]:
		# markers sit on the furniture itself, so "by it" is as near as the floor gets, and a bit
		if pos.distance_to(Vector2(mk["x"], mk["y"])) <= float(mk["nearest_floor"]) + 34.0:
			near = mk
			break
	return v.y > 0.0 and at_threshold()
