extends Control
## Aventure : flèche clignotante au bord de l'écran, pointée vers la sortie ouverte la plus proche du mineur suivi,
## tant que cette sortie est hors de la zone de jeu visible (sous le bandeau, dans les zones sûres).
## Placée par GameScreen._process() avec update_arrow() ; ne capte aucun appui.

const COLOR := Color(0.5, 1.0, 0.7)          ## même vert que l'éclair d'ouverture de la porte
const OUTLINE := Color(0.03, 0.02, 0.05, 0.9)
const MARGIN := 44.0                          ## distance de la pointe au bord de la zone de jeu
const BLINK_HZ := 2.0
const ARROW_LEN := 64.0
const ARROW_HALF := 40.0

var _exits: Array[Vector2i] = []
var _tip := Vector2.ZERO
var _dir := Vector2.RIGHT
var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## Nouvelle partie : relève les cases de sortie du niveau.
func setup(world: GridWorld) -> void:
	_exits.clear()
	for i in world.terrain.size():
		if world.terrain[i] == Cell.Terrain.EXIT:
			_exits.append(world.cell_of(i))
	visible = false


## target : centre de la sortie à montrer (pixels du monde), null pour cacher la flèche ;
## area : zone de jeu visible à l'écran (pixels de l'interface).
func update_arrow(delta: float, target: Variant, area: Rect2) -> void:
	if target == null:
		visible = false
		return
	var p: Vector2 = get_viewport().get_canvas_transform() * (target as Vector2)
	if area.grow(-8.0).has_point(p):
		visible = false   # la porte se voit : inutile de la montrer
		return
	var inner := area.grow(-MARGIN)
	var c := inner.get_center()
	var d := p - c
	if d.length() < 1.0:
		visible = false
		return
	# Demi-droite du centre vers la sortie, coupée au bord du rectangle intérieur.
	var t := INF
	if d.x != 0.0:
		t = minf(t, (inner.size.x * 0.5) / absf(d.x))
	if d.y != 0.0:
		t = minf(t, (inner.size.y * 0.5) / absf(d.y))
	_tip = c + d * minf(t, 1.0)
	_dir = d.normalized()
	if not visible:
		_time = 0.0
	visible = true
	_time += delta
	queue_redraw()


## Sortie ouverte la plus proche d'une case (ou null si aucune).
func nearest(from: Vector2i, world: GridWorld) -> Variant:
	var best: Variant = null
	var best_d := INF
	for e in _exits:
		if world.terrain_at(e) != Cell.Terrain.EXIT:
			continue
		var dd := Vector2(e - from).length_squared()
		if dd < best_d:
			best_d = dd
			best = e
	return best


func _draw() -> void:
	# Clignotement doux : jamais tout à fait éteinte, pour rester lisible.
	var a := 0.35 + 0.65 * (0.5 + 0.5 * cos(_time * TAU * BLINK_HZ))
	var side := _dir.orthogonal()
	var base := _tip - _dir * ARROW_LEN
	var pts := PackedVector2Array([_tip, base + side * ARROW_HALF, base + _dir * (ARROW_LEN * 0.3),
		base - side * ARROW_HALF])
	var glow := COLOR
	glow.a = 0.3 * a
	draw_circle(_tip - _dir * ARROW_LEN * 0.45, ARROW_LEN * (0.75 + 0.15 * a), glow)
	var fill := COLOR
	fill.a = a
	var line := OUTLINE
	line.a *= a
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, line, 4.0, true)
