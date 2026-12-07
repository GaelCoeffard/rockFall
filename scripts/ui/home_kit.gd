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
const VALUE := Color(1.0, 0.8, 0.2)   ## texte des valeurs réglables
const FREE_SLOT: Texture2D = preload("res://assets/ui/home/icons/free_slot.png")


## Pose le décor (HomeBackdrop) et une colonne centrée sur root ; renvoie la colonne.
static func page(root: Control, separation := 12, header_file := "header.png", animated := false) -> VBoxContainer:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(HomeBackdrop.new(header_file, animated))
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
	# Enfoncement au toucher : le bouton se tasse un peu, puis revient avec un léger rebond.
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	# (le clic sonore est joué pour tous les boutons par SfxPlayer)
	b.button_down.connect(func() -> void: _squash(b, 0.965, 0.05, Tween.TRANS_QUAD))
	b.button_up.connect(func() -> void: _squash(b, 1.0, 0.22, Tween.TRANS_BACK))
	return b


static func _squash(b: Control, k: float, duration: float, trans: Tween.TransitionType) -> void:
	var old: Tween = b.get_meta("squash") if b.has_meta("squash") else null
	if old != null and old.is_valid():
		old.kill()
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(k, k), duration).set_trans(trans).set_ease(Tween.EASE_OUT)
	b.set_meta("squash", tw)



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
static func draw_head(ci: CanvasItem, color: int, dest: Rect2, look := -1, skin := 0) -> void:
	ci.draw_texture_rect_region(MinerSkins.skin_texture(color, skin), dest, MinerSkins.region_from_old(HEAD))
	if look > 0 and MinerSkins.allows_hats(skin):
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


## Fond sombre à coins coupés (cases de valeur, lignes de mineurs).
static func inset(bg: Color, radius := 14, margin_left := 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.3, 0.29, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 1
	sb.content_margin_left = margin_left
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


## Ligne de réglage : [icône] libellé  < valeur >  (sans flèches si on ne peut pas changer la valeur).
## options = [[libellé, valeur], ...].
static func selector(caption: String, icon_name: String, options: Array, index: int, on_change: Callable,
		editable := true, cap_w := 0.0, h := 52.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", inset(Color(0.09, 0.08, 0.13, 0.7), 14, 12))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	panel.add_child(line)
	if icon_name != "":
		var ic := TextureRect.new()
		ic.texture = load(ICONS + icon_name + ".png")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(56, 52)
		line.add_child(ic)
	var cap := text(caption, 30)
	cap.custom_minimum_size = Vector2(cap_w if cap_w > 0.0 else (150.0 if icon_name == "" else 120.0), 0)
	cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(cap)
	var value_box := PanelContainer.new()
	value_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_box.custom_minimum_size = Vector2(0, h)
	value_box.add_theme_stylebox_override("panel", inset(Color(0.05, 0.04, 0.08, 0.95), 14, 8))
	var value := text(str(options[index][0]), 28, VALUE)
	value.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value_box.add_child(value)
	if not editable:
		line.add_child(value_box)
		return panel
	var state := {"i": index}
	var change := func(delta: int) -> void:
		state.i = posmod(state.i + delta, options.size())
		value.text = str(options[state.i][0])
		on_change.call(options[state.i][1])
	for d in [-1, 1]:
		var arrow := button("<" if d < 0 else ">", BevelStyle.Kind.GOLD, h, 0.0, Callable(), 14)
		arrow.custom_minimum_size.x = 70
		arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		arrow.add_theme_font_size_override("font_size", 30)
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := arrow.get_theme_stylebox(st) as StyleBox
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_top = 0
			sb.content_margin_bottom = 6   # la hauteur suit h, pas la police
		arrow.pressed.connect(change.bind(d))
		line.add_child(arrow)
		if d < 0:
			line.add_child(value_box)
	return panel


## Plaque de pierre du titre, posée sur le décor de la mine (pioches + titre).
static func title_plate(t: String, icon_name := "pickaxes") -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := BevelStyle.make(BevelStyle.Kind.STONE, "normal", 20, 28)
	sb.content_margin_right = 48
	sb.content_margin_top = 6
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	var pick := TextureRect.new()
	pick.texture = load(ICONS + icon_name + ".png")
	pick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pick.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pick.custom_minimum_size = Vector2(84, 66)
	line.add_child(pick)
	var l := text(t, 56)
	l.add_theme_constant_override("outline_size", 12)
	line.add_child(l)
	p.add_child(line)
	var wrap := MarginContainer.new()   # un peu d'air sous les chaînes des lanternes
	wrap.add_theme_constant_override("margin_top", 8)
	wrap.add_theme_constant_override("margin_bottom", 2)
	wrap.add_child(p)
	return wrap


## Avatar d'une place : cadre doré à coins coupés et buste du mineur ; look < 0 : place libre.
static func draw_avatar(c: Control, i: int, look: int) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	if look < 0:   # silhouette dans un cercle pointillé
		c.draw_circle(r.get_center(), r.size.x * 0.42, Color(0.07, 0.06, 0.1, 0.8))
		c.draw_texture_rect(FREE_SLOT, r.grow(-3), false)
		return
	var frame := StyleBoxFlat.new()
	frame.bg_color = GameConfig.PLAYER_COLORS[i % GameConfig.PLAYER_COLORS.size()].darkened(0.35)
	frame.border_color = Color(1.0, 0.72, 0.15)
	frame.set_border_width_all(5)
	frame.set_corner_radius_all(int(r.size.x * 0.3))
	frame.corner_detail = 1
	frame.shadow_color = Color(1.0, 0.7, 0.2, 0.35)
	frame.shadow_size = 6
	c.draw_style_box(frame, r)
	draw_head(c, i % 4, Rect2(r.position + Vector2(7, 8), r.size - Vector2(14, 12)), look)
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = Color(0.4, 0.2, 0.02)
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(int(r.size.x * 0.3) + 2)
	rim.corner_detail = 1
	rim.set_expand_margin_all(2)
	c.draw_style_box(rim, r)
