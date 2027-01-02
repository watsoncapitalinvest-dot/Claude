class_name Trail
extends RefCounted
## Where someone has walked, so that whoever follows him walks the same way round the furniture.

var pts: Array[Vector2] = []


func reset(p: Vector2) -> void:
	pts = [p]


func push(p: Vector2) -> void:
	if pts.is_empty() or pts[-1].distance_to(p) >= 2.0:
		pts.append(p)
		if pts.size() > 80:
			pts.pop_front()


## The point this far back along the way he came.
func at(back: float) -> Vector2:
	var left := back
	for i in range(pts.size() - 1, 0, -1):
		var d := pts[i].distance_to(pts[i - 1])
		if d >= left:
			return pts[i].lerp(pts[i - 1], left / d)
		left -= d
	return pts[0]
