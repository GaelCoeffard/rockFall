class_name MainMenu
extends Control
## Page d'accueil (CdC §18, refaite d'après la maquette du 03/12) : décor de mine en haut, paroi rocheuse
## répétée au milieu, sol aux cristaux en bas (HomeBackdrop) ; logo, pseudo avec portrait du mineur,
## panneau « Multijoueur » (créer, rejoindre), Solo (Aventure ou partie libre), éditeur et Réglages,
## version et options avancées. Le portrait (avec son petit crayon) ouvre le profil (ProfileMenu). Boutons en relief dessinés en StyleBox (BevelStyle) : doré, pierre, vert.

signal create_requested
signal join_requested(code: String)
signal advanced_requested
signal settings_requested
signal solo_requested
signal profile_requested
signal editor_requested

const CREAM := HomeKit.CREAM
const MAX_WIDTH := HomeKit.MAX_WIDTH

var name_edit: LineEdit
var code_edit: LineEdit
var _status: Label
var _avatar: Button
var _logo: TextureRect
var _logo_fx: LogoFx
var _who: Control
var _panel: Control
var _bottom: Control
var _intro_items: Array[Control] = []   ## boutons qui apparaissent l'un après l'autre (animation d'arrivée)
var _t := 0.0
var _lamp := -1.0         ## âge de l'éclat de la lampe frontale de l'avatar (< 0 : aucun)
var _next_lamp := 2.0

static var _intro_played := false   ## l'animation d'arrivée ne joue qu'au lancement du jeu


func _ready() -> void:
	var box := HomeKit.page(self, 12, "header.png", true)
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
	logo.size_flags_stretch_ratio = 0.45
	box.add_child(logo)
	_logo_fx = LogoFx.attach(logo)
	box.add_child(_flex(0.6))

	# --- Pseudo.
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 16)
	_avatar = _make_avatar()
	who.add_child(_avatar)
	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.alignment = BoxContainer.ALIGNMENT_CENTER
	name_col.add_theme_constant_override("separation", 2)
	var caption := HomeKit.text(Lang.t("Pseudo"), 28)
	caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # le cadre épouse le libellé
	name_col.add_child(caption)
	name_edit = UiKit.line_edit(str(Prefs.get_value("name", Lang.t("Mineur"))), 16)
	name_edit.custom_minimum_size = Vector2(0, 70)
	name_edit.text_changed.connect(func(t: String) -> void: Prefs.set_value("name", t.strip_edges()))
	name_col.add_child(name_edit)
	who.add_child(name_col)
	# cadre de pierre autour du pseudo, posé sur le sol de la mine (comme le panneau en dessous)
	var who_frame := MarginContainer.new()
	for side: String in ["left", "right", "bottom"]:
		who_frame.add_theme_constant_override("margin_" + side, 12)
	who_frame.add_theme_constant_override("margin_top", 8)
	who_frame.add_child(who)
	who_frame.draw.connect(func() -> void: _draw_who_frame(who_frame, caption, name_edit))
	who_frame.resized.connect(who_frame.queue_redraw)
	who.sort_children.connect(who_frame.queue_redraw)   # positions des enfants connues après leur placement
	name_col.sort_children.connect(who_frame.queue_redraw)
	box.add_child(who_frame)
	_who = who_frame

	# --- Panneau de pierre : multijoueur, puis aventure et personnalisation.
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 14)
	var create := HomeKit.button(Lang.t("Créer un salon"), BevelStyle.Kind.GOLD, 104, 190, HomeKit.icon("trio", 1.3, 0.12))
	var shine := ShineSweep.add_to(create, 22, 1.5)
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
	var join := HomeKit.button(Lang.t("Rejoindre"), BevelStyle.Kind.GOLD, 84, 66, HomeKit.icon("chain", 0.9))
	var join_shine := ShineSweep.add_to(join)
	join_shine.follow(shine)
	join.pressed.connect(_join)
	join_row.add_child(join)
	inner.add_child(join_row)
	inner.add_child(HomeKit.separator())
	var solo := _solo_button()
	ButtonPulse.add_to(solo)
	ShineSweep.add_to(solo).follow(join_shine, 0.35)   # le reflet descend : Créer, Rejoindre, puis Solo
	inner.add_child(solo)
	var tools_row := HomeKit.row()
	var editor := HomeKit.button(Lang.t("Éditeur"), BevelStyle.Kind.STONE, 84, 84, HomeKit.icon("editor", 1.0))
	editor.pressed.connect(func() -> void: editor_requested.emit())
	tools_row.add_child(editor)
	var settings := HomeKit.button(Lang.t("Réglages"), BevelStyle.Kind.STONE, 84, 70, HomeKit.icon("gear", 0.9))
	settings.pressed.connect(func() -> void: settings_requested.emit())
	tools_row.add_child(settings)
	inner.add_child(tools_row)
	_panel = TabbedPanel.new(HomeKit.tab(Lang.t("Multijoueur")), HomeKit.stone_panel(inner))
	box.add_child(_panel)
	_intro_items = [create, code_edit, join, solo, editor, settings]

	_status = HomeKit.text("", 26, UiKit.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.visible = false
	box.add_child(_status)
	box.add_child(_flex(0.35))

	# --- Bas de page, sur le sol aux cristaux.
	var bottom := HBoxContainer.new()
	var version := HomeKit.text(Lang.t("version %s") % Net.app_version(), 24, Color(0.72, 0.68, 0.78))
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(version)
	var adv := HomeKit.button(Lang.t("Options avancées"), BevelStyle.Kind.GOLD, 60, 0, Callable(), 18)
	adv.size_flags_horizontal = Control.SIZE_SHRINK_END
	adv.add_theme_font_size_override("font_size", 24)
	adv.add_theme_constant_override("outline_size", 6)
	adv.pressed.connect(func() -> void: advanced_requested.emit())
	bottom.add_child(adv)
	box.add_child(bottom)
	_bottom = bottom
	_intro_items.append(adv)
	_fit_width()
	if not _intro_played:
		_intro_played = true
		_play_intro()


func _process(delta: float) -> void:
	_t += delta
	_next_lamp -= delta
	if _next_lamp <= 0.0:
		_next_lamp = randf_range(2.5, 5.0)
		_lamp = 0.0
	if _lamp >= 0.0:
		_lamp += delta
		if _lamp > 0.6:
			_lamp = -1.0
	_avatar.queue_redraw()   # tête qui bouge un peu, lampe qui scintille, chapeaux animés (hélice...)


# ---------------------------------------------------------------- animation d'arrivée

## Au lancement du jeu (pas au retour d'un sous-menu) : la mine sort de l'obscurité, les lanternes s'allument,
## le logo tombe en place dans un peu de poussière, les boutons arrivent l'un après l'autre, puis tout scintille.
func _play_intro() -> void:
	var amb := _find_ambience(self)
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.01, 0.04)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var hidden: Array[Control] = [_logo, _who, _panel, _bottom]
	hidden.append_array(_intro_items)
	for c in hidden:
		c.modulate.a = 0.0
	if amb != null:
		amb.light = 0.0
	await get_tree().process_frame   # mise en page faite : positions finales connues
	await get_tree().process_frame
	var tw := create_tween().set_parallel()
	# 0,0 s : la mine sort de l'obscurité
	tw.tween_property(dark, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(dark.queue_free)
	# 0,2 s : les lanternes s'allument
	if amb != null:
		var lt := create_tween()
		lt.tween_interval(0.2)
		lt.tween_property(amb, "light", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 0,4 s : le logo descend, se pose avec un petit impact et de la poussière
	var y0 := _logo.position.y
	_logo.pivot_offset = Vector2(_logo.size.x * 0.5, _logo.size.y)
	_logo.position.y = y0 - 60
	var lg := create_tween()
	lg.tween_interval(0.4)
	lg.tween_property(_logo, "modulate:a", 1.0, 0.12)
	lg.parallel().tween_property(_logo, "position:y", y0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lg.tween_callback(func() -> void: _dust(_logo))
	lg.tween_property(_logo, "scale", Vector2(1.05, 0.93), 0.06)
	lg.tween_property(_logo, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 0,6 s : le panneau, puis les boutons l'un après l'autre, avec un léger rebond
	var pn := create_tween()
	pn.tween_interval(0.55)
	pn.tween_property(_who, "modulate:a", 1.0, 0.2)
	pn.parallel().tween_property(_panel, "modulate:a", 1.0, 0.2)
	pn.parallel().tween_property(_bottom, "modulate:a", 1.0, 0.2)
	for i in _intro_items.size():
		var c := _intro_items[i]
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2(0.8, 0.8)
		var bt := create_tween()
		bt.tween_interval(0.62 + i * 0.05)
		bt.tween_property(c, "modulate:a", 1.0, 0.12)
		bt.parallel().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 1,0 s : un éclat sur les cristaux termine la séquence
	var fl := create_tween()
	fl.tween_interval(1.0)
	fl.tween_callback(func() -> void:
		_logo_fx.burst()
		if amb != null:
			amb.burst())
	fl.tween_interval(0.4)
	fl.tween_callback(_logo_fx.sweep_now)


static func _find_ambience(n: Node) -> HomeAmbience:
	for c in n.get_children():
		if c is HomeAmbience:
			return c
		var r := _find_ambience(c)
		if r != null:
			return r
	return null


## Petit nuage de poussière sous le logo quand il se pose.
func _dust(target: Control) -> void:
	var puffs := Control.new()
	puffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(puffs)
	var base := target.global_position - global_position + Vector2(target.size.x * 0.5, target.size.y * 0.86)
	var parts: Array[Dictionary] = []
	for i in 12:
		var dir := -1.0 if i % 2 == 0 else 1.0
		parts.append({"p": base + Vector2(dir * randf_range(20, target.size.x * 0.32), randf_range(-6, 6)),
			"v": Vector2(dir * randf_range(40, 120), randf_range(-50, -10)), "r": randf_range(10, 20)})
	var age := [0.0]
	puffs.draw.connect(func() -> void:
		var k: float = age[0] / 0.7
		for p in parts:
			var pos: Vector2 = p.p + p.v * age[0]
			puffs.draw_circle(pos, p.r * (1.0 + k), Color(0.75, 0.68, 0.62, 0.45 * (1.0 - k))))
	var tw := puffs.create_tween()
	tw.tween_method(func(v: float) -> void:
		age[0] = v
		puffs.queue_redraw(), 0.0, 0.7, 0.7)
	tw.tween_callback(puffs.queue_free)


func player_name() -> String:
	var n := name_edit.text.strip_edges()
	return n if not n.is_empty() else Lang.t("Mineur")


func set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _join() -> void:
	var code := code_edit.text.strip_edges().to_upper()
	if code.length() != Net.CODE_LENGTH:
		set_status(Lang.t("Entre le code à 4 lettres du salon."))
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








## « Solo » : un seul bouton pour l'Aventure et les parties libres contre les bots (écran SoloMenu).
func _solo_button() -> Button:
	var b := HomeKit.button("", BevelStyle.Kind.GREEN, 108, 120, HomeKit.icon("gamepad", 1.05))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 120
	line.offset_bottom = -8
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 14)
	var title := HomeKit.text(Lang.t("Solo"), 48, CREAM)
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
	b.pressed.connect(func() -> void: solo_requested.emit())
	return b













## Cadre de pierre du pseudo (maquette) : haut au-dessus de l'avatar et du libellé « Pseudo », puis il redescend
## en biais pour longer le champ de saisie. Coins coupés comme les boutons.
func _draw_who_frame(f: Control, caption: Control, field: Control) -> void:
	var origin := f.get_global_rect().position
	var c := 12.0
	var w := f.size.x
	var h := f.size.y
	var step_x := caption.get_global_rect().end.x - origin.x + 16.0
	var low := field.get_global_rect().position.y - origin.y - 10.0
	var pts := PackedVector2Array([Vector2(0, c), Vector2(c, 0), Vector2(step_x, 0), Vector2(step_x + low, low),
		Vector2(w - c, low), Vector2(w, low + c), Vector2(w, h - c), Vector2(w - c, h), Vector2(c, h), Vector2(0, h - c)])
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 6))
	f.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	f.draw_colored_polygon(pts, Color(0.13, 0.12, 0.18, 0.9))
	var outline := pts.duplicate()
	outline.append(pts[0])
	f.draw_polyline(outline, Color(0.38, 0.37, 0.48), 4.0, true)


## Portrait du joueur (mineur bleu P1, sa tenue et son chapeau) dans un cadre doré. C'est le bouton du profil :
## un petit crayon dans le coin, il s'éclaire au survol et se tasse au toucher.
func _make_avatar() -> Button:
	var c := Button.new()
	c.custom_minimum_size = Vector2(112, 112)
	c.size_flags_vertical = Control.SIZE_SHRINK_END
	c.tooltip_text = Lang.t("Mon profil")
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		c.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	c.button_down.connect(func() -> void: HomeKit._squash(c, 0.9, 0.06, Tween.TRANS_QUAD))
	c.button_up.connect(func() -> void: HomeKit._squash(c, 1.0, 0.25, Tween.TRANS_BACK))
	c.pressed.connect(func() -> void: profile_requested.emit())
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, c.size)
		var bob := Vector2(sin(_t * 1.3) * 1.2, sin(_t * 2.1) * 1.5)   # la tête bouge à peine
		ProfileMenu.draw_portrait(c, MinerSkins.selected(), bob)
		var head := Rect2(r.position + Vector2(8, 10) + bob, r.size - Vector2(16, 12))
		if _lamp >= 0.0 and MinerSkins.selected_helmet() == 0:
			# éclat de la lampe frontale
			var a := sin(_lamp / 0.6 * PI)
			# position de la lampe sur la tête du mineur, déplacée sur celle de la femme si besoin
			var reg := MinerSkins.region_from_old(HomeKit.HEAD)
			var lc := MinerSkins.head_point(reg.position + reg.size * Vector2(0.52, 0.27), MinerSkins.selected())
			var lp := head.position + (lc - reg.position) / reg.size * head.size
			c.draw_circle(lp, 14.0 * a, Color(1.0, 0.95, 0.6, 0.35 * a))
			var pts := PackedVector2Array()
			for i in 8:
				pts.append(lp + Vector2.from_angle(i * PI / 4.0 + _lamp) * ((18.0 if i % 2 == 0 else 2.5) * a))
			c.draw_colored_polygon(pts, Color(1, 1, 0.9, 0.9 * a))
		if c.is_hovered() or c.button_pressed:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(1.0, 0.95, 0.7, 0.16 if c.button_pressed else 0.1)
			glow.set_corner_radius_all(22)
			c.draw_style_box(glow, r)
		_draw_pencil_badge(c, r.end - Vector2(10, 10)))
	return c


## Pastille dorée avec un crayon, en bas à droite du portrait : « touche-moi pour modifier ton profil ».
## Elle respire doucement (une petite pulsation toutes les quelques secondes).
func _draw_pencil_badge(c: CanvasItem, center: Vector2) -> void:
	var beat := fmod(_t, 3.2)
	var k := 1.0 + 0.12 * sin(clampf(beat / 0.5, 0.0, 1.0) * PI)
	var r := 19.0 * k
	c.draw_circle(center + Vector2(0, 3), r + 3, Color(0, 0, 0, 0.4))
	c.draw_circle(center, r + 3, Color(0.4, 0.2, 0.02))
	c.draw_circle(center, r, Color(1.0, 0.76, 0.2))
	c.draw_circle(center + Vector2(-r * 0.25, -r * 0.3), r * 0.45, Color(1.0, 0.92, 0.6, 0.6))
	# crayon en biais (de bas à gauche vers haut à droite)
	var d := Vector2(1, -1).normalized()
	var n := Vector2(d.y, -d.x) * -1.0
	var w := r * 0.24
	var tip := center - d * r * 0.62
	var wood := tip + d * r * 0.36
	var end := center + d * r * 0.62
	var eraser := end - d * r * 0.26
	var outline := Color(0.3, 0.14, 0.02)
	var body := PackedVector2Array([wood + n * w, eraser + n * w, eraser - n * w, wood - n * w])
	c.draw_colored_polygon(body, Color(0.2, 0.45, 0.85))
	c.draw_colored_polygon(PackedVector2Array([eraser + n * w, end + n * w, end - n * w, eraser - n * w]),
		Color(0.95, 0.5, 0.55))
	c.draw_colored_polygon(PackedVector2Array([tip, wood + n * w, wood - n * w]), Color(0.98, 0.85, 0.65))
	c.draw_colored_polygon(PackedVector2Array([tip, tip + d * r * 0.13 + n * w * 0.36, tip + d * r * 0.13 - n * w * 0.36]),
		Color(0.15, 0.1, 0.1))
	var line := PackedVector2Array([tip, wood + n * w, end + n * w, end - n * w, wood - n * w, tip])
	c.draw_polyline(line, outline, 2.0, true)
