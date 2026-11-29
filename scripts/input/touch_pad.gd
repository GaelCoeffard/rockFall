class_name TouchPad
extends Control
## Pavé directionnel tactile provisoire (bas gauche, CdC §15) : directions absolues, pas de
## diagonale, multitouch (seul le doigt posé dans le pavé est suivi). Fonctionne aussi à la souris.

signal direction_changed(dir: int)

const DEAD_ZONE := 0.22   ## fraction du rayon sans direction

var dir: int = Cell.Dir.NONE
var _touch_index := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_index == -1 and _contains(t.position):
			_touch_index = t.index
			_update(t.position)
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _touch_index:
			_touch_index = -1
			_set_dir(Cell.Dir.NONE)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_index:
			_update(d.position)


func _contains(p: Vector2) -> bool:
	var center := get_global_rect().get_center()
	return p.distance_to(center) <= size.x * 0.6


func _update(p: Vector2) -> void:
	var v := p - get_global_rect().get_center()
	var radius := size.x * 0.5
	if v.length() < radius * DEAD_ZONE:
		_set_dir(Cell.Dir.NONE)
	elif absf(v.x) > absf(v.y):
		_set_dir(Cell.Dir.RIGHT if v.x > 0 else Cell.Dir.LEFT)
	else:
		_set_dir(Cell.Dir.DOWN if v.y > 0 else Cell.Dir.UP)


func _set_dir(d: int) -> void:
	if d == dir:
		return
	dir = d
	direction_changed.emit(d)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	draw_circle(c, r, Color(0.05, 0.1, 0.15, 0.55))
	draw_arc(c, r, 0, TAU, 48, Color(0.2, 0.8, 1.0, 0.9), 4.0, true)
	for d in [Cell.Dir.UP, Cell.Dir.RIGHT, Cell.Dir.DOWN, Cell.Dir.LEFT]:
		var v := Vector2(Cell.DIR_VECTORS[d])
		var tip := c + v * r * 0.78
		var side := Vector2(-v.y, v.x) * r * 0.16
		var base := c + v * r * 0.52
		var col := Color(1, 1, 1, 0.95) if d == dir else Color(0.75, 0.9, 1.0, 0.6)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), col)
	draw_circle(c, r * 0.2, Color(0.2, 0.8, 1.0, 0.35))
