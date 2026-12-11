class_name ActionButton
extends Control
## Bouton rond tactile (bas droite, CdC §15) avec compteur facultatif. Multitouch : réagit au doigt
## posé dans son cercle, indépendamment du pavé directionnel. Fonctionne aussi à la souris.

signal pressed

var color := Color(0.2, 0.8, 1.0)
var label := ""
var icon: Texture2D = null   ## première vignette de la planche (ArtSet) ; sinon le libellé
var count := -1          ## -1 : pas de compteur
var gadget := 0          ## bouton Gadget (phase 8) : Cell.Gadget porté, dessiné à la place de l'icône
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t != null and t.pressed and is_visible_in_tree() 			and t.position.distance_to(get_global_rect().get_center()) <= size.x * 0.55:
		_flash = 1.0
		Haptics.pulse(Haptics.TAP)
		pressed.emit()
		get_viewport().set_input_as_handled()


func set_gadget(g: int) -> void:
	if g != gadget:
		gadget = g
		if g > 0:
			color = GadgetArt.color(g)
			label = Lang.t(Cell.GADGET_NAMES[g])
		queue_redraw()


func set_count(n: int) -> void:
	if n != count:
		count = n
		queue_redraw()


func _process(delta: float) -> void:
	if gadget == Cell.Gadget.TELEPORT:
		queue_redraw()   # icône animée
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.0)
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	var dim := count == 0
	var a := 1.0 if not dim else 0.45
	# halo lumineux (maquette), fond sombre, anneau à la couleur du gadget
	for k in 4:
		draw_arc(c, r - 2 + k * 3, 0, TAU, 48, Color(color, (0.22 - k * 0.05) * a), 4.0, true)
	draw_circle(c, r - 3, Color(0.04, 0.03, 0.07, 0.8 if not dim else 0.5))
	draw_circle(c, (r - 3) * (0.94 - 0.06 * _flash), Color(color, 0.12 + 0.35 * _flash))
	draw_arc(c, r - 3, 0, TAU, 48, Color(color.lightened(0.2), a), 5.0, true)
	var font := UiKit.bold()
	if gadget > 0:
		GadgetArt.icon(self, gadget, c + Vector2(0, -r * 0.1), r * 1.1, a)
		var fs1 := int(r * 0.24)
		var w1 := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1).x
		draw_string_outline(font, c + Vector2(-w1 * 0.5, r * 0.78), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1, 6, Color(0, 0, 0, a))
		draw_string(font, c + Vector2(-w1 * 0.5, r * 0.78), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1, Color(1, 1, 1, a))
	elif icon != null:
		var s := r * 1.25
		draw_texture_rect_region(icon, Rect2(c - Vector2(s, s) * 0.5 + Vector2(0, -r * 0.06), Vector2(s, s)), ArtSet.region(0),
			Color(1, 1, 1, a))
		var fs0 := int(r * 0.26)
		var w0 := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0).x
		draw_string_outline(font, c + Vector2(-w0 * 0.5, r * 0.78), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, 6,
			Color(0, 0, 0, a))
		draw_string(font, c + Vector2(-w0 * 0.5, r * 0.78), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0, Color(1, 1, 1, a))
	else:
		var fs := int(r * 0.42)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
	if count >= 0:
		var bc := c + Vector2(r * 0.7, -r * 0.7)
		draw_circle(bc, r * 0.28, Color(0.06, 0.04, 0.08))
		draw_arc(bc, r * 0.28, 0, TAU, 24, color, 4.0, true)
		var txt := str(count)
		var bfs := int(r * 0.36)
		var bw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		draw_string(font, bc + Vector2(-bw * 0.5, bfs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Color.WHITE)
