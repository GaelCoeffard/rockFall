class_name PauseMenu
extends Control
## Menu ouvert pendant la partie (bouton pause du bandeau, Échap ou retour Android), au style de l'accueil :
## Reprendre, Recommencer le niveau (Aventure, Tutoriel et essai depuis l'éditeur) et Abandonner (retour à
## l'écran d'où vient la partie). GameScreen met la partie en pause en solo ; en ligne elle continue.

signal resume_requested
signal restart_requested
signal quit_requested

const WIDTH := 600.0


## title : nom du niveau ; online : la partie continue (texte d'avertissement, pas de pause) ;
## can_restart : bouton « Recommencer le niveau » ; quit_text : libellé du bouton d'abandon.
func _init(title: String, online: bool, can_restart: bool, quit_text := "") -> void:
	name = "PauseMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # la partie derrière ne reçoit plus les clics
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = WIDTH
	col.add_theme_constant_override("separation", 0)
	center.add_child(col)
	resized.connect(func() -> void: col.custom_minimum_size.x = minf(WIDTH, size.x - HomeKit.SIDE * 2))

	var plate := HomeKit.title_plate(Lang.t("Menu") if online else Lang.t("Pause"))
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.z_index = 1
	col.add_child(plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	var panel := HomeKit.stone_panel(box, 40)
	col.add_child(panel)
	plate.add_theme_constant_override("margin_bottom", -26)   # la plaque mord sur le panneau
	if title != "":
		var t := HomeKit.text(title, 32, HomeKit.VALUE)
		t.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(t)
	if online:
		var hint := HomeKit.text(Lang.t("La partie continue pendant que ce menu est ouvert."), 24, Color(0.85, 0.83, 0.92))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(hint)
	box.add_child(HomeKit.separator())
	var resume := _button(Lang.t("Reprendre"), BevelStyle.Kind.GREEN, "play")
	resume.name = "Resume"
	resume.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(resume)
	if can_restart:
		var restart := _button(Lang.t("Recommencer le niveau"), BevelStyle.Kind.GOLD, "restart")
		restart.name = "Restart"
		restart.pressed.connect(func() -> void: restart_requested.emit())
		box.add_child(restart)
	var quit := _button(quit_text if quit_text != "" else Lang.t("Abandonner"), BevelStyle.Kind.STONE, "back")
	quit.name = "Quit"
	quit.pressed.connect(func() -> void: quit_requested.emit())
	box.add_child(quit)
	if not DisplayServer.is_touchscreen_available():
		resume.grab_focus.call_deferred()   # clavier : Entrée reprend (Échap aussi, via GameScreen)


func _button(t: String, kind: BevelStyle.Kind, pictogram: String) -> Button:
	var b := HomeKit.button(t, kind, 84)
	b.add_theme_font_size_override("font_size", 34)
	for st in ["normal", "hover", "pressed", "disabled"]:
		(b.get_theme_stylebox(st) as StyleBox).content_margin_left = 64   # place du pictogramme, texte centré
	b.add_child(AdventureMenu._ButtonIcon.new(b, pictogram, kind))
	return b


## Bouton pause du bandeau : carré de pierre en relief, deux barres dessinées en code.
static func pause_button() -> Button:
	var b := HomeKit.button("", BevelStyle.Kind.STONE, 64, 0.0, Callable(), 14)
	b.name = "PauseButton"
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(64, 64)
	b.size = Vector2(64, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = Lang.t("Menu (Échap)")
	var bars := Control.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.offset_bottom = -7
	bars.draw.connect(func() -> void:
		var c := bars.size * 0.5
		for dx: float in [-9.0, 9.0]:
			var r := Rect2(c + Vector2(dx - 5, -13), Vector2(10, 26))
			bars.draw_rect(r.grow(3), Color(0.08, 0.07, 0.12))
			bars.draw_rect(r, HomeKit.CREAM))
	b.button_down.connect(func() -> void: bars.position.y = 4)
	b.button_up.connect(func() -> void: bars.position.y = 0)
	b.add_child(bars)
	return b
