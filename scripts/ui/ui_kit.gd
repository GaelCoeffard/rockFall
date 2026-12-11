class_name UiKit
extends RefCounted
## Style commun des menus (construits en code, comme dans VoltRiders) : direction artistique de la phase 6,
## d'après la maquette (fond de grotte, boutons dorés, police arrondie Fredoka, licence OFL).

const BG := Color(0.1, 0.06, 0.09)
const PANEL := Color(0.1, 0.07, 0.12, 0.92)
const ACCENT := Color(1.0, 0.72, 0.25)
const TEXT := Color(1, 0.95, 0.88)
const FONT := "res://assets/fonts/Fredoka-500.ttf"
const FONT_BOLD := "res://assets/fonts/Fredoka-700.ttf"
const LOGO := "res://assets/ui/logo.png"

static var _bold: Font


## Police du jeu pour toute l'interface et les textes dessinés en code (à appeler une fois au démarrage).
static func apply_theme(window: Window) -> void:
	var font: Font = load(FONT)
	ThemeDB.fallback_font = font
	var theme := Theme.new()
	theme.default_font = font
	window.theme = theme


static func bold() -> Font:
	if _bold == null:
		_bold = load(FONT_BOLD)
	return _bold


## Fond des menus : la roche de la grotte, assombrie vers le bas.
static func background(parent: Control) -> void:
	var base := ColorRect.new()
	base.color = BG
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(base)
	var rock := TextureRect.new()
	rock.texture = load("res://assets/sprites/cave_bg_16.png")
	rock.stretch_mode = TextureRect.STRETCH_TILE
	rock.modulate = Color(1.15, 1.05, 1.1)
	rock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(rock)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0, 0, 0, 0.65))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(shade)


## Logo du jeu, centré.
static func logo(height: float = 260.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(LOGO)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(0, height)
	return t


## Cadre arrondi à bord lumineux (panneaux, cartes, résultats).
static func panel_style(border: Color = ACCENT, radius: int = 22) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = border
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(24)
	sb.shadow_color = Color(border, 0.35)
	sb.shadow_size = 10
	return sb


## Colonne centrée, avec marges, qui occupe l'écran.
static func column(parent: Control, separation: int = 22) -> VBoxContainer:
	var margin := safe_margin(parent, 48, 70, 50)
	parent.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	margin.add_child(box)
	return box


## Conteneur plein écran avec des marges, agrandies par les zones sûres (encoche, barre de gestes).
static func safe_margin(parent: Control, side: int, top: int, bottom: int) -> MarginContainer:
	var inset := SafeArea.insets(parent.get_viewport()) if parent.is_inside_tree() else Rect2()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", side + int(inset.position.x))
	margin.add_theme_constant_override("margin_right", side + int(inset.size.x))
	margin.add_theme_constant_override("margin_top", top + int(inset.position.y))
	margin.add_theme_constant_override("margin_bottom", bottom + int(inset.size.y))
	return margin


static func title(text: String, size: int = 72) -> Label:
	var l := label(text, size, ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", bold())
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	l.add_theme_constant_override("outline_size", 12)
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
	b.add_theme_font_override("font", bold())
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		var base := Color(1.0, 0.68, 0.18) if primary else Color(0.16, 0.11, 0.16, 0.92)
		sb.bg_color = base.darkened(0.25 if state == "pressed" else (0.5 if state == "disabled" else 0.0))
		if state == "hover":
			sb.bg_color = base.lightened(0.08)
		sb.set_corner_radius_all(26)
		sb.border_color = Color(1.0, 0.85, 0.4) if primary else ACCENT
		if state == "disabled":
			sb.border_color = Color(0.4, 0.3, 0.25)
		sb.set_border_width_all(3 if state != "focus" else 5)
		sb.border_width_bottom = 8 if state != "pressed" and state != "focus" else 3
		if primary and state != "focus":
			sb.border_color = Color(0.65, 0.32, 0.05)
		if state != "focus":
			sb.shadow_color = Color(1.0, 0.7, 0.2, 0.25 if primary else 0.12)
			sb.shadow_size = 8
		if state == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = Color(1, 0.95, 0.7)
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
	var value := label(Lang.t(str(options[index][0])), 30, ACCENT)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var state := {"i": index}
	var change := func(delta: int) -> void:
		state.i = posmod(state.i + delta, options.size())
		value.text = Lang.t(str(options[state.i][0]))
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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.07, 0.9)
	sb.border_color = Color(0.2, 0.7, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	e.add_theme_stylebox_override("normal", sb)
	var focus := sb.duplicate() as StyleBoxFlat
	focus.border_color = Color(0.5, 0.9, 1.0)
	focus.shadow_color = Color(0.2, 0.7, 1.0, 0.4)
	focus.shadow_size = 8
	e.add_theme_stylebox_override("focus", focus)
	return e
