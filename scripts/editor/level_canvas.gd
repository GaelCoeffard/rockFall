class_name LevelCanvas
extends Control
## Grille de l'éditeur de niveaux : affichage (images du jeu), zoom, déplacement et outils de dessin.
##
## Tactile : un doigt applique l'outil choisi ; deux doigts déplacent et zooment (le trait commencé est annulé).
## Souris : clic gauche = outil, clic droit = gomme (case vide), molette = zoom, clic molette = déplacer.

signal edited(before: PackedStringArray)   ## un trait est terminé et a changé la grille (before : avant le trait)
signal picked(ch: String)                  ## pipette : caractère pris sous le doigt
signal hovered(cell: Vector2i)             ## case sous la souris ou le doigt (-1, -1 : hors de la grille)

enum Tool { PENCIL, RECT, FILL, PICK, PAN }

const S := EditorArt.S
const MIN_CELL_PX := 6.0
const MAX_CELL_PX := 180.0

var rows := PackedStringArray()
var brush := ":"
var tool := Tool.PENCIL
var enabled := true            ## false pendant qu'un panneau couvre la grille

var cell_px := 40.0            ## taille d'une case à l'écran
var origin := Vector2.ZERO     ## position de la case (0, 0) dans le contrôle

var _touches := {}             ## index -> position (coordonnées locales)
var _mode := ""                ## "", "stroke", "pan", "pinch", "wait" (attendre que tous les doigts soient levés)
var _before := PackedStringArray()
var _last_cell := Vector2i(-1, -1)
var _rect_from := Vector2i(-1, -1)
var _rect_to := Vector2i(-1, -1)
var _stroke_brush := ""
var _stroke_tool := Tool.PENCIL
var _pinch_dist := 0.0
var _pinch_center := Vector2.ZERO
var _hover := Vector2i(-1, -1)
var _fitted := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func() -> void:
		if not _fitted and size.x > 0 and not rows.is_empty():
			fit())


func grid_size() -> Vector2i:
	return Vector2i(rows[0].length(), rows.size()) if not rows.is_empty() else Vector2i.ZERO


func set_rows(r: PackedStringArray, refit := false) -> void:
	rows = r.duplicate()
	if refit or not _fitted:
		fit()
	queue_redraw()


## Toute la grotte visible, centrée.
func fit() -> void:
	var g := grid_size()
	if g.x == 0 or size.x <= 0 or size.y <= 0:
		return
	_fitted = true
	cell_px = clampf(minf(size.x / g.x, size.y / g.y) * 0.96, MIN_CELL_PX, MAX_CELL_PX)
	origin = (size - Vector2(g) * cell_px) * 0.5
	queue_redraw()


func cell_at(local: Vector2) -> Vector2i:
	var p := (local - origin) / cell_px
	return Vector2i(floori(p.x), floori(p.y))


func in_grid(c: Vector2i) -> bool:
	var g := grid_size()
	return c.x >= 0 and c.y >= 0 and c.x < g.x and c.y < g.y


func char_at(c: Vector2i) -> String:
	return rows[c.y][c.x] if in_grid(c) else ""


## Pose ch en c. Un départ (1 à 4) est unique : l'ancien est remplacé par du vide.
func put(c: Vector2i, ch: String) -> void:
	if not in_grid(c) or char_at(c) == ch:
		return
	if ch in ["1", "2", "3", "4"]:
		for y in rows.size():
			var x := rows[y].find(ch)
			if x >= 0:
				_set_char(Vector2i(x, y), ".")
	_set_char(c, ch)


func _set_char(c: Vector2i, ch: String) -> void:
	var row := rows[c.y]
	rows[c.y] = row.substr(0, c.x) + ch + row.substr(c.x + 1)


# --- Saisie ------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_on_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_on_mouse_motion(event as InputEventMouseMotion)


func _local(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * p


func _inside(local: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(local)


func _on_touch(t: InputEventScreenTouch) -> void:
	var p := _local(t.position)
	if t.pressed:
		if not _inside(p):
			return
		_touches[t.index] = p
		get_viewport().set_input_as_handled()
		if _touches.size() == 1 and _mode == "":
			if tool == Tool.PAN:
				_mode = "pan"
			else:
				_begin_stroke(cell_at(p), brush)
		elif _touches.size() == 2:
			if _mode == "stroke":
				_cancel_stroke()
			_mode = "pinch"
			_start_pinch()
		return
	if not _touches.has(t.index):
		return
	_touches.erase(t.index)
	get_viewport().set_input_as_handled()
	if _mode == "stroke" and _touches.is_empty():
		_end_stroke()
	elif _mode == "pinch":
		_mode = "wait" if not _touches.is_empty() else ""
	elif _touches.is_empty():
		_mode = ""


func _on_drag(d: InputEventScreenDrag) -> void:
	if not _touches.has(d.index):
		return
	var p := _local(d.position)
	var prev: Vector2 = _touches[d.index]
	_touches[d.index] = p
	get_viewport().set_input_as_handled()
	match _mode:
		"pan":
			origin += p - prev
			queue_redraw()
		"pinch":
			_update_pinch()
		"stroke":
			_continue_stroke(cell_at(p))
	_set_hover(cell_at(p))


func _on_mouse_button(b: InputEventMouseButton) -> void:
	var p := _local(b.position)
	match b.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if b.pressed and _inside(p):
				zoom_at(p, 1.15 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
				get_viewport().set_input_as_handled()
		MOUSE_BUTTON_RIGHT:
			if b.pressed and _inside(p) and _mode == "":
				_begin_stroke(cell_at(p), ".", true)
				get_viewport().set_input_as_handled()
			elif not b.pressed and _mode == "stroke" and _touches.is_empty():
				_end_stroke()
		MOUSE_BUTTON_MIDDLE:
			if b.pressed and _inside(p) and _mode == "":
				_mode = "mpan"
				get_viewport().set_input_as_handled()
			elif not b.pressed and _mode == "mpan":
				_mode = ""


func _on_mouse_motion(m: InputEventMouseMotion) -> void:
	var p := _local(m.position)
	if _mode == "mpan":
		origin += m.relative / get_global_transform_with_canvas().get_scale()
		queue_redraw()
	elif _mode == "stroke" and _touches.is_empty() and m.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_continue_stroke(cell_at(p))
	if _inside(p) or _hover != Vector2i(-1, -1):
		_set_hover(cell_at(p) if _inside(p) else Vector2i(-1, -1))


func _set_hover(c: Vector2i) -> void:
	if not in_grid(c):
		c = Vector2i(-1, -1)
	if c != _hover:
		_hover = c
		hovered.emit(c)
		queue_redraw()


func zoom_at(local: Vector2, factor: float) -> void:
	var k := clampf(cell_px * factor, MIN_CELL_PX, MAX_CELL_PX) / cell_px
	origin = local + (origin - local) * k
	cell_px *= k
	queue_redraw()


func _start_pinch() -> void:
	var pts := _touches.values()
	_pinch_dist = maxf(1.0, (pts[0] as Vector2).distance_to(pts[1]))
	_pinch_center = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5


func _update_pinch() -> void:
	var pts := _touches.values()
	if pts.size() < 2:
		return
	var dist := maxf(1.0, (pts[0] as Vector2).distance_to(pts[1]))
	var center := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
	origin += center - _pinch_center
	zoom_at(center, dist / _pinch_dist)
	_pinch_dist = dist
	_pinch_center = center


# --- Outils ------------------------------------------------------------------------------------------------

func _begin_stroke(c: Vector2i, ch: String, force_pencil := false) -> void:
	_mode = "stroke"
	_before = rows.duplicate()
	_stroke_brush = ch
	_last_cell = c
	var t := Tool.PENCIL if force_pencil else tool
	_stroke_tool = t
	match t:
		Tool.PENCIL:
			put(c, ch)
		Tool.RECT:
			_rect_from = c
			_rect_to = c
		Tool.FILL:
			_flood(c, ch)
		Tool.PICK:
			if in_grid(c):
				picked.emit(char_at(c))
	queue_redraw()



func _continue_stroke(c: Vector2i) -> void:
	if c == _last_cell:
		return
	match _stroke_tool:
		Tool.PENCIL:
			for cell in _line(_last_cell, c):
				put(cell, _stroke_brush)
		Tool.RECT:
			_rect_to = c
		Tool.PICK:
			if in_grid(c):
				picked.emit(char_at(c))
	_last_cell = c
	queue_redraw()


func _end_stroke() -> void:
	if _stroke_tool == Tool.RECT and _rect_from != Vector2i(-1, -1):
		var a := Vector2i(mini(_rect_from.x, _rect_to.x), mini(_rect_from.y, _rect_to.y))
		var b := Vector2i(maxi(_rect_from.x, _rect_to.x), maxi(_rect_from.y, _rect_to.y))
		var single := _stroke_brush in ["1", "2", "3", "4"]
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				put(Vector2i(x, y), _stroke_brush)
				if single:
					break
			if single:
				break
	_rect_from = Vector2i(-1, -1)
	_mode = ""
	if rows != _before:
		edited.emit(_before)
	queue_redraw()


func _cancel_stroke() -> void:
	rows = _before.duplicate()
	_rect_from = Vector2i(-1, -1)
	_mode = ""
	queue_redraw()


## Remplit la zone de cases identiques (4 voisins) qui contient c.
func _flood(c: Vector2i, ch: String) -> void:
	if not in_grid(c):
		return
	var target := char_at(c)
	if target == ch:
		return
	if ch in ["1", "2", "3", "4"]:
		put(c, ch)
		return
	var queue: Array[Vector2i] = [c]
	var seen := {c: true}
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		_set_char(p, ch)
		for d in range(1, 5):
			var n: Vector2i = p + Cell.DIR_VECTORS[d]
			if not seen.has(n) and in_grid(n) and char_at(n) == target:
				seen[n] = true
				queue.append(n)


## Cases d'un segment (Bresenham), sans la première.
static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var p := a
	while p != b:
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
		out.append(p)
	return out


# --- Dessin ------------------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05))
	var g := grid_size()
	if g.x == 0:
		return
	var k := cell_px / S
	draw_set_transform(origin, 0.0, Vector2(k, k))
	# Cases visibles seulement.
	var a := cell_at(Vector2.ZERO)
	var b := cell_at(size)
	var x0 := clampi(a.x, 0, g.x)
	var x1 := clampi(b.x + 1, 0, g.x)
	var y0 := clampi(a.y, 0, g.y)
	var y1 := clampi(b.y + 1, 0, g.y)
	for y in range(y0, y1):
		var row := rows[y]
		for x in range(x0, x1):
			EditorArt.draw_cell(self, row[x], Rect2(x * S, y * S, S, S), Vector2i(x, y))
	# Quadrillage, s'il reste lisible.
	if cell_px >= 14.0:
		var col := Color(1, 1, 1, 0.08)
		var w := 1.0 / k
		for x in range(x0, x1 + 1):
			draw_line(Vector2(x * S, y0 * S), Vector2(x * S, y1 * S), col, w)
		for y in range(y0, y1 + 1):
			draw_line(Vector2(x0 * S, y * S), Vector2(x1 * S, y * S), col, w)
	draw_rect(Rect2(Vector2.ZERO, Vector2(g) * S), Color(1.0, 0.72, 0.25, 0.7), false, 2.0 / k)
	# Rectangle en cours.
	if _mode == "stroke" and _stroke_tool == Tool.RECT and _rect_from != Vector2i(-1, -1):
		var ra := Vector2(mini(_rect_from.x, _rect_to.x), mini(_rect_from.y, _rect_to.y))
		var rb := Vector2(maxi(_rect_from.x, _rect_to.x), maxi(_rect_from.y, _rect_to.y)) + Vector2.ONE
		draw_rect(Rect2(ra * S, (rb - ra) * S), Color(1.0, 0.85, 0.3, 0.25))
		draw_rect(Rect2(ra * S, (rb - ra) * S), Color(1.0, 0.85, 0.3), false, 3.0 / k)
	if _hover != Vector2i(-1, -1):
		draw_rect(Rect2(Vector2(_hover) * S, Vector2(S, S)), Color(1, 1, 1, 0.8), false, 2.0 / k)
	draw_set_transform(Vector2.ZERO)
