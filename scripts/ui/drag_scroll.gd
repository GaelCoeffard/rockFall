extends Node
## Défilement au doigt (07/12) : glisser n'importe où dans un ScrollContainer le fait défiler, même en partant
## d'un bouton (vignettes du profil). À ajouter comme enfant du ScrollContainer :
##   scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())
## Au-delà de DEADZONE pixels, le geste devient un défilement : le bouton touché est relâché sans être activé.
## Les événements souris suffisent : le toucher est converti en souris (réglage par défaut de Godot), et la
## souris du PC marche de la même façon.

const DEADZONE := 14.0

var _scroll: ScrollContainer
var _down := false
var _dragging := false
var _start := Vector2.ZERO
var _start_scroll := 0
var _pressed: Control   ## contrôle sous le doigt au début du geste


func _ready() -> void:
	_scroll = get_parent() as ScrollContainer


func _input(event: InputEvent) -> void:
	if _scroll == null or not _scroll.is_visible_in_tree():
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_down = _scroll.get_global_rect().has_point(mb.global_position)
			_dragging = false
			_start = mb.global_position
			_start_scroll = _scroll.scroll_vertical
			_pressed = get_viewport().gui_get_hovered_control()
		elif _down:
			_down = false
			if _dragging:
				_dragging = false
				get_viewport().set_input_as_handled()   # pas de clic en fin de glissé
	elif event is InputEventMouseMotion and _down:
		var pos := (event as InputEventMouseMotion).global_position
		if not _dragging and absf(pos.y - _start.y) > DEADZONE:
			_dragging = true
			_cancel_press()
		if _dragging:
			_scroll.scroll_vertical = _start_scroll - int(pos.y - _start.y)
			get_viewport().set_input_as_handled()


## Relâche le bouton appuyé au début du geste, sans l'activer (désactiver un bouton annule son appui).
func _cancel_press() -> void:
	var c := _pressed
	while c != null and not c is BaseButton:
		c = c.get_parent() as Control
	if c is BaseButton:
		var b := c as BaseButton
		if not b.disabled:
			b.disabled = true
			b.disabled = false
			b.button_up.emit()
