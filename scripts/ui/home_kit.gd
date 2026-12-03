class_name HomeKit
extends RefCounted
## Éléments communs des pages au style de l'accueil (accueil, salon) : page avec le décor de la mine,
## textes à contour, boutons en relief à coins coupés (BevelStyle) avec illustration, panneaux de pierre
## avec onglet, bustes des mineurs.

const MAX_WIDTH := 720.0      ## largeur maximale de la colonne (écrans larges sur PC)
const SIDE := 22              ## marge latérale minimale
const HEAD := Rect2(22, 4, 84, 84)   ## buste du mineur dans la 1re image de sa planche (128 px)
const CREAM := Color(1.0, 0.97, 0.9)
const ICONS := "res://assets/ui/home/icons/"


## Pose le décor (HomeBackdrop) et une colonne centrée sur root ; renvoie la colonne.
static func page(root: Control, separation := 12) -> VBoxContainer:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(HomeBackdrop.new())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(margin)
	var fit := func() -> void:
		var inset := SafeArea.insets(root.get_viewport()) if root.is_inside_tree() else Rect2()
		var extra := maxf(0.0, (root.size.x - MAX_WIDTH) * 0.5)
		margin.add_theme_constant_override("margin_left", SIDE + int(inset.position.x + extra))
		margin.add_theme_constant_override("margin_right", SIDE + int(inset.size.x + extra))
		margin.add_theme_constant_override("margin_top", 14 + int(inset.position.y))
		margin.add_theme_constant_override("margin_bottom", 18 + int(inset.size.y))
	root.resized.connect(fit)
	fit.call()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	margin.add_child(box)
	return box


## Espace extensible horizontal (pousse la suite d'une ligne à droite).
static func flex_h() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func flex(ratio := 1.0) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c


static func text(t: String, font_size: int, color: Color = CREAM) -> Label:
	var l := UiKit.label(t, font_size, color)
	l.add_theme_font_override("font", UiKit.bold())
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", 8)
	return l


static func row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 16)
	return r


## Bouton en relief. icon_w > 0 : zone à gauche où icon_draw(zone) dessine une illustration.
static func button(t: String, kind: BevelStyle.Kind, height: float, icon_w := 0.0, icon_draw := Callable(),
		radius := 22) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", UiKit.bold())
	b.add_theme_font_size_override("font_size", 36)
	var left := 26.0 + icon_w
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, BevelStyle.make(kind, state, radius, left))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(3)
	focus.border_color = Color(1, 0.97, 0.75, 0.9)
	focus.set_corner_radius_all(radius + 2)
	focus.corner_detail = 1
	focus.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus", focus)
	var outline: Color = BevelStyle.PALETTES[kind].outline
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, CREAM)
	b.add_theme_color_override("font_disabled_color", Color(0.7, 0.7, 0.7))
	b.add_theme_color_override("font_outline_color", outline)
	b.add_theme_constant_override("outline_size", 10)
	if icon_w > 0.0 and icon_draw.is_valid():
		var zone := Control.new()
		zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.anchor_bottom = 1.0
		zone.offset_left = 10
		zone.offset_right = 10 + icon_w
		zone.offset_bottom = -9
		zone.draw.connect(func() -> void: icon_draw.call(zone))
		b.add_child(zone)
		b.button_down.connect(func() -> void: zone.position.y = 4)
		b.button_up.connect(func() -> void: zone.position.y = 0)
	return b


static func tab(t: String, icon_name := "pickaxes") -> PanelContainer:
	var p := PanelContainer.new()
	var sb := BevelStyle.make(BevelStyle.Kind.STONE, "normal", 16, 34)
	sb.content_margin_right = 34
	sb.content_margin_top = 4
	sb.content_margin_bottom = 12
	sb.content_margin_left = 20
	p.add_theme_stylebox_override("panel", sb)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var pick := TextureRect.new()
	pick.texture = load(ICONS + icon_name + ".png")
	pick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pick.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pick.custom_minimum_size = Vector2(62, 50)
	if icon_name != "":
		line.add_child(pick)
	line.add_child(text(t, 34))
	p.add_child(line)
	return p


static func stone_panel(content: Control, top := 46) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.12, 0.18, 0.9)
	sb.border_color = Color(0.38, 0.37, 0.48)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(18)
	sb.corner_detail = 1
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = top
	sb.content_margin_bottom = 22
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(content)
	return p


static func separator() -> HSeparator:
	var s := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(0.42, 0.41, 0.52, 0.8)
	line.thickness = 3
	line.grow_begin = -6
	line.grow_end = -6
	s.add_theme_stylebox_override("separator", line)
	s.add_theme_constant_override("separation", 12)
	return s


## Buste du mineur color (0 bleu, 1 rouge, 2 vert, 3 jaune) dans dest, avec le chapeau look (-1 : aucun).
static func draw_head(ci: CanvasItem, color: int, dest: Rect2, look := -1) -> void:
	ci.draw_texture_rect_region(ArtSet.get_set().miners[color], dest, HEAD)
	if look > 0:
		var k := dest.size.x / HEAD.size.x
		var top := dest.position + Vector2((64 - HEAD.position.x) * k, (6 - HEAD.position.y) * k)
		Looks.draw(ci, look, top, 128.0 * k / 1.2)


## Illustration (assets/ui/home/icons/name.png) pour la zone d'icône d'un bouton : ajustée à la zone sans la
## déformer, agrandie de scale (elle peut déborder du bouton) et remontée de lift (part de la hauteur).
static func icon(name: String, scale := 1.0, lift := 0.0) -> Callable:
	var tex: Texture2D = load(ICONS + name + ".png")
	return func(zone: Control) -> void:
		var ts := tex.get_size()
		var k := minf(zone.size.x / ts.x, zone.size.y / ts.y) * scale
		var d := ts * k
		var pos := Vector2((zone.size.x - d.x) * 0.5, (zone.size.y - d.y) * 0.5 - zone.size.y * lift)
		zone.draw_texture_rect(tex, Rect2(pos, d), false)
