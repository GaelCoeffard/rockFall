class_name ActionButton
extends Control
## Bouton rond tactile (bas droite, CdC §15) avec compteur facultatif. Multitouch : réagit au doigt
## posé dans son cercle, indépendamment du pavé directionnel. Fonctionne aussi à la souris.

signal pressed

var color := Color(0.2, 0.8, 1.0)
var label := ""
var count := -1          ## -1 : pas de compteur
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t != null and t.pressed and t.position.distance_to(get_global_rect().get_center()) <= size.x * 0.5:
		_flash = 1.0
		pressed.emit()
		get_viewport().set_input_as_handled()


func set_count(n: int) -> void:
	if n != count:
		count = n
		queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.0)
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	var dim := count == 0
	draw_circle(c, r, Color(color.darkened(0.6), 0.75 if not dim else 0.4))
	draw_circle(c, r * (0.92 - 0.06 * _flash), Color(color, 0.25 + 0.4 * _flash))
	draw_arc(c, r, 0, TAU, 48, Color(color, 1.0 if not dim else 0.4), 5.0, true)
	var font := ThemeDB.fallback_font
	var fs := int(r * 0.42)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 1.0 if not dim else 0.5))
	if count >= 0:
		var bc := c + Vector2(r * 0.72, -r * 0.72)
		draw_circle(bc, r * 0.3, Color(0.08, 0.06, 0.1))
		draw_arc(bc, r * 0.3, 0, TAU, 24, color, 3.0, true)
		var txt := str(count)
		var bfs := int(r * 0.34)
		var bw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		draw_string(font, bc + Vector2(-bw * 0.5, bfs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Color.WHITE)
