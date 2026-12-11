class_name AdventureMenu
extends Control
## Aventure solo (CdC §10, §18) : les niveaux par pages de 20, avec les étoiles gagnées. Un niveau s'ouvre
## quand le précédent est réussi (Adventure). Choisir un niveau montre son détail (quota, temps, étoiles,
## conseil) ; « Jouer » le lance. Sert aussi au Tutoriel (07/12) : track = Adventure.TUTORIAL.
## 09/12 : refait d'après la maquette de Gaël, au style de l'accueil (HomeKit) : livre en en-tête avec le total
## d'étoiles et sa jauge, flèches de page, cartes de niveau, panneau de détail sous une plaque dorée.

signal play_requested(config: Dictionary)
signal back_requested

const PER_PAGE := 20
const BOOK: Texture2D = preload("res://assets/ui/home/book_adventure.png")
const GEM: Texture2D = preload("res://assets/sprites/crystal_sapphire.png")
const GOLD_TEXT := Color(1.0, 0.82, 0.25)
const DARK := Color(0.08, 0.05, 0.1)

var track := Adventure.ADVENTURE
var _levels: Array = []
var _cache := {}          ## index -> données du niveau (LevelData.load_json)
var _page := 0
var _chosen := -1
var _cards := {}          ## index -> _LevelCard de la page affichée
var _list: VBoxContainer
var _scroll: ScrollContainer
var _page_label: Label
var _prev: Button
var _next: Button
var _plate_label: Label
var _quota: Label
var _time: Label
var _bonus: Label
var _hint: Label
var _stats: HBoxContainer
var _play: Button
var _play_icon: Control


func _init(t := Adventure.ADVENTURE) -> void:
	track = t


## Configuration de GameScreen pour le niveau index d'un parcours (Aventure ou Tutoriel).
static func level_config(index: int, t := Adventure.ADVENTURE) -> Dictionary:
	var path: String = Adventure.levels(t)[index]
	var data := LevelData.load_json(path)
	var nick := str(Prefs.get_value("name", Lang.t("Mineur")))
	return {
		"level": path,
		"mode": "adventure",
		"adventure_index": index,
		"duration_ticks": play_seconds(data) * GameConfig.TICK_RATE,
		# Graine tirée à chaque essai : caisses mystère et taupes changent d'une tentative à l'autre
		# (avant le 04/12, toujours 1 + index : la même caisse donnait toujours le même gadget).
		"seed": randi() & 0x7FFFFFFF,
		"players": [{"id": 1, "name": nick if nick != "" else Lang.t("Mineur"), "bot": -1, "look": MinerSkins.selected()}],
	}


## Durée réelle d'un niveau en secondes (au moins 30 s).
static func play_seconds(data: Dictionary) -> int:
	return maxi(30, int(data.get("time_s", 150)))


## Pastille et texte d'à côté, tirés du chapitre : « Original III · Difficulté 1 » -> [« Original III »,
## « Difficulté 1 »] ; Tutoriel « 1 · Premiers coups de pioche » -> [« Chapitre 1 », « Premiers coups de pioche »].
static func chapter_parts(chapter: String) -> PackedStringArray:
	var parts := chapter.split(" · ", true, 1)
	if parts.size() < 2:
		return PackedStringArray([chapter, ""])
	if parts[0].is_valid_int():
		return PackedStringArray([Lang.t("Chapitre %s") % parts[0], Lang.level(parts[1])])
	return PackedStringArray([Lang.level(parts[0]), Lang.level(parts[1])])


func _ready() -> void:
	_levels = Adventure.levels(track)
	var box := HomeKit.page(self, 10)
	box.add_child(_BookHeader.new(Lang.t(Adventure.TITLES[track]), Adventure.total_stars(track), Adventure.max_stars(track)))
	box.add_child(_nav())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	box.add_child(_detail())

	_play = HomeKit.button(Lang.t("Jouer"), BevelStyle.Kind.GREEN, 100)
	_play.add_theme_font_size_override("font_size", 54)
	_play.add_theme_constant_override("outline_size", 12)
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.custom_minimum_size.x = 500
	_play_icon = _ButtonIcon.new(_play, "play", BevelStyle.Kind.GREEN)
	_play.add_child(_play_icon)
	_play.pressed.connect(func() -> void:
		if _chosen >= 0:
			play_requested.emit(level_config(_chosen, track)))
	box.add_child(_play)
	var back := HomeKit.button(Lang.t("Retour"), BevelStyle.Kind.STONE, 74)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 400
	back.add_child(_ButtonIcon.new(back, "back", BevelStyle.Kind.STONE))
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)

	if _levels.is_empty():
		_plate_label.text = Lang.t("Aucun niveau trouvé.")
		_play.disabled = true
		_show_page(0)
		return
	var first := _first_to_play(0, _levels.size())
	_chosen = first if first >= 0 else 0
	_show_page(_chosen / PER_PAGE)
	_choose(_chosen)


func _data(i: int) -> Dictionary:
	if not _cache.has(i):
		_cache[i] = LevelData.load_json(_levels[i])
	return _cache[i]


func _page_count() -> int:
	return maxi(1, ceili(_levels.size() / float(PER_PAGE)))


## Premier niveau ouvert et pas encore réussi entre from et to (exclu), sinon le premier ouvert ; -1 si aucun.
func _first_to_play(from: int, to: int) -> int:
	var open := -1
	for i in range(from, to):
		if Adventure.is_open(i, track):
			if Adventure.stars(_levels[i]) == 0:
				return i
			if open < 0:
				open = i
	return open


# --- Flèches et numéro de page ---

func _nav() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	_prev = _arrow(-1)
	line.add_child(_prev)
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := BevelStyle.make(BevelStyle.Kind.STONE, "normal", 18, 40)
	sb.content_margin_right = 40
	sb.content_margin_top = 4
	sb.content_margin_bottom = 12
	plate.add_theme_stylebox_override("panel", sb)
	plate.custom_minimum_size.y = 70
	_page_label = HomeKit.text("", 34)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(_page_label)
	plate.draw.connect(func() -> void:   # petits losanges dorés aux deux bouts
		for x: float in [24.0, plate.size.x - 24.0]:
			_diamond(plate, Vector2(x, (plate.size.y - 6.0) * 0.5), 8.0))
	line.add_child(plate)
	_next = _arrow(1)
	line.add_child(_next)
	return line


func _arrow(dir: int) -> Button:
	var b := HomeKit.button("", BevelStyle.Kind.GOLD, 70, 0.0, Callable(), 16)
	b.custom_minimum_size.x = 84
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tri := Control.new()
	tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tri.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tri.offset_bottom = -9
	tri.draw.connect(func() -> void:
		var c := tri.size * 0.5
		var r := 17.0
		var pts := PackedVector2Array([c + Vector2(r * dir, 0), c + Vector2(-r * 0.75 * dir, -r), c + Vector2(-r * 0.75 * dir, r)])
		var col := Color(1, 0.97, 0.88) if not b.disabled else Color(0.75, 0.75, 0.75)
		tri.draw_colored_polygon(pts, col)
		pts.append(pts[0])
		tri.draw_polyline(pts, BevelStyle.PALETTES[BevelStyle.Kind.GOLD].outline, 4.0, true))
	b.add_child(tri)
	b.button_down.connect(func() -> void: tri.position.y = 4)
	b.button_up.connect(func() -> void: tri.position.y = 0)
	b.pressed.connect(func() -> void: _turn(dir))
	return b


static func _diamond(ci: CanvasItem, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)])
	ci.draw_colored_polygon(pts, Color(1.0, 0.75, 0.2))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(0.4, 0.18, 0.02), 2.0, true)


func _turn(dir: int) -> void:
	var p := clampi(_page + dir, 0, _page_count() - 1)
	if p == _page:
		return
	_show_page(p)
	var from := p * PER_PAGE
	var pick := _first_to_play(from, mini(from + PER_PAGE, _levels.size()))
	if pick >= 0:
		_choose(pick)
	else:   # page encore fermée : rien à jouer ici
		_chosen = -1
		_stats.visible = false
		_plate_label.text = Lang.t("Niveaux fermés")
		_hint.text = Lang.t("Termine les niveaux des pages précédentes pour ouvrir ceux-ci.")
		_play.disabled = true
		_play_icon.queue_redraw()
	_scroll.scroll_vertical = 0
	if _cards.has(_chosen):
		_reveal.call_deferred(_cards[_chosen])


func _show_page(p: int) -> void:
	_page = p
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_cards.clear()
	var from := p * PER_PAGE
	var to := mini(from + PER_PAGE, _levels.size())
	_page_label.text = Lang.t("Niveaux %d – %d") % [from + 1, to] if to > from else Lang.t("Niveaux")
	var multi := _page_count() > 1
	_prev.visible = multi
	_next.visible = multi
	_prev.disabled = p == 0
	_next.disabled = p >= _page_count() - 1
	_prev.queue_redraw()
	_next.queue_redraw()
	for i in range(from, to):
		var data := _data(i)
		var open := Adventure.is_open(i, track)
		var parts := chapter_parts(str(data.get("chapter", "")))
		var card := _LevelCard.new(i + 1, Lang.level(str(data.get("name", ""))) if open else "???", parts[0], parts[1],
			Adventure.stars(_levels[i]), open)
		card.selected = i == _chosen
		card.pressed.connect(_choose.bind(i))
		_list.add_child(card)
		_cards[i] = card
	if _cards.has(_chosen):
		_reveal.call_deferred(_cards[_chosen])


## Fait défiler la liste pour que la carte choisie soit en haut (la précédente un peu visible au-dessus).
## Attend deux images : la taille de la liste n'est connue qu'après la mise en page.
func _reveal(card: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(card) and card.get_parent() == _list:
		_scroll.scroll_vertical = maxi(0, int(card.position.y - card.size.y * 0.45))


# --- Panneau de détail du niveau choisi ---

func _detail() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -30)   # la plaque dorée chevauche le haut du panneau
	var plate := PanelContainer.new()
	plate.z_index = 1
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := BevelStyle.make(BevelStyle.Kind.GOLD, "normal", 16, 46)
	sb.content_margin_right = 46
	sb.content_margin_top = 2
	sb.content_margin_bottom = 10
	plate.add_theme_stylebox_override("panel", sb)
	plate.custom_minimum_size = Vector2(380, 60)
	_plate_label = HomeKit.text("", 34)
	_plate_label.add_theme_color_override("font_outline_color", BevelStyle.PALETTES[BevelStyle.Kind.GOLD].outline)
	_plate_label.add_theme_constant_override("outline_size", 10)
	_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(_plate_label)
	plate.draw.connect(func() -> void:
		for x: float in [22.0, plate.size.x - 22.0]:
			_diamond(plate, Vector2(x, (plate.size.y - 6.0) * 0.5), 8.0))
	v.add_child(plate)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	var stats := HBoxContainer.new()
	_stats = stats
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 10)
	var gem := AtlasTexture.new()
	gem.atlas = GEM
	gem.region = Rect2(0, 0, 128, 128)
	stats.add_child(_icon(gem, 50))
	stats.add_child(HomeKit.text(Lang.t("Quota :"), 28))
	_quota = HomeKit.text("", 30, GOLD_TEXT)
	_quota.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	stats.add_child(_quota)
	stats.add_child(_bar())
	stats.add_child(_icon(load(HomeKit.ICONS + "stopwatch.png"), 46))
	_time = HomeKit.text("", 30)
	stats.add_child(_time)
	stats.add_child(_bar())
	stats.add_child(StarRow.new(3, 30.0))
	_bonus = HomeKit.text("", 30)
	stats.add_child(_bonus)
	content.add_child(stats)
	_hint = HomeKit.text("", 24, Color(0.92, 0.9, 0.96))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size = Vector2(0, 66)
	content.add_child(_hint)
	v.add_child(HomeKit.stone_panel(content, 40))
	return v


func _icon(tex: Texture2D, h: float) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(h, h)
	return ic


func _bar() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(10, 40)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func() -> void:
		c.draw_line(Vector2(5, 2), Vector2(5, c.size.y - 2), Color(0.5, 0.48, 0.6, 0.8), 3.0))
	return c


func _choose(index: int) -> void:
	if not Adventure.is_open(index, track):
		return
	_chosen = index
	for i: int in _cards:
		_cards[i].selected = i == index
		_cards[i].queue_redraw()
	var data := _data(index)
	var secs := play_seconds(data)
	_plate_label.text = Lang.level(str(data.get("name", "")))
	_quota.text = str(int(data.get("quota", 0)))
	_time.text = "%d:%02d" % [secs / 60, secs % 60]
	var bonus := int(data.get("bonus", 0))
	_bonus.text = Lang.t("à %d") % (bonus if bonus > 0 else int(data.get("quota", 0)))
	_hint.text = Lang.level(str(data.get("hint", "")))
	_stats.visible = true
	_play.disabled = false
	_play_icon.queue_redraw()


# --- Dessins ---

## Livre ouvert de l'en-tête (image de Gaël, 09/12) : titre doré, total d'étoiles et jauge posés sur les pages
## (positions en fractions de l'image).
class _BookHeader extends Control:
	const TAB_ROOM := 34.0
	const PICKAXES: Texture2D = preload("res://assets/ui/home/icons/pickaxes.png")   ## place au-dessus du livre pour l'onglet
	var title := ""
	var got := 0
	var total := 0

	func _init(t: String, g: int, m: int) -> void:
		title = t
		got = g
		total = m
		custom_minimum_size = Vector2(0, 282)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ts := BOOK.get_size()
		var top := TAB_ROOM
		var k := minf(size.x / ts.x, (size.y - top) / ts.y)
		var r := Rect2(Vector2((size.x - ts.x * k) * 0.5, top + (size.y - top - ts.y * k) * 0.5), ts * k)
		draw_texture_rect(BOOK, r, false)
		_tab(Vector2(r.get_center().x, r.position.y - top + 2.0), r.size.y)
		var font := UiKit.bold()
		# Titre
		var fs := int(r.size.y * 0.24)
		_centered(font, title, _at(r, 0.5, 0.3), fs, GOLD_TEXT, Color(0.32, 0.12, 0.03), int(fs * 0.22))
		# Étoile + total
		var line := Lang.t("%d / %d étoiles") % [got, total]
		var fs2 := int(r.size.y * 0.115)
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var star_r := fs2 * 0.62
		var c := _at(r, 0.5, 0.49)
		var x0 := c.x - (w + star_r * 2.0 + 10.0) * 0.5
		StarRow.draw_star(self, Vector2(x0 + star_r, c.y), star_r, true)
		_centered(font, line, Vector2(x0 + star_r * 2.0 + 10.0 + w * 0.5, c.y), fs2, Color(1, 0.98, 0.95), DARK, int(fs2 * 0.3))
		# Jauge
		var bar := Rect2(_at(r, 0.17, 0.585), r.size * Vector2(0.66, 0.1))
		var rim := StyleBoxFlat.new()
		rim.bg_color = Color(0.17, 0.08, 0.2)
		rim.border_color = Color(1.0, 0.75, 0.22)
		rim.set_border_width_all(maxi(2, int(bar.size.y * 0.14)))
		rim.set_corner_radius_all(int(bar.size.y * 0.5))
		rim.shadow_color = Color(0.2, 0.06, 0.02, 0.8)
		rim.shadow_size = 3
		draw_style_box(rim, bar)
		var inner := bar.grow(-bar.size.y * 0.2)
		var ratio := clampf(float(got) / maxf(1.0, float(total)), 0.0, 1.0)
		if ratio > 0.0:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(0.48, 0.82, 0.12)
			fill.border_color = Color(0.75, 0.98, 0.4)
			fill.border_width_top = maxi(2, int(inner.size.y * 0.25))
			fill.set_corner_radius_all(int(inner.size.y * 0.5))
			draw_style_box(fill, Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * ratio), inner.size.y)))

	## Onglet de parchemin au-dessus du livre, gravé de pioches croisées (comme sur la maquette).
	func _tab(top_center: Vector2, book_h: float) -> void:
		var h := book_h * 0.3
		var w := h * 2.0
		var r := Rect2(top_center - Vector2(w * 0.5, 0), Vector2(w, h))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.36, 0.15, 0.04)
		sb.set_corner_radius_all(int(h * 0.2))
		sb.corner_detail = 3
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
		draw_style_box(sb, r)
		var face := StyleBoxFlat.new()
		face.bg_color = Color(0.88, 0.58, 0.3)
		face.border_color = Color(0.98, 0.78, 0.5)
		face.border_width_top = 3
		face.set_corner_radius_all(int(h * 0.17))
		face.corner_detail = 3
		var inner := r.grow(-3.0)
		inner.size.y -= 3.0
		draw_style_box(face, inner)
		# rouleaux aux deux bouts
		for side: float in [0.0, 1.0]:
			var x := inner.position.x + side * inner.size.x + (1.0 - side * 2.0) * w * 0.08
			draw_line(Vector2(x, inner.position.y + 5), Vector2(x, inner.end.y - 5), Color(0.6, 0.32, 0.12, 0.7), 2.5, true)
		# pioches de l'accueil (icône de Gaël), foncées pour avoir l'air gravées dans le parchemin
		var ic: Texture2D = PICKAXES
		var ih := h * 0.78
		var isz := Vector2(ic.get_width() * ih / ic.get_height(), ih)
		var ir := Rect2(inner.get_center() - isz * 0.5, isz)
		draw_texture_rect(ic, Rect2(ir.position + Vector2(0, 2), ir.size), false, Color(1.0, 0.85, 0.6, 0.5))
		draw_texture_rect(ic, ir, false, Color(0.5, 0.22, 0.08))

	func _at(r: Rect2, fx: float, fy: float) -> Vector2:
		return r.position + Vector2(fx, fy) * r.size

	func _centered(font: Font, t: String, c: Vector2, fs: int, col: Color, outline: Color, ow: int) -> void:
		var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos := Vector2(c.x - sz.x * 0.5, c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
		draw_string_outline(font, pos + Vector2(0, ow * 0.4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ow, outline)
		draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ow, outline)
		draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Pictogramme à gauche du texte d'un bouton : « play » (triangle, Jouer), « back » (flèche courbe, Retour) ou
## « restart » (flèche en cercle, Recommencer ; menu pause). Sert aussi à PauseMenu.
class _ButtonIcon extends Control:
	var b: Button
	var kind := "play"
	var outline := Color.BLACK

	func _init(p: Button, p_kind: String, style: BevelStyle.Kind) -> void:
		b = p
		kind = p_kind
		outline = BevelStyle.PALETTES[style].outline
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		offset_bottom = -9
		p.button_down.connect(func() -> void: position.y = 4)
		p.button_up.connect(func() -> void: position.y = 0)

	func _draw() -> void:
		var fs := b.get_theme_font_size("font_size")
		var w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var fill := Color(1, 0.97, 0.88) if not b.disabled else Color(0.7, 0.7, 0.7)
		if kind == "back":
			_back_arrow(Vector2(size.x * 0.5 - w * 0.5 - 34.0, size.y * 0.5 + 1.0), fill)
			return
		if kind == "restart":
			_restart_arrow(Vector2(size.x * 0.5 - w * 0.5 - 38.0, size.y * 0.5), fill)
			return
		var c := Vector2(size.x * 0.5 - w * 0.5 - 40.0, size.y * 0.5 - 2.0)
		var r := 22.0
		var pts := PackedVector2Array([c + Vector2(r, 0), c + Vector2(-r * 0.7, -r), c + Vector2(-r * 0.7, r)])
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, outline, 5.0, true)

	## Flèche de reprise : cercle ouvert en haut à droite, pointe dans le sens des aiguilles d'une montre.
	func _restart_arrow(c: Vector2, fill: Color) -> void:
		var r := 16.0
		var a0 := -PI * 0.28
		var a1 := PI * 1.45
		var end := c + Vector2(cos(a0), sin(a0)) * r
		var tangent := Vector2(-sin(a0), cos(a0))    # sens de parcours décroissant -> pointe vers le haut
		var normal := Vector2(cos(a0), sin(a0))
		var tip := end - tangent * 13.0
		for pass_i in 2:
			var col := outline if pass_i == 0 else fill
			var t := 13.0 if pass_i == 0 else 7.0
			draw_arc(c, r, a0, a1, 24, col, t, true)
			var g := 4.0 if pass_i == 0 else 0.0
			var head := PackedVector2Array([tip - tangent * g, end + normal * (10.0 + g) + tangent * g * 0.5,
				end - normal * (10.0 + g) + tangent * g * 0.5])
			draw_colored_polygon(head, col)

	## Flèche de retour : arc qui revient vers la gauche, pointe à gauche.
	func _back_arrow(c: Vector2, fill: Color) -> void:
		var r := 13.0
		var center := c + Vector2(2, 3)
		var tip := c + Vector2(-17, -10)
		var head := PackedVector2Array([tip, tip + Vector2(13, -11), tip + Vector2(13, 11)])
		for pass_i in 2:
			var col := outline if pass_i == 0 else fill
			var t := 13.0 if pass_i == 0 else 7.0
			draw_arc(center, r, -PI * 0.5, PI * 0.5, 16, col, t, true)
			draw_line(center + Vector2(0, -r), tip + Vector2(10, 0), col, t, true)
			draw_line(center + Vector2(0, r), center + Vector2(-8, r), col, t, true)
			if pass_i == 0:
				var big := PackedVector2Array([tip + Vector2(-4, 0), tip + Vector2(15, -15), tip + Vector2(15, 15)])
				draw_colored_polygon(big, col)
			else:
				draw_colored_polygon(head, col)


## Carte d'un niveau : numéro dans un octogone de pierre (doré si choisi, cadenas si fermé), titre, pastille
## de série, difficulté et étoiles. Dessinée en code, cadre doré lumineux quand elle est choisie.
class _LevelCard extends Button:
	const H := 94.0
	var number := 0
	var open := true
	var selected := false

	func _init(n: int, title: String, badge: String, info: String, stars: int, p_open: bool) -> void:
		number = n
		open = p_open
		disabled = not open
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var empty := StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 108
		row.offset_right = -16
		row.offset_bottom = -4
		row.add_theme_constant_override("separation", 8)
		add_child(row)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var t := HomeKit.text(title, 30, HomeKit.CREAM if open else Color(0.62, 0.6, 0.68))
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(t)
		var sub := HBoxContainer.new()
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.add_theme_constant_override("separation", 10)
		col.add_child(sub)
		if badge != "":
			var pill := PanelContainer.new()
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.17, 0.27, 0.55) if open else Color(0.22, 0.22, 0.3)
			sb.border_color = Color(0.55, 0.7, 1.0) if open else Color(0.4, 0.4, 0.5)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(16)
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			sb.content_margin_top = 0
			sb.content_margin_bottom = 2
			pill.add_theme_stylebox_override("panel", sb)
			var bl := HomeKit.text(badge, 21)
			bl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.2))
			bl.add_theme_constant_override("outline_size", 5)
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill.add_child(bl)
			sub.add_child(pill)
		if info != "":
			var il := HomeKit.text(("•  " if badge != "" else "") + info, 22, Color(0.88, 0.86, 0.93))
			il.add_theme_constant_override("outline_size", 5)
			il.clip_text = true
			il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			il.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			il.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub.add_child(il)
		var sr := StarRow.new(stars, 36.0)
		sr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sr)

	func _draw() -> void:
		var r := Rect2(Vector2(4, 2), size - Vector2(8, 6))
		var down := is_pressed() and not disabled
		var body := StyleBoxFlat.new()
		body.bg_color = Color(0.24, 0.19, 0.33) if open else Color(0.15, 0.13, 0.2)
		if down:
			body.bg_color = body.bg_color.darkened(0.15)
		body.border_color = Color(0.09, 0.07, 0.12)
		body.set_border_width_all(3)
		body.border_width_bottom = 7   # lèvre sombre en bas, comme les boutons en relief
		body.set_corner_radius_all(16)
		body.corner_detail = 1
		body.shadow_color = Color(0, 0, 0, 0.45)
		body.shadow_size = 6
		body.shadow_offset = Vector2(0, 3)
		if selected:
			body.border_color = Color(1.0, 0.8, 0.22)
			body.set_border_width_all(5)
			body.border_width_bottom = 7
			body.shadow_color = Color(1.0, 0.72, 0.1, 0.75)
			body.shadow_size = 14
			body.shadow_offset = Vector2.ZERO
		draw_style_box(body, r)
		# reflet clair en haut
		var shine := StyleBoxFlat.new()
		shine.bg_color = Color(1, 1, 1, 0.06 if open else 0.03)
		shine.corner_radius_top_left = 12
		shine.corner_radius_top_right = 12
		shine.corner_detail = 1
		var bw := 5.0 if selected else 3.0
		draw_style_box(shine, Rect2(r.position + Vector2(bw + 2, bw), Vector2(r.size.x - 2 * bw - 4, r.size.y * 0.4)))
		# octogone du numéro
		var c := Vector2(r.position.x + 54, r.position.y + (r.size.y - 4) * 0.5)
		var rad := 37.0
		var gold := selected
		_octagon(c, rad, Color(0.36, 0.16, 0.02) if gold else Color(0.08, 0.07, 0.11))
		_octagon(c, rad - 4, Color(0.85, 0.5, 0.08) if gold else Color(0.33, 0.32, 0.42))
		_octagon(c + Vector2(0, -2), rad - 8, Color(1.0, 0.72, 0.18) if gold else Color(0.47, 0.46, 0.57))
		var font := UiKit.bold()
		if open:
			var fs := 36 if number < 100 else 28
			var s := str(number)
			var sz := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var pos := Vector2(c.x - sz.x * 0.5, c.y - 2 + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
			draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8,
				Color(0.4, 0.18, 0.02) if gold else DARK)
			draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HomeKit.CREAM)
		else:
			_lock(c + Vector2(0, -1))

	func _octagon(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, col)

	func _lock(c: Vector2) -> void:
		var dark := Color(0.1, 0.08, 0.13)
		draw_arc(c + Vector2(0, -6), 10.0, PI, TAU, 16, dark, 9.0, true)
		draw_arc(c + Vector2(0, -6), 10.0, PI, TAU, 16, Color(0.75, 0.74, 0.82), 4.0, true)
		var body := Rect2(c + Vector2(-15, -6), Vector2(30, 24))
		draw_rect(body.grow(2), dark)
		draw_rect(body, Color(0.95, 0.7, 0.2))
		draw_circle(c + Vector2(0, 4), 3.5, dark)
