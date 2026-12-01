class_name TouchPad
extends Control
## Pavé directionnel tactile (bas gauche, CdC §15 ; style de la maquette) : directions absolues, pas de
## diagonale, multitouch (seul le doigt posé dans le pavé est suivi). Fonctionne aussi à la souris.
## Pavé flottant (réglage) : invisible au repos ; il apparaît sous le pouce posé n'importe où dans `zone` (tout
## l'écran sous le bandeau, hors boutons), suit le pouce s'il s'éloigne trop, et disparaît au relâcher.

signal direction_changed(dir: int)

const DEAD_ZONE := 0.22   ## fraction du rayon sans direction

var dir: int = Cell.Dir.NONE
var floating := false
var zone := Rect2()      ## zone (coordonnées globales) où un doigt peut amener le pavé flottant
var home := Vector2()    ## position de repos du pavé
var _touch_index := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_index == -1 and is_visible_in_tree():
			if not floating and _contains(t.position):
				_touch_index = t.index
			elif floating and zone.has_point(t.position):
				_touch_index = t.index
				position += t.position - get_global_rect().get_center()
			else:
				return
			_update(t.position)
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _touch_index:
			_touch_index = -1
			_set_dir(Cell.Dir.NONE)
			if floating:
				position = home
				queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_index:
			if floating:
				# le pavé suit le pouce qui s'éloigne, pour que la direction reste franche
				var v := d.position - get_global_rect().get_center()
				var limit := size.x * 0.6
				if v.length() > limit:
					position += v - v.normalized() * limit
			_update(d.position)
			get_viewport().set_input_as_handled()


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


## Visible à l'écran : toujours pour le pavé fixe, seulement pendant un appui pour le pavé flottant.
func shown() -> bool:
	return not floating or _touch_index != -1


func _draw() -> void:
	if not shown():
		return
	var c := size * 0.5
	var r := size.x * 0.5
	var glow := Color(0.2, 0.75, 1.0)
	for k in 5:
		draw_arc(c, r - 2 + k * 3, 0, TAU, 64, Color(glow, 0.24 - k * 0.045), 4.0, true)
	draw_circle(c, r - 3, Color(0.03, 0.06, 0.12, 0.62))
	draw_arc(c, r - 3, 0, TAU, 64, Color(0.45, 0.9, 1.0, 0.95), 5.0, true)
	draw_arc(c, r * 0.62, 0, TAU, 48, Color(glow, 0.25), 2.0, true)
	for d in [Cell.Dir.UP, Cell.Dir.RIGHT, Cell.Dir.DOWN, Cell.Dir.LEFT]:
		var v := Vector2(Cell.DIR_VECTORS[d])
		var side := Vector2(-v.y, v.x)
		var tip := c + v * r * 0.8
		var on: bool = d == dir
		var col := Color(1, 1, 1, 1.0) if on else Color(0.75, 0.92, 1.0, 0.8)
		var pts := PackedVector2Array([tip - v * r * 0.13 + side * r * 0.15, tip, tip - v * r * 0.13 - side * r * 0.15])
		if on:
			draw_polyline(pts, Color(glow, 0.5), 16.0, true)
		draw_polyline(pts, col, 9.0, true)
	# bouton central : suit la direction choisie
	var knob := c + (Vector2(Cell.DIR_VECTORS[dir]) * r * 0.22 if dir != Cell.Dir.NONE else Vector2.ZERO)
	draw_circle(knob, r * 0.25, Color(0.1, 0.45, 0.7, 0.9))
	draw_circle(knob + Vector2(-r * 0.05, -r * 0.06), r * 0.15, Color(0.35, 0.8, 1.0, 0.7))
	draw_arc(knob, r * 0.25, 0, TAU, 32, Color(0.5, 0.9, 1.0), 3.0, true)
