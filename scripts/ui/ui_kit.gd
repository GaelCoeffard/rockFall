class_name UiKit
extends RefCounted
## Style commun des menus provisoires (construits en code, comme dans VoltRiders).
## Les visuels définitifs arrivent en phase 6.

const BG := Color(0.1, 0.06, 0.09)
const PANEL := Color(0.18, 0.11, 0.14, 0.95)
const ACCENT := Color(1.0, 0.72, 0.25)
const TEXT := Color(1, 0.95, 0.88)


static func background(parent: Control) -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)


## Colonne centrée, avec marges, qui occupe l'écran.
static func column(parent: Control, separation: int = 22) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.add_theme_constant_override("margin_top", 70)
	margin.add_theme_constant_override("margin_bottom", 50)
	parent.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	margin.add_child(box)
	return box


static func title(text: String, size: int = 72) -> Label:
	var l := label(text, size, ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func label(text: String, size: int = 30, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 96)
	b.add_theme_font_size_override("font_size", 36)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		var base := ACCENT if primary else Color(0.35, 0.22, 0.2)
		sb.bg_color = base.darkened(0.25 if state == "pressed" else (0.6 if state == "disabled" else 0.0))
		sb.set_corner_radius_all(20)
		sb.border_color = ACCENT if state != "disabled" else Color(0.4, 0.3, 0.25)
		sb.set_border_width_all(3 if state != "focus" else 5)
		if state == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color(0.12, 0.06, 0.04) if primary else TEXT)
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
	return b


## Sélecteur « < valeur > » : options = [[libellé, valeur], ...].
static func selector(caption: String, options: Array, index: int, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var cap := label(caption, 30)
	cap.custom_minimum_size = Vector2(150, 0)
	row.add_child(cap)
	var value := label(str(options[index][0]), 30, ACCENT)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var state := {"i": index}
	var change := func(delta: int) -> void:
		state.i = posmod(state.i + delta, options.size())
		value.text = str(options[state.i][0])
		on_change.call(options[state.i][1])
	var prev := button("<")
	prev.custom_minimum_size = Vector2(90, 80)
	prev.pressed.connect(change.bind(-1))
	var next := button(">")
	next.custom_minimum_size = Vector2(90, 80)
	next.pressed.connect(change.bind(1))
	row.add_child(prev)
	value.custom_minimum_size = Vector2(120, 0)
	row.add_child(value)
	row.add_child(next)
	return row


static func line_edit(text: String, max_length: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = max_length
	e.custom_minimum_size = Vector2(0, 80)
	e.add_theme_font_size_override("font_size", 34)
	return e
