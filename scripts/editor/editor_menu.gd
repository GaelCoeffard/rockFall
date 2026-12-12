class_name EditorMenu
extends Control
## Écran « Éditeur de niveaux » : mes niveaux (modifier, jouer, supprimer), nouveau niveau, copie d'un niveau
## du jeu, reprise du brouillon. Les niveaux sont dans user://levels (UserLevels).

signal back_requested
signal edit_requested(source: Dictionary)
signal play_requested(config: Dictionary)
signal skins_requested   ## PC : éditeur de skins (scripts/editor/skin_editor.gd)

var _type := true            ## nouveau niveau : Aventure (sortie X) ou multijoueur
var _size := 0               ## index dans UserLevels.SIZES
var _template := ""          ## niveau du jeu à copier (ou à modifier) : gardé d'une visite à l'autre
var _sections: Array = []    ## [[titre, [[libellé court, chemin], ...]], ...] : voir templates()
var _options: Array = []     ## toutes les entrées à la suite, « (grotte vide) » en tête : [[libellé, chemin], ...]
var _template_label: Button
var _original: Button
var _main_box: Control       ## contenu de l'écran, caché sous la liste (son défilement au doigt resterait actif)
var _picker: Control         ## liste complète des niveaux du jeu, par-dessus l'écran (null : fermée)
var _picker_tabs: HBoxContainer
var _picker_scroll: ScrollContainer
var _picker_list: VBoxContainer
var _picker_note: Label
var _reordering := false     ## liste en mode « Réorganiser » (PC, voir can_reorder())
var _chosen := ""
var _info: Label
var _actions: HBoxContainer
var _delete: Button
var _delete_armed := false
var _list_group := ButtonGroup.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_type = bool(Prefs.get_value("editor_adventure", true))
	_size = clampi(int(Prefs.get_value("editor_size", 0)), 0, UserLevels.SIZES.size() - 1)
	UiKit.background(self)
	var box := UiKit.column(self, 12)
	_main_box = box
	box.add_child(UiKit.title(Lang.t("Éditeur"), 60))
	var draft := UserLevels.load_draft()
	if not draft.is_empty() and bool(draft.get("_dirty", false)):
		var resume := UiKit.button(Lang.t("Reprendre : %s") % str(draft.get("name", "brouillon")), true)
		resume.clip_text = true
		resume.pressed.connect(func() -> void: edit_requested.emit({"draft": true}))
		box.add_child(resume)
	box.add_child(UiKit.label(Lang.t("Nouveau niveau"), 30, Color(0.6, 0.85, 1.0)))
	box.add_child(UiKit.selector(Lang.t("Type"), [[Lang.t("Aventure"), true], [Lang.t("Multijoueur"), false]], 0 if _type else 1,
		func(v: Variant) -> void: _type = bool(v)))
	box.add_child(UiKit.selector(Lang.t("Taille"), UserLevels.SIZES.map(func(s: Array) -> Array: return [s[0], UserLevels.SIZES.find(s)]),
		_size, func(v: Variant) -> void: _size = int(v)))
	_sections = templates()
	_build_options()
	_template = str(Prefs.get_value("editor_template", ""))
	if _option_index(_template) < 0:
		_template = ""
	box.add_child(_template_row())
	var create_row := HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 10)
	box.add_child(create_row)
	var create := UiKit.button(Lang.t("Créer"), true)
	create.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create.pressed.connect(_create)
	create_row.add_child(create)
	if UserLevels.official_allowed():
		# Lancé depuis l'éditeur Godot : on peut retoucher directement un niveau livré avec le jeu.
		_original = UiKit.button(Lang.t("Modifier l'original"))
		_original.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_original.disabled = _template == ""
		_original.pressed.connect(func() -> void:
			if _template != "":
				edit_requested.emit({"path": _template}))
		create_row.add_child(_original)
	box.add_child(UiKit.label(Lang.t("Mes niveaux"), 30, Color(0.6, 0.85, 1.0)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var files := UserLevels.files()
	var remembered := str(Prefs.get_value("editor_chosen", ""))
	var remembered_button: Button = null
	for f: String in files:
		var data := LevelData.load_json(f)
		if data.is_empty():
			continue
		var rows: PackedStringArray = data.rows
		var b := UiKit.button("%s  ·  %s" % [data.name, Lang.t("Aventure") if UserLevels.is_adventure(Array(rows)) else Lang.t("Multi")])
		b.custom_minimum_size = Vector2(0, 76)
		b.add_theme_font_size_override("font_size", 28)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.toggle_mode = true
		b.button_group = _list_group
		_mark_style(b)
		b.pressed.connect(_choose.bind(f))
		list.add_child(b)
		if f == remembered:
			remembered_button = b
	_info = UiKit.label(Lang.t("Aucun niveau pour l'instant : crée le premier !") if files.is_empty() else Lang.t("Choisis un niveau."), 24)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 10)
	_actions.visible = false
	box.add_child(_actions)
	for spec: Array in [[Lang.t("Modifier"), true, _edit], [Lang.t("Jouer"), false, _play]]:
		var b := UiKit.button(spec[0], spec[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spec[2])
		_actions.add_child(b)
	_delete = UiKit.button(Lang.t("Supprimer"))
	_delete.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delete.pressed.connect(_remove)
	_actions.add_child(_delete)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	box.add_child(bottom)
	if OS.has_feature("pc"):
		var folder := UiKit.button(Lang.t("Dossier"))
		folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		folder.pressed.connect(func() -> void:
			DirAccess.make_dir_recursive_absolute(UserLevels.DIR)
			OS.shell_open(ProjectSettings.globalize_path(UserLevels.DIR)))
		bottom.add_child(folder)
		var skins := UiKit.button(Lang.t("Skins"))
		skins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skins.pressed.connect(func() -> void: skins_requested.emit())
		bottom.add_child(skins)
	var back := UiKit.button(Lang.t("Retour"))
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func() -> void: back_requested.emit())
	bottom.add_child(back)
	if remembered_button != null:
		# Retour de l'éditeur : le dernier niveau ouvert reste choisi, et visible dans la liste.
		remembered_button.button_pressed = true
		_choose(remembered)
		_scroll_into_view.call_deferred(scroll, remembered_button)


## Retour Android / Échap : ferme d'abord la liste des niveaux si elle est ouverte.
func go_back() -> void:
	if _picker != null:
		_close_picker()
	else:
		back_requested.emit()


## Ligne « Niveau  < nom >  » : les flèches passent au voisin, le nom ouvre la liste complète.
func _template_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var cap := UiKit.label(Lang.t("Niveau"), 30)
	cap.custom_minimum_size = Vector2(150, 0)
	row.add_child(cap)
	var prev := UiKit.button("<")
	prev.custom_minimum_size = Vector2(90, 80)
	prev.pressed.connect(_step_template.bind(-1))
	row.add_child(prev)
	_template_label = UiKit.button("")
	_template_label.custom_minimum_size = Vector2(120, 80)
	_template_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_template_label.add_theme_font_size_override("font_size", 28)
	_template_label.add_theme_color_override("font_color", UiKit.ACCENT)
	_template_label.add_theme_color_override("font_hover_color", UiKit.ACCENT.lightened(0.2))
	_template_label.add_theme_color_override("font_pressed_color", UiKit.ACCENT)
	_template_label.clip_text = true
	_template_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_template_label.tooltip_text = Lang.t("Voir tous les niveaux")
	_template_label.pressed.connect(_open_picker)
	row.add_child(_template_label)
	var next := UiKit.button(">")
	next.custom_minimum_size = Vector2(90, 80)
	next.pressed.connect(_step_template.bind(1))
	row.add_child(next)
	_refresh_template()
	return row


func _build_options() -> void:
	_options = [[Lang.t("(grotte vide)"), ""]]
	for sec: Array in _sections:
		for e: Array in sec[1]:
			_options.append([_long_label(str(sec[0]), str(e[0])), e[1]])


func _option_index(path: String) -> int:
	for i in _options.size():
		if str(_options[i][1]) == path:
			return i
	return -1


func _step_template(delta: int) -> void:
	var i := posmod(_option_index(_template) + delta, _options.size())
	_set_template(str(_options[i][1]))


func _set_template(path: String) -> void:
	_template = path
	Prefs.set_value("editor_template", path)
	_refresh_template()


func _refresh_template() -> void:
	var i := maxi(0, _option_index(_template))
	_template_label.text = "%s  ▾" % str(_options[i][0])
	if _original != null:
		_original.disabled = _template == ""


static func _long_label(section: String, short: String) -> String:
	return "%s %s" % [section, short] if section in Adventure.TITLES.values().map(Lang.t) else short


## Liste complète des niveaux du jeu, groupés par section, avec des raccourcis vers chaque section. Sur PC,
## jeu lancé depuis l'éditeur Godot : bouton « Réorganiser » (ordre de l'Aventure et du Tutoriel, passage de
## l'un à l'autre, voir LevelOrder).
func _open_picker() -> void:
	if _picker != null:
		return
	_main_box.get_parent().visible = false
	_picker = Control.new()
	_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picker)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker.add_child(dim)
	var margin := UiKit.safe_margin(self, 28, 50, 36)
	_picker.add_child(margin)
	var panel := PanelContainer.new()
	var style := UiKit.panel_style()
	style.bg_color = Color(0.08, 0.05, 0.09, 0.97)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UiKit.title(Lang.t("Choisir un niveau"), 44))
	_picker_tabs = HBoxContainer.new()
	_picker_tabs.add_theme_constant_override("separation", 8)
	box.add_child(_picker_tabs)
	_picker_scroll = ScrollContainer.new()
	_picker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_picker_scroll)
	_picker_scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	_picker_list = VBoxContainer.new()
	_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker_list.add_theme_constant_override("separation", 6)
	_picker_scroll.add_child(_picker_list)
	_picker_note = UiKit.label("", 22, Color(0.85, 0.8, 0.7))
	_picker_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picker_note.visible = false
	box.add_child(_picker_note)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	box.add_child(bottom)
	if can_reorder():
		var reorder := UiKit.button(Lang.t("Réorganiser"))
		reorder.custom_minimum_size = Vector2(0, 80)
		reorder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reorder.toggle_mode = true
		reorder.button_pressed = _reordering
		reorder.tooltip_text = Lang.t("Changer l'ordre de l'Aventure et du Tutoriel, ou passer un niveau de l'un à l'autre")
		reorder.toggled.connect(func(on: bool) -> void:
			_reordering = on
			_fill_picker(_picker_scroll.scroll_vertical))
		bottom.add_child(reorder)
	var close := UiKit.button(Lang.t("Fermer"))
	close.custom_minimum_size = Vector2(0, 80)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_close_picker)
	bottom.add_child(close)
	_fill_picker(-1)


## Réorganiser les niveaux du jeu : PC, jeu lancé depuis l'éditeur Godot (res:// modifiable).
static func can_reorder() -> bool:
	return OS.has_feature("pc") and UserLevels.official_allowed()


## (Re)remplit la liste. scroll_to < 0 : centre le niveau choisi ; sinon garde ce défilement.
func _fill_picker(scroll_to: int, focus := "") -> void:
	for parent: Control in [_picker_tabs, _picker_list]:
		for c in parent.get_children():
			parent.remove_child(c)   # queue_free : le bouton qui a déclenché la mise à jour est peut-être dedans
			c.queue_free()
	_picker_note.visible = _reordering
	if _reordering and _picker_note.text == "":
		_picker_note.text = Lang.t("▲ ▼ ou un numéro : place dans la liste. ⇄ : passe dans l'autre parcours. Enregistré dans %s.") \
			% LevelData.ORDER_FILE.get_file()
	var current: Control = null
	if not _reordering:
		var empty := _picker_item(Lang.t("(grotte vide)"), "")
		_picker_list.add_child(empty)
		if _template == "":
			current = empty
	for si in _sections.size():
		var sec: Array = _sections[si]
		var entries: Array = sec[1]
		var track := ""
		if si < LevelOrder.TRACKS.size():
			track = LevelOrder.TRACKS[si]   # _sections commence par l'Aventure puis le Tutoriel (templates())
		if entries.is_empty() or (_reordering and track == ""):
			continue
		var header := UiKit.label("%s  (%d)" % [sec[0], entries.size()], 30, Color(0.6, 0.85, 1.0))
		header.add_theme_font_override("font", UiKit.bold())
		_picker_list.add_child(header)
		var jump := UiKit.button(str(sec[0]))
		jump.custom_minimum_size = Vector2(0, 64)
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jump.add_theme_font_size_override("font_size", 26)
		jump.pressed.connect(func() -> void: _picker_scroll.scroll_vertical = int(header.position.y))
		_picker_tabs.add_child(jump)
		for i in entries.size():
			var e: Array = entries[i]
			var item: Control = _picker_item(str(e[0]), str(e[1]))
			if _reordering:
				item = _reorder_row(item as Button, str(e[1]), track, i, entries.size())
			_picker_list.add_child(item)
			if str(e[1]) == (focus if focus != "" else _template):
				current = item
	if scroll_to >= 0 and focus == "":
		_restore_scroll.call_deferred(scroll_to)
	elif current != null:
		_scroll_into_view.call_deferred(_picker_scroll, current)


func _restore_scroll(value: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_picker_scroll):
		_picker_scroll.scroll_vertical = value


## Ligne de réorganisation : [▲] [▼] [niveau] [n°] [⇄ autre parcours].
func _reorder_row(item: Button, path: String, track: String, index: int, count: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for spec: Array in [["▲", index - 1, index > 0, Lang.t("Monter")], ["▼", index + 1, index < count - 1, Lang.t("Descendre")]]:
		var b := UiKit.button(spec[0])
		b.custom_minimum_size = Vector2(54, 66)
		b.disabled = not spec[2]
		b.tooltip_text = spec[3]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_reorder.bind(path, int(spec[1])))
		row.add_child(b)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(item)
	var pos := UiKit.line_edit(str(index + 1), 4)
	pos.custom_minimum_size = Vector2(84, 66)
	pos.size_flags_horizontal = Control.SIZE_SHRINK_END
	pos.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "focus"]:
		var sb := pos.get_theme_stylebox(state) as StyleBoxFlat
		if sb != null:
			sb = sb.duplicate() as StyleBoxFlat
			sb.content_margin_left = 6
			sb.content_margin_right = 6
			pos.add_theme_stylebox_override(state, sb)
	pos.alignment = HORIZONTAL_ALIGNMENT_CENTER
	pos.tooltip_text = Lang.t("Nouvelle place (Entrée pour valider)")
	pos.text_submitted.connect(func(t: String) -> void:
		if t.is_valid_int():
			_reorder(path, int(t) - 1)
		else:
			pos.text = str(index + 1))
	row.add_child(pos)
	var other: String = Adventure.TUTORIAL if track == Adventure.ADVENTURE else Adventure.ADVENTURE
	var swap := UiKit.button("⇄ " + Lang.t(Adventure.TITLES[other]))
	swap.custom_minimum_size = Vector2(150, 66)
	swap.size_flags_horizontal = Control.SIZE_SHRINK_END
	swap.add_theme_font_size_override("font_size", 20)
	swap.focus_mode = Control.FOCUS_NONE
	swap.tooltip_text = Lang.t("Passer ce niveau à la fin de : %s") % Lang.t(Adventure.TITLES[other])
	swap.pressed.connect(_swap_track.bind(path))
	row.add_child(swap)
	return row


func _reorder(path: String, index: int) -> void:
	if LevelOrder.move_to(path, index):
		_after_reorder(path, Lang.t("%s : place %d.") % [path.get_file(), Adventure.levels(Adventure.track_of(path)).find(path) + 1])
	else:
		_fill_picker(_picker_scroll.scroll_vertical)


func _swap_track(path: String) -> void:
	var moved := LevelOrder.change_track(path)
	if moved == "":
		_picker_note.text = Lang.t("Déplacement impossible : %s") % path.get_file()
		_fill_picker(_picker_scroll.scroll_vertical)
		return
	if _template == path:
		_template = moved
	_after_reorder(moved, Lang.t("%s → %s, place %d.") % [moved.get_file(), Lang.t(Adventure.TITLES[Adventure.track_of(moved)]),
		Adventure.levels(Adventure.track_of(moved)).find(moved) + 1])


## Listes recalculées (numéros, sections), ligne du niveau déplacé gardée à l'écran.
func _after_reorder(path: String, note: String) -> void:
	_sections = templates()
	_build_options()
	_refresh_template()
	_picker_note.text = note
	_fill_picker(-1, path)


func _picker_item(text: String, path: String) -> Button:
	var b := UiKit.button(text, path == _template)
	b.custom_minimum_size = Vector2(0, 66)
	b.add_theme_font_size_override("font_size", 26)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_pad(b)
	b.pressed.connect(func() -> void:
		_set_template(path)
		_close_picker())
	return b


## Marge intérieure à gauche pour le texte aligné à gauche.
static func _pad(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var sb := b.get_theme_stylebox(state) as StyleBoxFlat
		if sb != null:
			sb = sb.duplicate() as StyleBoxFlat
			sb.content_margin_left = 22
			sb.content_margin_right = 16
			b.add_theme_stylebox_override(state, sb)


## Niveau de « Mes niveaux » choisi (bouton enfoncé) : bord et texte dorés, bien visibles.
static func _mark_style(b: Button) -> void:
	_pad(b)
	var sb := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.bg_color = Color(0.32, 0.2, 0.08, 0.95)
	sb.border_color = Color(1.0, 0.85, 0.4)
	sb.set_border_width_all(5)
	sb.border_width_bottom = 8
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("hover_pressed", sb)
	b.add_theme_color_override("font_pressed_color", UiKit.ACCENT)
	b.add_theme_color_override("font_hover_pressed_color", UiKit.ACCENT)


func _close_picker() -> void:
	if _picker != null:
		_picker.queue_free()
		_picker = null
		_main_box.get_parent().visible = true


## Fait défiler pour que le bouton soit au tiers de la liste (attend que les tailles soient calculées).
func _scroll_into_view(scroll: ScrollContainer, target: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(target):
		scroll.scroll_vertical = int(target.position.y - scroll.size.y / 3.0)


## Niveaux du jeu qu'on peut copier, par section : Aventure, Tutoriel, séries (difficulté 1 à 5), grottes de
## data/levels. -> [[titre, [[libellé court, chemin], ...]], ...]. Aventure et Tutoriel d'abord (LevelOrder.TRACKS).
static func templates() -> Array:
	var out := []
	for t: String in LevelOrder.TRACKS:
		var entries := []
		var levels := Adventure.levels(t)
		for i in levels.size():
			entries.append(["%d · %s" % [i + 1, Lang.level(str(LevelData.load_json(levels[i]).name))], levels[i]])
		out.append([Lang.t(Adventure.TITLES[t]), entries])
	var series := []
	for f: String in LevelData.series_files():
		series.append([Lang.level(str(LevelData.load_json(f).name)), f])
	out.append([Lang.t("Séries"), series])
	var caves := []
	for entry: Array in LevelData.menu_entries():
		var value := str(entry[1])
		if value.ends_with(".json"):
			caves.append([Lang.level(str(entry[0])), value])
	out.append([Lang.t("Grottes"), caves])
	return out


func _create() -> void:
	Prefs.set_value("editor_adventure", _type)
	Prefs.set_value("editor_size", _size)
	var data: Dictionary
	if _template != "":
		data = UserLevels.read(_template)
		data["name"] = Lang.t("Copie de %s") % Lang.level(str(data.get("name", Lang.t("niveau"))))
		for k in ["series", "series_name", "series_index", "difficulty", "chapter", "generator"]:
			data.erase(k)
	else:
		var s: Array = UserLevels.SIZES[_size]
		data = UserLevels.blank(int(s[1]), int(s[2]), _type)
	edit_requested.emit({"data": data, "path": ""})


func _choose(path: String) -> void:
	_chosen = path
	Prefs.set_value("editor_chosen", path)
	_delete_armed = false
	_delete.text = Lang.t("Supprimer")
	var data := LevelData.load_json(path)
	var rows: PackedStringArray = data.rows
	var world := GridWorld.from_rows(rows)
	var info := "%s\n%d × %d" % [Lang.level(str(data.name)), rows[0].length(), rows.size()]
	if world != null:
		info += "  ·  " + Lang.t("butin %d") % LevelCheck.value(world) + "  ·  " + Lang.tn("%d départ", "%d départs",
			world.spawns.size()) % world.spawns.size()
	if str(data.hint) != "":
		info += "\n" + Lang.level(str(data.hint))
	_info.text = info
	_actions.visible = true


func _edit() -> void:
	if _chosen != "":
		edit_requested.emit({"path": _chosen})


func _play() -> void:
	if _chosen == "":
		return
	var world := LevelData.load_world(_chosen)
	if world == null or world.spawns.is_empty():
		_info.text = Lang.t("Ce niveau n'a pas de départ : ouvre-le dans l'éditeur.")
		return
	play_requested.emit(UserLevels.play_config(_chosen, "list"))


func _remove() -> void:
	if _chosen == "":
		return
	if not _delete_armed:
		_delete_armed = true
		_delete.text = Lang.t("Confirmer")
		return
	UserLevels.delete(_chosen)
	_chosen = ""
	# Recharge l'écran (liste à jour).
	for c in get_children():
		c.queue_free()
	_ready()
