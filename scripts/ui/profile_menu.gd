class_name ProfileMenu
extends Control
## Profil du joueur (07/12) : on y arrive en touchant le portrait de l'accueil. Il remplace l'ancien écran
## « Mon mineur » (LooksMenu).
## En haut, la carte d'identité : grand portrait, pseudo (modifiable) et compteurs. En dessous, des onglets,
## un par section du profil (SECTIONS). Pour ajouter une section, par exemple les succès :
##   1. une entrée dans SECTIONS (id, titre, icône de assets/ui/home/icons) ;
##   2. une méthode _build_<id>(box: VBoxContainer) qui remplit la section ;
##   3. pour ouvrir le profil directement sur cette section : ProfileMenu.new("<id>") (Main.show_profile).

signal back_requested

## Sections du profil, dans l'ordre des onglets. « soon » : section prévue mais pas encore disponible.
static var SECTIONS := [
	{"id": "miner", "title": Lang.mark("Mon mineur"), "icon": "pickaxes"},
	{"id": "achievements", "title": Lang.mark("Succès"), "icon": "flag"},
]
const TILE := Vector2(148, 170)   ## vignette de tenue ou de chapeau
const DIM := Color(0.85, 0.82, 0.9)

static var _last_section := "miner"   ## l'onglet ouvert la dernière fois (gardé pendant la session)

var _section := ""
var _costume := 0       ## tenue montrée dans l'aperçu (peut être verrouillée : elle n'est alors pas enregistrée)
var _helmet := 0        ## couvre-chef montré dans l'aperçu (idem)
var _body := 0          ## corps (homme / femme, MinerSkins.body_code), toujours disponible
var _tabs: HBoxContainer
var _content: VBoxContainer
var _scroll: ScrollContainer
var _hint: Label
var _portrait: Control
var _preview: Control
var _counters: Label


func _init(section := "") -> void:
	_section = section


func _ready() -> void:
	_costume = MinerSkins.selected_costume()
	_helmet = MinerSkins.selected_helmet()
	_body = MinerSkins.selected_body()
	if _section.is_empty() or _index_of(_section) < 0:
		_section = _last_section
	var box := HomeKit.page(self, 10)
	box.add_child(HomeKit.title_plate(Lang.t("Profil"), "trio"))
	box.add_child(_identity_card())

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	box.add_child(_tabs)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var pad := MarginContainer.new()   # place pour les ombres des panneaux
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 4)
	_scroll.add_child(pad)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	pad.add_child(_content)

	var back := HomeKit.button(Lang.t("Retour"), BevelStyle.Kind.GOLD, 78)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 400
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)
	_open(_section)


func _process(_delta: float) -> void:
	if _preview != null and is_instance_valid(_preview):
		_preview.queue_redraw()


# ---------------------------------------------------------------- carte d'identité

## Grand portrait, pseudo modifiable, étoiles de l'Aventure et tenues débloquées.
func _identity_card() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(150, 150)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait.draw.connect(func() -> void: draw_portrait(_portrait, MinerSkins.selected()))
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.add_child(HomeKit.text(Lang.t("Pseudo"), 28))
	var name_edit := UiKit.line_edit(str(Prefs.get_value("name", Lang.t("Mineur"))), 16)
	name_edit.custom_minimum_size = Vector2(0, 70)
	name_edit.text_changed.connect(func(t: String) -> void: Prefs.set_value("name", t.strip_edges()))
	col.add_child(name_edit)
	_counters = HomeKit.text("", 26, HomeKit.VALUE)
	_counters.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	col.add_child(_counters)
	row.add_child(col)
	_update_counters()
	return HomeKit.stone_panel(row, 16)


func _update_counters() -> void:
	_counters.text = Lang.t("★ %d / %d étoiles    Tenues %d / %d") % [Adventure.total_stars(), Adventure.max_stars(),
		MinerSkins.unlocked_count(), MinerSkins.item_count()]


## Portrait du joueur (mineur bleu dans sa tenue look, code MinerSkins) dans un cadre doré ; aussi utilisé par
## l'accueil.
static func draw_portrait(c: Control, look: int, bob := Vector2.ZERO) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	var k := r.size.x / 112.0
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.13, 0.36, 0.7)
	frame.border_color = Color(1.0, 0.72, 0.15)
	frame.set_border_width_all(int(6 * k))
	frame.set_corner_radius_all(int(22 * k))
	frame.shadow_color = Color(1.0, 0.7, 0.2, 0.4)
	frame.shadow_size = int(8 * k)
	c.draw_style_box(frame, r)
	c.draw_rect(Rect2(r.position + Vector2(8, 8) * k, Vector2(r.size.x - 16 * k, r.size.y * 0.4)), Color(0.4, 0.7, 1.0, 0.25))
	HomeKit.draw_head(c, MinerSkins.SOLO, Rect2(r.position + Vector2(8, 10) * k + bob, r.size - Vector2(16, 12) * k), look)
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = Color(0.4, 0.2, 0.02)
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(int(24 * k))
	rim.set_expand_margin_all(3)
	c.draw_style_box(rim, r)


# ---------------------------------------------------------------- onglets

func _index_of(id: String) -> int:
	for i in SECTIONS.size():
		if SECTIONS[i].id == id:
			return i
	return -1


func _open(id: String) -> void:
	_section = id
	_last_section = id
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for s: Dictionary in SECTIONS:
		var active: bool = s.id == id
		var b := HomeKit.button(Lang.t(s.title), BevelStyle.Kind.GOLD if active else BevelStyle.Kind.STONE, 72, 58,
			HomeKit.icon(s.icon, 0.85))
		b.add_theme_font_size_override("font_size", 30)
		if s.get("soon", false):
			b.add_child(_soon_badge())
		b.pressed.connect(_open.bind(s.id))
		_tabs.add_child(b)
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_preview = null
	call("_build_" + id, _content)
	_scroll.scroll_vertical = 0


## Petite étiquette « bientôt » dans le coin d'un onglet.
func _soon_badge() -> Control:
	var l := HomeKit.text(Lang.t("bientôt"), 18, Color(1.0, 0.85, 0.4))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	l.offset_left = -84
	l.offset_top = -6
	l.offset_right = -10
	return l


func _section_panel(title: String, icon_name: String, inner: Control) -> Control:
	return TabbedPanel.new(HomeKit.tab(title, icon_name), HomeKit.stone_panel(inner, 40), 20.0)


# ---------------------------------------------------------------- section « Mon mineur »

## Tenue et couvre-chef se choisissent séparément et se mélangent (MinerSkins), sauf une tenue complète
## (astronaute) qui garde son casque. Chacun se débloque par le Tutoriel ou l'Aventure : une vignette
## verrouillée se montre quand même dans l'aperçu, avec sa condition, mais n'est pas enregistrée.
func _build_miner(box: VBoxContainer) -> void:
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(0, 300)
	_preview.draw.connect(_draw_preview)
	box.add_child(_preview)
	_hint = HomeKit.text("", 24, DIM)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)

	# Personnage : homme ou femme (les teintes de peau viendront ici, MinerSkins.TONES)
	var people := _grid()
	for g in MinerSkins.GENDERS.size():
		var body := MinerSkins.body_code(g, MinerSkins.tone_of(MinerSkins.code(0, 0, _body)))
		var look_g := MinerSkins.code(_costume, _helmet, body)
		var t := _tile(Lang.t(MinerSkins.GENDERS[g].name), body == _body, "",
			func(ci: Control, r: Rect2) -> void: _draw_miner(ci, r, look_g, false))
		t.pressed.connect(func() -> void:
			if body != _body:
				Prefs.set_value("gender", g)
				Achievements.unlock("new_look")
			_body = body
			_refresh_miner())
		people.add_child(t)
	box.add_child(_section_panel(Lang.t("Personnage"), "trio", people))

	var costumes := _grid()
	for i in MinerSkins.COSTUMES.size():
		var c: Dictionary = MinerSkins.COSTUMES[i]
		var locked := not MinerSkins.costume_unlocked(i)
		var look := MinerSkins.code(i, 0, _body)
		var t := _tile(Lang.t(c.name), i == _costume, Lang.t(c.name) if locked else "",
			func(ci: Control, r: Rect2) -> void: _draw_miner(ci, r, look, locked))
		t.pressed.connect(func() -> void:
			_costume = i
			if not locked:
				if i != MinerSkins.selected_costume():
					Achievements.unlock("new_look")
				Prefs.set_value("costume", i)
			_refresh_miner())
		costumes.add_child(t)
	box.add_child(_section_panel(Lang.t("Tenue"), "group", costumes))

	var full: bool = MinerSkins.COSTUMES[_costume].get("full", false)
	var helmets := _grid()
	for i in MinerSkins.HELMETS.size():
		var h: Dictionary = MinerSkins.HELMETS[i]
		if h.get("hidden", false):
			continue
		var locked := not MinerSkins.helmet_unlocked(i)
		var look := MinerSkins.code(0, i, _body)
		var t := _tile(Lang.t(h.name), i == _helmet and not full, Lang.t(h.name) if locked else "",
			func(ci: Control, r: Rect2) -> void: _draw_miner(ci, r, look, locked))
		if full:
			t.modulate = Color(1, 1, 1, 0.45)
		t.pressed.connect(func() -> void:
			_helmet = i
			if not locked:
				if i != MinerSkins.selected_helmet():
					Achievements.unlock("new_look")
				Prefs.set_value("helmet", i)
			_refresh_miner())
		helmets.add_child(t)
	box.add_child(_section_panel(Lang.t("Couvre-chef"), "pickaxes", helmets))
	_update_hint()


func _refresh_miner() -> void:
	var y := _scroll.scroll_vertical
	_open("miner")
	_portrait.queue_redraw()
	_update_counters()
	await get_tree().process_frame
	_scroll.scroll_vertical = y


## Sous l'aperçu : la tenue montrée, ou ce qu'il faut faire pour débloquer ce qui est encore verrouillé.
func _update_hint() -> void:
	var c: Dictionary = MinerSkins.COSTUMES[_costume]
	var full: bool = c.get("full", false)
	var h: Dictionary = MinerSkins.HELMETS[MinerSkins.helmet_of(MinerSkins.code(_costume, _helmet))]
	var lines := []
	if not MinerSkins.costume_unlocked(_costume):
		lines.append(Lang.t("%s : %s.") % [Lang.t(c.name), MinerSkins.unlock_text(MinerSkins.unlock_of("costume", _costume))])
	if not full and not MinerSkins.helmet_unlocked(_helmet):
		lines.append(Lang.t("%s : %s.") % [Lang.t(h.name), MinerSkins.unlock_text(MinerSkins.unlock_of("helmet", MinerSkins.HELMETS.find(h)))])
	if lines.is_empty():
		lines.append(Lang.t("%s, %s") % [Lang.t(c.name), Lang.t(h.name).to_lower()] if not full
			else Lang.t("%s (tenue complète, avec son casque)") % Lang.t(c.name))
	_hint.text = "\n".join(lines)


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	return g


## Vignette à toucher : dessin (draw_fn(control, rect)), nom dessous, cadre doré si choisie,
## cadenas et nombre d'étoiles si verrouillée.
func _tile(caption: String, selected: bool, locked: String, draw_fn: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = TILE
	b.clip_contents = true   # le mineur est cadré en buste, ses pieds passent sous le nom
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := HomeKit.inset(Color(0.07, 0.06, 0.11, 0.9) if not selected else Color(0.2, 0.15, 0.05, 0.95), 16, 0)
	if selected:
		sb.border_color = Color(1.0, 0.72, 0.15)
		sb.set_border_width_all(4)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := sb.duplicate() as StyleBoxFlat
		if st == "hover" and not selected:
			s.border_color = Color(0.55, 0.54, 0.7)
		if st == "focus":
			s.draw_center = false
		b.add_theme_stylebox_override(st, s)
	b.draw.connect(func() -> void:
		var w := b.size.x
		var side := minf(w - 24, b.size.y - 54)
		var r := Rect2(Vector2((w - side) * 0.5, 10), Vector2(side, side))
		draw_fn.call(b, r)
		if not locked.is_empty():
			_draw_lock(b, Vector2(w - 26, 30), 13.0))
	var lab := HomeKit.text(caption if locked.is_empty() else locked, 20,
		HomeKit.VALUE if selected else (HomeKit.CREAM if locked.is_empty() else Color(0.75, 0.72, 0.8)))
	lab.add_theme_constant_override("outline_size", 6)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lab.offset_left = 4
	lab.offset_right = -4
	lab.offset_bottom = -6
	b.add_child(lab)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func() -> void: HomeKit._squash(b, 0.94, 0.05, Tween.TRANS_QUAD))
	b.button_up.connect(func() -> void: HomeKit._squash(b, 1.0, 0.22, Tween.TRANS_BACK))
	return b


## Mineur en pied (image de face) dans la vignette r, dans la tenue look (code MinerSkins) ; assombri si
## verrouillé. Mêmes proportions que l'aperçu (_draw_preview).
static func _draw_miner(c: CanvasItem, r: Rect2, look: int, locked: bool) -> void:
	var s := r.size.y * 0.78
	var center := r.get_center() + Vector2(0, r.size.y * 0.3)
	MinerSkins.draw(c, MinerSkins.skin_texture(MinerSkins.SOLO, look), 0, 0, center + Vector2(0, -s * 0.08), s * 1.2,
		Color(0.45, 0.43, 0.5) if locked else Color.WHITE)


## Cadenas dessiné en code (centre c, demi-largeur s).
static func _draw_lock(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_arc(c + Vector2(0, -s * 0.55), s * 0.62, PI, TAU, 16, Color(0.78, 0.76, 0.85), s * 0.28, true)
	var body := Rect2(c + Vector2(-s, -s * 0.5), Vector2(s * 2, s * 1.6))
	ci.draw_rect(body, Color(0.95, 0.72, 0.2))
	ci.draw_rect(body, Color(0.4, 0.2, 0.02), false, 3.0)
	ci.draw_circle(c + Vector2(0, s * 0.2), s * 0.22, Color(0.3, 0.15, 0.02))


func _draw_preview() -> void:
	var s := 220.0
	var c := Vector2(_preview.size.x * 0.5, _preview.size.y * 0.6)
	_preview.draw_circle(c, s * 0.62, Color(0.2, 0.7, 1.0, 0.12))
	var frame := int(Time.get_ticks_msec() / 160.0) % 4
	var open := MinerSkins.costume_unlocked(_costume) and MinerSkins.helmet_unlocked(
		MinerSkins.helmet_of(MinerSkins.code(_costume, _helmet)))
	MinerSkins.draw(_preview, MinerSkins.skin_texture(MinerSkins.SOLO, MinerSkins.code(_costume, _helmet, _body)), frame, 0,
		c + Vector2(0, -s * 0.08), s * 1.2, Color.WHITE if open else Color(0.45, 0.43, 0.5))


# ---------------------------------------------------------------- section « Succès »

## Succès (Achievements) : un résumé, puis un panneau par groupe (Achievements.GROUPS) ; chaque succès avec
## sa médaille, sa description et sa progression (ou la date de déblocage).
func _build_achievements(box: VBoxContainer) -> void:
	Achievements.check_progress()   # rattrape la progression solo faite avant l'arrivée des succès
	var total := Achievements.CATALOG.size()
	var done := Achievements.unlocked_count()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	var medal := Control.new()
	medal.custom_minimum_size = Vector2(110, 110)
	medal.draw.connect(func() -> void: AchievementToast.draw_medal(medal, medal.size * 0.5 - Vector2(0, 8), 44.0, true))
	head.add_child(medal)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	var count := HomeKit.text(Lang.t("%d / %d succès") % [done, total], 36, HomeKit.VALUE)
	count.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	col.add_child(count)
	col.add_child(_bar(float(done) / maxf(1.0, total), 22.0))
	head.add_child(col)
	box.add_child(HomeKit.stone_panel(head, 18))
	for g: Array in Achievements.GROUPS:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 10)
		var got := 0
		var n := 0
		for a: Dictionary in Achievements.CATALOG:
			if a.group != g[0]:
				continue
			n += 1
			got += int(Achievements.is_unlocked(a.id))
			list.add_child(_achievement_row(a))
		box.add_child(_section_panel("%s  %d/%d" % [Lang.t(g[1]), got, n], g[2], list))


func _achievement_row(a: Dictionary) -> Control:
	var id: String = a.id
	var open := Achievements.is_unlocked(id)
	var panel := PanelContainer.new()
	var sb := HomeKit.inset(Color(0.2, 0.15, 0.05, 0.9) if open else Color(0.07, 0.06, 0.11, 0.85), 14, 10)
	if open:
		sb.border_color = Color(0.85, 0.6, 0.15)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var medal := Control.new()
	medal.custom_minimum_size = Vector2(72, 72)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.draw.connect(func() -> void: AchievementToast.draw_medal(medal, medal.size * 0.5 - Vector2(0, 6), 28.0, open))
	row.add_child(medal)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var title := HomeKit.text(Lang.t(str(a.title)), 30, HomeKit.CREAM if open else Color(0.85, 0.83, 0.9))
	col.add_child(title)
	var desc := HomeKit.text(Achievements.description(id), 22, DIM)
	desc.add_theme_constant_override("outline_size", 6)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc)
	var goal := Achievements.goal(id)
	if open:
		var when := Time.get_date_dict_from_unix_time(Achievements.unlocked_at(id))
		var date := HomeKit.text(Lang.t("Débloqué le %s") % Lang.date(when), 20, HomeKit.VALUE)
		date.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
		date.add_theme_constant_override("outline_size", 6)
		col.add_child(date)
	elif goal > 1:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var value := Achievements.progress(id)
		var bar := _bar(float(value) / goal, 14.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(bar)
		var num := HomeKit.text("%s / %s" % [_num(value), _num(goal)], 20, Color(0.8, 0.78, 0.86))
		num.add_theme_constant_override("outline_size", 6)
		line.add_child(num)
		col.add_child(line)
	return panel


## Nombre avec espace des milliers (1 000).
static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	var sep := " " if Lang.is_source() else ","
	while s.length() > 3:
		out = sep + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


## Barre de progression dorée (part 0..1).
func _bar(part: float, h: float) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, h)
	bar.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, bar.size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.04, 0.03, 0.07, 0.95)
		bg.border_color = Color(0.3, 0.29, 0.4)
		bg.set_border_width_all(2)
		bg.set_corner_radius_all(int(h * 0.5))
		bar.draw_style_box(bg, r)
		var k := clampf(part, 0.0, 1.0)
		if k > 0.0:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(1.0, 0.72, 0.15)
			fill.set_corner_radius_all(int(h * 0.5))
			var fw := maxf(h, (r.size.x - 4) * k)
			bar.draw_style_box(fill, Rect2(Vector2(2, 2), Vector2(fw, r.size.y - 4)))
			bar.draw_rect(Rect2(Vector2(2 + h * 0.3, 3), Vector2(maxf(0.0, fw - h * 0.6), (r.size.y - 4) * 0.3)),
				Color(1, 1, 0.85, 0.35)))
	return bar


func _exit_tree() -> void:
	Achievements.save()
