class_name MainMenu
extends Control
## Page d'accueil (CdC §18, refaite d'après la maquette du 03/12) : décor de mine en haut, paroi rocheuse
## répétée au milieu, sol aux cristaux en bas (HomeBackdrop) ; logo, pseudo avec portrait du mineur,
## panneau « Multijoueur » (créer, rejoindre, hors ligne, éditeur), Aventure solo, Mon mineur, Réglages,
## version et options avancées. Boutons en relief dessinés en StyleBox (BevelStyle) : doré, pierre, vert.

signal offline_requested
signal create_requested
signal join_requested(code: String)
signal advanced_requested
signal settings_requested
signal adventure_requested
signal looks_requested
signal editor_requested

const CREAM := HomeKit.CREAM
const MAX_WIDTH := HomeKit.MAX_WIDTH

var name_edit: LineEdit
var code_edit: LineEdit
var _status: Label
var _avatar: Control
var _logo: TextureRect


func _ready() -> void:
	var box := HomeKit.page(self)
	resized.connect(_fit_width)

	# --- Logo et sous-titre, posés sur le décor de la mine.
	var logo := TextureRect.new()
	_logo = logo
	logo.texture = load("res://assets/ui/home/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 150)
	logo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.size_flags_stretch_ratio = 0.8
	box.add_child(logo)
	box.add_child(_plank("Ruée vers les cristaux"))
	box.add_child(_flex(1.0))

	# --- Pseudo.
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 16)
	_avatar = _make_avatar()
	who.add_child(_avatar)
	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.alignment = BoxContainer.ALIGNMENT_CENTER
	name_col.add_theme_constant_override("separation", 2)
	name_col.add_child(HomeKit.text("Pseudo", 28))
	name_edit = UiKit.line_edit(str(Prefs.get_value("name", "Mineur")), 16)
	name_edit.custom_minimum_size = Vector2(0, 70)
	name_edit.text_changed.connect(func(t: String) -> void: Prefs.set_value("name", t.strip_edges()))
	name_col.add_child(name_edit)
	who.add_child(name_col)
	box.add_child(who)

	# --- Panneau de pierre : multijoueur, puis aventure et personnalisation.
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 14)
	var create := HomeKit.button("Créer un salon", BevelStyle.Kind.GOLD, 104, 190, HomeKit.icon("trio", 1.3, 0.12))
	create.add_theme_font_size_override("font_size", 42)
	create.pressed.connect(func() -> void: create_requested.emit())
	inner.add_child(create)
	var join_row := HomeKit.row()
	code_edit = UiKit.line_edit("", 4)
	code_edit.placeholder_text = "CODE"
	code_edit.custom_minimum_size = Vector2(0, 84)
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_edit.text_changed.connect(func(t: String) -> void:
		var pos := code_edit.caret_column
		code_edit.text = t.to_upper()
		code_edit.caret_column = pos)
	code_edit.text_submitted.connect(func(_t: String) -> void: _join())
	join_row.add_child(code_edit)
	var join := HomeKit.button("Rejoindre", BevelStyle.Kind.GOLD, 84, 66, HomeKit.icon("chain", 0.9))
	join.pressed.connect(_join)
	join_row.add_child(join)
	inner.add_child(join_row)
	var play_row := HomeKit.row()
	var offline := HomeKit.button("Hors ligne", BevelStyle.Kind.STONE, 84, 84, HomeKit.icon("gamepad", 0.95))
	offline.pressed.connect(func() -> void: offline_requested.emit())
	play_row.add_child(offline)
	var editor := HomeKit.button("Éditeur", BevelStyle.Kind.STONE, 84, 84, HomeKit.icon("editor", 1.0))
	editor.pressed.connect(func() -> void: editor_requested.emit())
	play_row.add_child(editor)
	inner.add_child(play_row)
	inner.add_child(HomeKit.separator())
	inner.add_child(_adventure_button())
	var row := HomeKit.row()
	var looks := HomeKit.button("Mon mineur", BevelStyle.Kind.STONE, 84, 92, _draw_my_miner)
	looks.pressed.connect(func() -> void: looks_requested.emit())
	row.add_child(looks)
	var settings := HomeKit.button("Réglages", BevelStyle.Kind.STONE, 84, 70, HomeKit.icon("gear", 0.9))
	settings.pressed.connect(func() -> void: settings_requested.emit())
	row.add_child(settings)
	inner.add_child(row)
	box.add_child(TabbedPanel.new(HomeKit.tab("Multijoueur"), HomeKit.stone_panel(inner)))

	_status = HomeKit.text("", 26, UiKit.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.visible = false
	box.add_child(_status)
	box.add_child(_flex(0.8))

	# --- Bas de page, sur le sol aux cristaux.
	var bottom := HBoxContainer.new()
	var version := HomeKit.text("version %s" % Net.app_version(), 24, Color(0.72, 0.68, 0.78))
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(version)
	var adv := HomeKit.button("Options avancées", BevelStyle.Kind.GOLD, 60, 0, Callable(), 18)
	adv.size_flags_horizontal = Control.SIZE_SHRINK_END
	adv.add_theme_font_size_override("font_size", 24)
	adv.add_theme_constant_override("outline_size", 6)
	adv.pressed.connect(func() -> void: advanced_requested.emit())
	bottom.add_child(adv)
	box.add_child(bottom)
	_fit_width()


func _process(_delta: float) -> void:
	if Looks.selected() != 0:
		_avatar.queue_redraw()   # certains chapeaux sont animés (hélice...)


func player_name() -> String:
	var n := name_edit.text.strip_edges()
	return n if not n.is_empty() else "Mineur"


func set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _join() -> void:
	var code := code_edit.text.strip_edges().to_upper()
	if code.length() != Net.CODE_LENGTH:
		set_status("Entre le code à 4 lettres du salon.")
		return
	join_requested.emit(code)


## Le logo occupe 80 % de la largeur de la colonne.
func _fit_width() -> void:
	_logo.custom_minimum_size.x = minf(size.x, MAX_WIDTH) * 0.8   # le logo laisse voir les lanternes


# ---------------------------------------------------------------- éléments




func _flex(ratio: float) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c








func _adventure_button() -> Button:
	var b := HomeKit.button("", BevelStyle.Kind.GREEN, 104, 120, HomeKit.icon("scroll", 1.2, 0.04))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 120
	line.offset_bottom = -8
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 14)
	var title := HomeKit.text("Aventure solo", 42, CREAM)
	title.add_theme_color_override("font_outline_color", BevelStyle.PALETTES[BevelStyle.Kind.GREEN].outline)
	title.add_theme_constant_override("outline_size", 10)
	line.add_child(title)
	var star := Control.new()
	star.custom_minimum_size = Vector2(46, 46)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.draw.connect(func() -> void: StarRow.draw_star(star, star.size * 0.5, 23.0, true))
	line.add_child(star)
	var count := HomeKit.text("%d / %d" % [Adventure.total_stars(), Adventure.max_stars()], 36, CREAM)
	count.add_theme_color_override("font_outline_color", BevelStyle.PALETTES[BevelStyle.Kind.GREEN].outline)
	count.add_theme_constant_override("outline_size", 10)
	line.add_child(count)
	b.add_child(line)
	b.button_down.connect(func() -> void: line.position.y = 4)
	b.button_up.connect(func() -> void: line.position.y = 0)
	b.pressed.connect(func() -> void: adventure_requested.emit())
	return b


## Planchette de bois sous le logo (StyleBox).
func _plank(t: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.5, 0.27, 0.1)
	sb.border_color = Color(0.22, 0.1, 0.03)
	sb.set_border_width_all(4)
	sb.border_width_top = 3
	sb.border_width_bottom = 7
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(1.0, 0.6, 0.2, 0.25)
	sb.shadow_size = 8
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var l := HomeKit.text(t, 34)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.08, 0.02))
	p.add_child(l)
	return p











## Portrait du joueur (mineur bleu P1 et son chapeau) dans un cadre doré.
func _make_avatar() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(112, 112)
	c.size_flags_vertical = Control.SIZE_SHRINK_END
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.13, 0.36, 0.7)
	frame.border_color = Color(1.0, 0.72, 0.15)
	frame.set_border_width_all(6)
	frame.set_corner_radius_all(22)
	frame.shadow_color = Color(1.0, 0.7, 0.2, 0.4)
	frame.shadow_size = 8
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = Color(0.4, 0.2, 0.02)
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(24)
	rim.set_expand_margin_all(3)
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, c.size)
		c.draw_style_box(frame, r)
		var shine := Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, r.size.y * 0.4))
		c.draw_rect(shine, Color(0.4, 0.7, 1.0, 0.25))
		HomeKit.draw_head(c, 0, Rect2(r.position + Vector2(8, 10), r.size - Vector2(16, 12)), Looks.selected())
		c.draw_style_box(rim, r))
	return c








## « Mon mineur » : le mineur jaune.
func _draw_my_miner(zone: Control) -> void:
	var s := zone.size.y * 1.05
	HomeKit.draw_head(zone, 3, Rect2(Vector2((zone.size.x - s) * 0.5, zone.size.y - s), Vector2(s, s)), -1)
