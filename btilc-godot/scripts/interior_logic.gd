class_name InteriorLogic
extends RefCounted
## Stand-in for what is behind a door: one flat room, side on, so the door, the side
## sprite sheet and the way back out can all be exercised. The real interiors are not designed yet.

const FLOOR_Y := 430.0
const LEFT := 40.0
const RIGHT := 920.0
const SPEED := 260.0
const JUMP := 620.0
const GRAVITY := 1700.0

var pos := Vector2(120, FLOOR_Y)
var vel := Vector2.ZERO
var facing := 1
var clip := "idle"
var lock := 0.0          # seconds left of a punch or kick
var left_room := false


func on_floor() -> bool:
	return pos.y >= FLOOR_Y


## One tick. inp is {"x", "y", "action", "alt", "jump", "jump_held"}. Returns true once Jack has walked out.
func step(delta: float, inp: Dictionary) -> bool:
	var x: float = inp.get("x", 0.0)
	var down: bool = inp.get("y", 0.0) > 0.0
	if lock > 0.0:
		lock -= delta
		vel.x = 0.0
	else:
		var duck := down and on_floor()
		vel.x = 0.0 if duck else x * SPEED
		if x != 0.0:
			facing = 1 if x > 0 else -1
		if inp.get("jump", false) and on_floor() and not duck:
			vel.y = -JUMP
		if on_floor() and inp.get("action", false):
			clip = "punch"
			lock = 0.5
		elif on_floor() and inp.get("alt", false):
			clip = "kick"
			lock = 0.6
		elif not on_floor() or vel.y < 0.0:
			clip = "jump"
		elif duck:
			clip = "duck"
		elif x != 0.0:
			clip = "run"
		else:
			clip = "idle"
	if not inp.get("jump_held", false) and vel.y < -220.0:
		vel.y = -220.0  # let go early for a short hop
	vel.y += GRAVITY * delta
	pos += vel * delta
	if pos.y >= FLOOR_Y:
		pos.y = FLOOR_Y
		vel.y = 0.0
	pos.x = minf(pos.x, RIGHT)
	if pos.x <= LEFT and x < 0.0:
		left_room = true
	pos.x = maxf(pos.x, LEFT)
	return left_room
