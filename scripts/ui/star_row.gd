class_name StarRow
extends Control
## Trois étoiles (Aventure, phase 8) : pleines ou vides, dessinées en code.

var filled := 0
var star_size := 48.0


func _init(p_filled: int = 0, p_size: float = 48.0) -> void:
	filled = p_filled
	star_size = p_size
	custom_minimum_size = Vector2(p_size * 3.4, p_size * 1.05)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var gap := star_size * 1.15
	var x0 := size.x * 0.5 - gap
	for i in 3:
		draw_star(self, Vector2(x0 + i * gap, size.y * 0.52), star_size * 0.5, i < filled)


static func draw_star(ci: CanvasItem, c: Vector2, r: float, full: bool) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var rr := r if k % 2 == 0 else r * 0.45
		var a := TAU * k / 10.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, Color(1.0, 0.8, 0.15) if full else Color(0.2, 0.16, 0.22))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(0.5, 0.28, 0.02) if full else Color(0.5, 0.45, 0.5), maxf(2.0, r * 0.1))
