class_name EditorPalette
extends Control
## Palette de l'éditeur : une vignette par case possible (EditorArt.ITEMS), sur autant de lignes que la largeur
## l'exige. Un appui (doigt ou souris) choisit la case à poser.

signal chosen(ch: String)

const MIN_SWATCH := 64.0
const GAP := 6.0

var selected := ":"
var _cols := 9
var _swatch := 72.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_relayout)
	_relayout()


func _relayout() -> void:
	var n := EditorArt.ITEMS.size()
	var w := maxf(size.x, 300.0)
	_cols = clampi(floori((w + GAP) / (MIN_SWATCH + GAP)), 6, n)
	# Lignes équilibrées : la dernière ligne n'est pas presque vide.
	var lines := ceili(float(n) / _cols)
	_cols = ceili(float(n) / lines)
	_swatch = minf(96.0, (w - GAP * (_cols - 1)) / _cols)
	var h := lines * _swatch + (lines - 1) * GAP
	if absf(custom_minimum_size.y - h) > 0.5:
		custom_minimum_size = Vector2(0, h)
	queue_redraw()


func select(ch: String) -> void:
	selected = ch
	queue_redraw()


func _rect(i: int) -> Rect2:
	@warning_ignore("integer_division")
	var line := i / _cols
	var col := i % _cols
	var x0 := (size.x - (_cols * _swatch + (_cols - 1) * GAP)) * 0.5
	return Rect2(x0 + col * (_swatch + GAP), line * (_swatch + GAP), _swatch, _swatch)


func _gui_input(event: InputEvent) -> void:
	var b := event as InputEventMouseButton
	if b == null or not b.pressed or b.button_index != MOUSE_BUTTON_LEFT:
		return
	for i in EditorArt.ITEMS.size():
		if _rect(i).has_point(b.position):
			var ch: String = EditorArt.ITEMS[i][0]
			select(ch)
			chosen.emit(ch)
			accept_event()
			return


func _draw() -> void:
	for i in EditorArt.ITEMS.size():
		var r := _rect(i)
		var ch: String = EditorArt.ITEMS[i][0]
		EditorArt.draw_cell(self, ch, r.grow(-3), Vector2i(i, 0))
		var on := ch == selected
		draw_rect(r, UiKit.ACCENT if on else Color(1, 1, 1, 0.18), false, 5.0 if on else 1.5)
