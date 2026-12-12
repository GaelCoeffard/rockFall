class_name EditorScreen
extends Control
## Éditeur de niveaux (souris et tactile) : grille, outils, palette, réglages du niveau, test immédiat et
## enregistrement dans user://levels (UserLevels), au format des niveaux du jeu (docs/LEVEL_FORMAT.md).
## Le niveau en cours est gardé dans le brouillon (UserLevels.DRAFT) à chaque modification : « Tester » lance
## la partie sur le brouillon, et l'éditeur le rouvre au retour.

signal back_requested
signal test_requested(config: Dictionary)
signal open_requested(source: Dictionary)   ## flèches ◀ ▶ : ouvrir un autre niveau (même source qu'EditorMenu)

## Outils (noms traduits à l'affichage, voir _i18n).
const TOOLS := [["Crayon", LevelCanvas.Tool.PENCIL], ["Rectangle", LevelCanvas.Tool.RECT],
	["Remplir", LevelCanvas.Tool.FILL], ["Pipette", LevelCanvas.Tool.PICK], ["Déplacer", LevelCanvas.Tool.PAN]]
const UNDO_LIMIT := 100

## Ce qu'il faut ouvrir : {"draft": true}, {"path": fichier} ou {"data": niveau, "path": ""} (nouveau niveau).
var source := {}

var data := {}                  ## champs du niveau (sauf rows, tenues par la grille)
var path := ""                  ## fichier enregistré ("" : jamais enregistré)
var dirty := false
var canvas: LevelCanvas
var palette: EditorPalette
## Historique : chaque entrée est un état complet {"rows", "data"} (grille + réglages du niveau).
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _last := {}                 ## état courant, empilé dans _undo à la prochaine modification
var _group := ""                ## réglage en cours de saisie : ses frappes successives ne font qu'une étape
var _session := 0               ## numéro d'ouverture des réglages (une étape par champ et par ouverture)
var _undo_button: Button
var _redo_button: Button
## Historique gardé pendant « Tester » : l'éditeur est recréé au retour (source {"draft": true}).
static var _kept := {}
var _title: Label
var _info: Label
var _status: Label
var _report: Label
var _tool_buttons := {}
var _settings: Control
var _check := {}
var _check_timer: Timer
var _quit_armed := false
var _pending_rows := PackedStringArray()   ## lignes lues avant que la grille existe
## Flèches ◀ ▶ (12/12) : niveaux voisins, voir nav_sections().
var _nav: Array = []            ## [[section, chemin], ...] à la suite
var _nav_index := -1            ## place de path dans _nav (-1 : niveau pas encore enregistré)
var _nav_prev: Button
var _nav_next: Button
var _nav_label: Label
var _switch_armed := 0          ## flèche appuyée une fois sur un niveau non enregistré (-1 / 1)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_source()
	UiKit.background(self)
	var margin := UiKit.safe_margin(self, 12, 12, 12)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	_small_button(top, Lang.t("Menu"), false, _on_back)
	_small_button(top, Lang.t("Réglages"), false, _open_settings)
	_small_button(top, Lang.t("Tester"), true, _test)
	_small_button(top, Lang.t("Enregistrer"), false, save)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	box.add_child(title_row)
	_nav_prev = _nav_button(title_row, "◀", -1, Lang.t("Niveau précédent (Alt+←)"))
	_title = UiKit.label("", 30, UiKit.ACCENT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(_title)
	_nav_label = UiKit.label("", 22, Color(0.85, 0.8, 0.7))
	title_row.add_child(_nav_label)
	_nav_next = _nav_button(title_row, "▶", 1, Lang.t("Niveau suivant (Alt+→)"))
	_info = UiKit.label("", 22, Color(0.85, 0.8, 0.7))
	_info.clip_text = true
	box.add_child(_info)
	canvas = LevelCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.custom_minimum_size = Vector2(0, 200)
	canvas.edited.connect(_on_edited)
	canvas.picked.connect(_choose_brush)
	canvas.hovered.connect(_on_hovered)
	box.add_child(canvas)
	canvas.set_rows(_pending_rows)
	_report = UiKit.label("", 22)
	_report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report.max_lines_visible = 2
	box.add_child(_report)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	box.add_child(tools)
	var group := ButtonGroup.new()
	for t: Array in TOOLS:
		var b := _small_button(tools, Lang.t(t[0]), false, _set_tool.bind(t[1]))
		b.toggle_mode = true
		b.button_group = group
		var on := UiKit.panel_style(UiKit.ACCENT, 20)
		on.bg_color = Color(0.55, 0.36, 0.08)
		on.set_content_margin_all(4)
		on.shadow_size = 0
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		_tool_buttons[t[1]] = b
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	box.add_child(actions)
	_status = UiKit.label("", 22, Color(0.85, 0.8, 0.7))
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_stretch_ratio = 2.0
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	actions.add_child(_status)
	_undo_button = _small_button(actions, Lang.t("↶ Annuler"), false, undo)
	_undo_button.tooltip_text = Lang.t("Annuler (Ctrl+Z)")
	_redo_button = _small_button(actions, Lang.t("↷ Rétablir"), false, redo)
	_redo_button.tooltip_text = Lang.t("Rétablir (Ctrl+Y ou Ctrl+Maj+Z)")
	_small_button(actions, Lang.t("Cadrer"), false, func() -> void: canvas.fit())
	palette = EditorPalette.new()
	palette.chosen.connect(_choose_brush)
	box.add_child(palette)
	_check_timer = Timer.new()
	_check_timer.one_shot = true
	_check_timer.wait_time = 0.35
	_check_timer.timeout.connect(_run_check)
	add_child(_check_timer)
	_set_tool(LevelCanvas.Tool.PENCIL)
	(_tool_buttons[LevelCanvas.Tool.PENCIL] as Button).button_pressed = true
	_choose_brush(":")
	_last = _state()
	if source.get("draft", false) and not _kept.is_empty() and str(_kept.get("path", "")) == path:
		_undo.assign(_kept.undo)
		_redo.assign(_kept.redo)
	_kept = {}
	_refresh_undo_buttons()
	_refresh_nav()
	_refresh_header()
	_run_check()
	_save_draft()


func _load_source() -> void:
	var rows := PackedStringArray()
	if source.get("draft", false):
		data = UserLevels.load_draft()
		path = str(data.get("_path", ""))
		dirty = bool(data.get("_dirty", false))
	elif source.has("data"):
		data = (source.data as Dictionary).duplicate(true)
		path = ""
		dirty = true
	else:
		path = str(source.get("path", ""))
		data = UserLevels.read(path)
	if data.is_empty():
		data = UserLevels.blank(20, 13, true)
		path = ""
	data.erase("_path")
	data.erase("_dirty")
	rows = PackedStringArray(data.get("rows", []))
	data.erase("rows")
	if not data.has("rules") or typeof(data.rules) != TYPE_DICTIONARY:
		data["rules"] = {}
	# Seuil des 3 étoiles : égal au butin du niveau = automatique (0), sinon choisi à la main (gardé tel quel).
	var world := GridWorld.from_rows(rows)
	if world == null or int(data.get("bonus", 0)) == LevelCheck.value(world):
		data["bonus"] = 0
	_pending_rows = rows


func _small_button(parent: Control, text: String, primary: bool, action: Callable) -> Button:
	var b := UiKit.button(text, primary)
	b.custom_minimum_size = Vector2(0, 68)
	b.add_theme_font_size_override("font_size", 22)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func level() -> Dictionary:
	var out := data.duplicate(true)
	out["rows"] = Array(canvas.rows)
	out["bonus"] = _star_threshold()
	return out


## Butin des 3 étoiles enregistré : le seuil choisi, ou tout le butin du niveau (0 dans les réglages).
func _star_threshold() -> int:
	var manual := int(data.get("bonus", 0))
	if manual > 0:
		return manual
	var world := GridWorld.from_rows(canvas.rows)
	return LevelCheck.value(world) if world != null else 0


func adventure() -> bool:
	return UserLevels.is_adventure(Array(canvas.rows))


# --- Outils et palette -----------------------------------------------------------------------------------

func _set_tool(t: int) -> void:
	canvas.tool = t
	_set_status({LevelCanvas.Tool.PENCIL: Lang.t("Crayon : glisse pour dessiner."),
		LevelCanvas.Tool.RECT: Lang.t("Rectangle : glisse d'un coin à l'autre."),
		LevelCanvas.Tool.FILL: Lang.t("Remplir : la zone de cases identiques."),
		LevelCanvas.Tool.PICK: Lang.t("Pipette : prends une case de la grille."),
		LevelCanvas.Tool.PAN: Lang.t("Déplacer : glisse pour bouger la vue.")}[t])


func _choose_brush(ch: String) -> void:
	canvas.brush = ch
	palette.select(ch)
	_set_status(Lang.t("Case : %s") % EditorArt.item_name(ch))
	if canvas.tool == LevelCanvas.Tool.PICK:
		(_tool_buttons[LevelCanvas.Tool.PENCIL] as Button).button_pressed = true
		canvas.tool = LevelCanvas.Tool.PENCIL


func _on_hovered(c: Vector2i) -> void:
	if c.x >= 0:
		_set_status("(%d, %d)  %s" % [c.x, c.y, EditorArt.item_name(canvas.char_at(c))])


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text


# --- Modifications, annulation ----------------------------------------------------------------------------

func _on_edited(_before: PackedStringArray) -> void:
	_record()
	_changed()


func _state() -> Dictionary:
	return {"rows": canvas.rows.duplicate(), "data": data.duplicate(true)}


## À appeler juste après une modification : l'état d'avant (_last) part dans l'historique. Avec un groupe
## (un champ des réglages), les modifications qui se suivent dans le même groupe ne font qu'une étape.
func _record(group := "") -> void:
	if group == "" or group != _group:
		_undo.append(_last)
		if _undo.size() > UNDO_LIMIT:
			_undo.pop_front()
	_redo.clear()
	_group = group
	_last = _state()
	_refresh_undo_buttons()


## Un réglage du niveau vient de changer (data déjà modifié).
func _setting_changed(key: String) -> void:
	_record("%d:%s" % [_session, key])
	_changed()


func _refresh_undo_buttons() -> void:
	if _undo_button != null:
		_undo_button.disabled = _undo.is_empty()
		_redo_button.disabled = _redo.is_empty()


func _changed() -> void:
	dirty = true
	_quit_armed = false
	_switch_armed = 0
	_refresh_header()
	_save_draft()
	_check_timer.start()


func undo() -> void:
	get_viewport().gui_release_focus()   # valide d'abord un champ des réglages en cours de saisie
	if _undo.is_empty():
		_set_status(Lang.t("Rien à annuler."))
		return
	_redo.append(_state())
	_restore(_undo.pop_back())
	_set_status(Lang.tn("Annulé (%d restant).", "Annulé (%d restants).", _undo.size()) % _undo.size())


func redo() -> void:
	get_viewport().gui_release_focus()   # valide d'abord un champ des réglages en cours de saisie
	if _redo.is_empty():
		_set_status(Lang.t("Rien à rétablir."))
		return
	_undo.append(_state())
	_restore(_redo.pop_back())
	_set_status(Lang.t("Rétabli."))


func _restore(state: Dictionary) -> void:
	var rows: PackedStringArray = state.rows
	var resized := rows.size() != canvas.rows.size() or rows[0].length() != canvas.rows[0].length()
	data = (state.data as Dictionary).duplicate(true)
	canvas.set_rows(rows.duplicate(), resized)
	_last = _state()
	_group = ""
	_refresh_undo_buttons()
	_changed()
	if _settings != null:   # les champs affichés tiennent l'ancien état : on reconstruit la fenêtre
		_settings.free()
		_settings = null
		_open_settings()


func _save_draft() -> void:
	if canvas != null and not canvas.rows.is_empty():
		UserLevels.save_draft(level(), path, dirty)


func _refresh_header() -> void:
	var g := canvas.grid_size()
	_title.text = "%s%s%s" % [Lang.t("[jeu] ") if path.begins_with("res://") else "", str(data.get("name", Lang.t("Ma grotte"))),
		" *" if dirty else ""]
	var kind := Lang.t("Aventure") if adventure() else Lang.t("Multijoueur")
	var text := "%s · %d × %d" % [kind, g.x, g.y]
	if _check.has("value"):
		text += " · " + Lang.t("butin %d") % int(_check.value)
	if adventure():
		var q := int(data.get("quota", 0))
		text += " · " + Lang.t("quota %s") % (str(q) if q > 0 else Lang.t("tout"))
		if int(data.get("bonus", 0)) > 0:
			text += " · " + Lang.t("3★ à %d") % int(data.bonus)
	var secs := int(data.get("time_s", 0))
	if secs > 0:
		@warning_ignore("integer_division")
		var minutes := secs / 60
		text += " · %d:%02d" % [minutes, secs % 60]
	_info.text = text


func _run_check() -> void:
	_check = LevelCheck.editor(canvas.rows, int(data.get("quota", 0)) if adventure() else 0, data.rules)
	var errors: Array = _check.errors
	var warnings: Array = _check.warnings
	var stars := int(data.get("bonus", 0))
	if adventure() and stars > 0 and errors.is_empty():
		if stars > int(_check.value):
			warnings.append(Lang.t("3 étoiles impossibles : %d demandés, butin %d.") % [stars, int(_check.value)])
		elif stars < int(data.get("quota", 0)):
			warnings.append(Lang.t("Seuil des 3 étoiles sous le quota : la sortie suffit."))
	if errors.is_empty() and warnings.is_empty():
		_report.text = Lang.t("Niveau prêt à jouer.")
		_report.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	elif not errors.is_empty():
		_report.text = str(errors[0]) + ("  (+%d)" % (errors.size() + warnings.size() - 1) if errors.size() + warnings.size() > 1 else "")
		_report.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
	else:
		_report.text = str(warnings[0]) + ("  (+%d)" % (warnings.size() - 1) if warnings.size() > 1 else "")
		_report.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_refresh_header()


# --- Enregistrer, tester, quitter --------------------------------------------------------------------------

func save() -> void:
	var created := path == ""
	if created:
		path = UserLevels.new_path(str(data.get("name", "")))
	var err := UserLevels.write(path, level())
	if err != OK:
		_set_status(Lang.t("Échec de l'enregistrement (%s).") % error_string(err))
		return
	if created and UserLevels.is_user_level(path):
		Achievements.add("levels_created")   # Architecte, Bâtisseur
		Achievements.save()
	# De retour au menu de l'éditeur, ce niveau y sera déjà choisi (EditorMenu).
	Prefs.set_value("editor_chosen" if UserLevels.is_user_level(path) else "editor_template", path)
	dirty = false
	_quit_armed = false
	_switch_armed = 0
	_save_draft()
	if _nav_index < 0:
		_refresh_nav()
	_refresh_header()
	_set_status(Lang.t("Enregistré : %s") % path.get_file())


func _test() -> void:
	_run_check()
	if canvas.grid_size().x == 0 or GridWorld.from_rows(canvas.rows) == null or GridWorld.from_rows(canvas.rows).spawns.is_empty():
		_set_status(Lang.t("Impossible de tester : %s") % str((_check.errors as Array).front() if not (_check.errors as Array).is_empty() else ""))
		return
	_save_draft()
	_kept = {"path": path, "undo": _undo.duplicate(), "redo": _redo.duplicate()}
	test_requested.emit(UserLevels.play_config(UserLevels.DRAFT, "edit"))


# --- Niveau précédent / suivant ---------------------------------------------------------------------------

func _nav_button(parent: Control, text: String, delta: int, tip: String) -> Button:
	var b := UiKit.button(text)
	b.custom_minimum_size = Vector2(84, 60)
	b.add_theme_font_size_override("font_size", 26)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.pressed.connect(step_level.bind(delta))
	parent.add_child(b)
	return b


## Niveaux que parcourent les flèches, par section, dans l'ordre de la liste du menu de l'éditeur : niveaux du
## jeu (Aventure, Tutoriel, séries, grottes) ou « Mes niveaux » (par nom de fichier, pour un ordre stable).
## -> [[section, [chemins]], ...] ; [] pour un niveau pas encore enregistré.
static func nav_sections(level_path: String) -> Array:
	if level_path == "":
		return []
	if UserLevels.is_user_level(level_path):
		var mine := UserLevels.files()
		mine.sort()
		return [[Lang.t("Mes niveaux"), mine]]
	var out := []
	for t: String in LevelOrder.TRACKS:
		out.append([Lang.t(Adventure.TITLES[t]), Adventure.levels(t)])
	out.append([Lang.t("Séries"), LevelData.series_files()])
	var caves := []
	for entry: Array in LevelData.menu_entries():
		if str(entry[1]).ends_with(".json"):
			caves.append(str(entry[1]))
	out.append([Lang.t("Grottes"), caves])
	return out


func _refresh_nav() -> void:
	_nav.clear()
	_nav_index = -1
	var label := ""
	for sec: Array in nav_sections(path):
		var paths: Array = sec[1]
		for i in paths.size():
			if paths[i] == path:
				_nav_index = _nav.size()
				label = "%s %d/%d" % [sec[0], i + 1, paths.size()]
			_nav.append([sec[0], paths[i]])
	_nav_label.text = label
	_nav_prev.disabled = _nav_index <= 0
	_nav_next.disabled = _nav_index < 0 or _nav_index >= _nav.size() - 1
	var unsaved := Lang.t("Enregistre d'abord ce niveau.")
	_nav_prev.tooltip_text = unsaved if _nav_index < 0 else Lang.t("Niveau précédent (Alt+←)")
	_nav_next.tooltip_text = unsaved if _nav_index < 0 else Lang.t("Niveau suivant (Alt+→)")


## Ouvre le niveau voisin (delta -1 / 1). Niveau non enregistré : il faut appuyer deux fois.
func step_level(delta: int) -> void:
	if _nav_index < 0:
		_set_status(Lang.t("Enregistre d'abord ce niveau : les flèches passent ensuite aux niveaux voisins."))
		return
	var i := _nav_index + delta
	if i < 0 or i >= _nav.size():
		return
	if dirty and _switch_armed != delta:
		_switch_armed = delta
		_set_status(Lang.t("Non enregistré : appuie encore sur la flèche pour changer de niveau sans enregistrer."))
		return
	var target := str(_nav[i][1])
	UserLevels.clear_draft()
	_kept = {}
	# De retour au menu de l'éditeur, ce niveau y sera choisi.
	Prefs.set_value("editor_chosen" if UserLevels.is_user_level(target) else "editor_template", target)
	open_requested.emit({"path": target})


func _on_back() -> void:
	if dirty and not _quit_armed:
		_quit_armed = true
		_set_status(Lang.t("Non enregistré : appuie encore sur Menu pour quitter sans enregistrer."))
		return
	UserLevels.clear_draft()
	_kept = {}
	back_requested.emit()


## Bouton retour d'Android.
func go_back() -> void:
	if _settings != null:
		_close_settings()
	else:
		_on_back()


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.ctrl_pressed or k.meta_pressed:
		match k.keycode:
			KEY_Z:
				if k.shift_pressed:
					redo()
				else:
					undo()
			KEY_Y:
				redo()
			KEY_S:
				save()
			KEY_PAGEUP:
				step_level(-1)
			KEY_PAGEDOWN:
				step_level(1)
			_:
				return
		get_viewport().set_input_as_handled()
	elif k.alt_pressed and (k.keycode == KEY_LEFT or k.keycode == KEY_RIGHT):
		step_level(-1 if k.keycode == KEY_LEFT else 1)
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F5:
		_test()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_ESCAPE:
		go_back()
		get_viewport().set_input_as_handled()


# --- Réglages du niveau ----------------------------------------------------------------------------------

func _open_settings() -> void:
	if _settings != null:
		return
	_session += 1
	canvas.enabled = false
	_settings = Control.new()
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_settings)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.add_child(dim)
	var margin := UiKit.safe_margin(_settings, 24, 40, 40)
	_settings.add_child(margin)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	margin.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	box.add_child(UiKit.title(Lang.t("Réglages du niveau"), 44))
	box.add_child(UiKit.label(Lang.t("Nom"), 26))
	var name_edit := UiKit.line_edit(str(data.get("name", "")), 40)
	name_edit.text_changed.connect(func(t: String) -> void:
		data["name"] = t.strip_edges() if t.strip_edges() != "" else Lang.t("Ma grotte")
		_setting_changed("name"))
	box.add_child(name_edit)
	box.add_child(UiKit.label(Lang.t("Conseil affiché avant de jouer"), 26))
	var hint := UiKit.line_edit(str(data.get("hint", "")), 140)
	hint.add_theme_font_size_override("font_size", 26)
	hint.text_changed.connect(func(t: String) -> void:
		data["hint"] = t.strip_edges()
		_setting_changed("hint"))
	box.add_child(hint)
	var kind := UiKit.label("", 24, Color(0.6, 0.85, 1.0))
	kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kind.text = Lang.t("Aventure (solo) : il y a une sortie X. Le quota de cristaux l'ouvre.") if adventure() else \
		Lang.t("Multijoueur : pas de sortie X. Les mineurs sécurisent leurs cristaux aux extractions E (menu Hors ligne).")
	box.add_child(kind)
	if adventure():
		box.add_child(_stepper(Lang.t("Quota (0 = tout)"), int(data.get("quota", 0)), 0, 999, 5, func(v: int) -> void:
			data["quota"] = v
			_setting_changed("quota")))
		box.add_child(_stepper(Lang.t("3 étoiles dès (0 = tout)"), int(data.get("bonus", 0)), 0, 9999, 5, func(v: int) -> void:
			data["bonus"] = v
			_setting_changed("bonus")))
		box.add_child(_stepper(Lang.t("Vies (0 = 3)"), int(data.get("lives", 0)), 0, 9, 1, func(v: int) -> void:
			data["lives"] = v
			_setting_changed("lives")))
	box.add_child(_stepper(Lang.t("Durée (s)"), int(data.get("time_s", 150)), 30, 900, 15, func(v: int) -> void:
		data["time_s"] = v
		_setting_changed("time_s")))
	var rules: Dictionary = data.rules
	box.add_child(_stepper(Lang.t("Étais au départ"), int(rules.get("start_supports", GameConfig.START_SUPPORTS)), 0, 9, 1,
		func(v: int) -> void:
			rules["start_supports"] = v
			_setting_changed("start_supports")))
	box.add_child(_stepper(Lang.t("Dynamite au départ"), int(rules.get("start_dynamite", GameConfig.START_DYNAMITE)), 0, 9, 1,
		func(v: int) -> void:
			rules["start_dynamite"] = v
			_setting_changed("start_dynamite")))
	box.add_child(UiKit.label(Lang.t("Taille de la grotte"), 26))
	var g := canvas.grid_size()
	var want := {"w": g.x, "h": g.y}
	box.add_child(_stepper(Lang.t("Largeur"), g.x, UserLevels.MIN_SIZE, UserLevels.MAX_SIZE, 1, func(v: int) -> void: want.w = v))
	box.add_child(_stepper(Lang.t("Hauteur"), g.y, UserLevels.MIN_SIZE, UserLevels.MAX_SIZE, 1, func(v: int) -> void: want.h = v))
	var apply := UiKit.button(Lang.t("Changer la taille"))
	apply.pressed.connect(func() -> void:
		resize_grid(int(want.w), int(want.h))
		_set_status(Lang.t("Taille : %d × %d") % [int(want.w), int(want.h)]))
	box.add_child(apply)
	var walls := UiKit.button(Lang.t("Murs sur tout le pourtour"))
	walls.pressed.connect(func() -> void:
		wall_border()
		_set_status(Lang.t("Pourtour fermé.")))
	box.add_child(walls)
	var check := UiKit.button(Lang.t("Vérifier le niveau"))
	var full := UiKit.label("", 24)
	full.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	check.pressed.connect(func() -> void:
		_run_check()
		var lines: Array = []
		for e in _check.errors:
			lines.append(Lang.t("Erreur : %s") % str(e))
		for w in _check.warnings:
			lines.append(Lang.t("Attention : %s") % str(w))
		full.text = Lang.t("Tout est bon : butin %d.") % int(_check.value) if lines.is_empty() else "\n".join(lines))
	box.add_child(check)
	box.add_child(full)
	if OS.has_feature("pc"):
		_skin_settings(box)
	if UserLevels.official_allowed():
		_official_settings(box)
	var close := UiKit.button(Lang.t("Fermer"), true)
	close.pressed.connect(_close_settings)
	box.add_child(close)


## Sur PC : skin du mineur pour « Tester » (Prefs « editor_test_look », -1 = celui du profil), tous les
## costumes et couvre-chefs, même pas encore débloqués. Les bots d'un niveau multijoueur le portent aussi
## (vérifier les 4 couleurs). Voir UserLevels.play_config().
func _skin_settings(box: VBoxContainer) -> void:
	box.add_child(UiKit.label(Lang.t("Skin pour tester (PC)"), 30, Color(0.6, 0.85, 1.0)))
	var saved := UserLevels.test_look()
	var look := saved if saved >= 0 else MinerSkins.selected()
	var st := {"on": saved >= 0, "gender": MinerSkins.gender_of(look), "costume": MinerSkins.costume_of(look),
		"helmet": MinerSkins.helmet_of(look)}
	var helmets := []
	for i in MinerSkins.HELMETS.size():
		if not MinerSkins.HELMETS[i].get("hidden", false):
			helmets.append([MinerSkins.HELMETS[i].name, i])
	if helmets.all(func(h: Array) -> bool: return int(h[1]) != int(st.helmet)):
		st.helmet = 0
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(0, 330)
	var current := func() -> int:
		return MinerSkins.code(int(st.costume), int(st.helmet), MinerSkins.body_code(int(st.gender)))
	var store := func() -> void:
		Prefs.set_value("editor_test_look", current.call() if st.on else -1)
		preview.queue_redraw()
	box.add_child(UiKit.selector(Lang.t("Skin"), [[Lang.t("Mon profil"), false], [Lang.t("Au choix"), true]], 1 if st.on else 0,
		func(v: Variant) -> void:
			st.on = bool(v)
			store.call()))
	box.add_child(UiKit.selector(Lang.t("Corps"), MinerSkins.GENDERS.map(func(g: Dictionary) -> Array:
		return [g.name, MinerSkins.GENDERS.find(g)]), int(st.gender), func(v: Variant) -> void:
			st.gender = int(v)
			store.call()))
	box.add_child(UiKit.selector(Lang.t("Tenue"), MinerSkins.COSTUMES.map(func(c: Dictionary) -> Array:
		return [c.name, MinerSkins.COSTUMES.find(c)]), int(st.costume), func(v: Variant) -> void:
			st.costume = int(v)
			store.call()))
	var hi := 0
	for i in helmets.size():
		if int(helmets[i][1]) == int(st.helmet):
			hi = i
	box.add_child(UiKit.selector(Lang.t("Chapeau"), helmets, hi, func(v: Variant) -> void:
		st.helmet = int(v)
		store.call()))
	# Aperçu : les 4 directions qui marchent (couleurs du solo), puis face dans les 4 couleurs des joueurs.
	preview.draw.connect(func() -> void:
		var lk: int = current.call() if st.on else MinerSkins.selected()
		var frame := int(Time.get_ticks_msec() / 160.0) % 4
		var w := preview.size.x / 4.0
		for i in 4:
			MinerSkins.draw(preview, MinerSkins.skin_texture(MinerSkins.SOLO, lk), frame, i,
				Vector2(w * (i + 0.5), 80), 130.0)
			MinerSkins.draw(preview, MinerSkins.skin_texture(i, lk), frame, 0, Vector2(w * (i + 0.5), 245), 130.0))
	var tick := Timer.new()
	tick.wait_time = 0.16
	tick.autostart = true
	tick.timeout.connect(preview.queue_redraw)
	preview.add_child(tick)
	box.add_child(preview)


## Mode développeur (jeu lancé depuis l'éditeur Godot) : chapitre, et enregistrement comme niveau de l'Aventure.
func _official_settings(box: VBoxContainer) -> void:
	box.add_child(UiKit.label(Lang.t("Niveaux du jeu (développeur)"), 30, Color(0.6, 0.85, 1.0)))
	box.add_child(UiKit.label(Lang.t("Chapitre (Aventure)"), 26))
	var chapter := UiKit.line_edit(str(data.get("chapter", "")), 60)
	chapter.add_theme_font_size_override("font_size", 26)
	chapter.text_changed.connect(func(t: String) -> void:
		data["chapter"] = t.strip_edges()
		_setting_changed("chapter"))
	box.add_child(chapter)
	if path.begins_with(LevelData.ADVENTURE_DIR) or path.begins_with(LevelData.TUTORIAL_DIR):
		box.add_child(UiKit.label(Lang.t("Fichier : %s") % path, 22))
		return
	var target := UserLevels.next_adventure_path()
	var add := UiKit.button(Lang.t("Ajouter à l'Aventure (%s)") % target.get_file())
	add.add_theme_font_size_override("font_size", 28)
	add.pressed.connect(func() -> void:
		if not adventure():
			_set_status(Lang.t("Il faut une sortie X pour l'Aventure."))
			return
		path = target
		save()
		LevelOrder.append(target)   # fin de l'Aventure, si l'ordre a déjà été réorganisé
		_close_settings())
	box.add_child(add)


func _close_settings() -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
	canvas.enabled = true
	_run_check()


## Ligne « libellé  [-] valeur [+] » ; la valeur se tape aussi au clavier.
func _stepper(caption: String, value: int, lo: int, hi: int, step: int, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var cap := UiKit.label(caption, 26)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cap)
	var edit := UiKit.line_edit(str(value), 4)
	edit.custom_minimum_size = Vector2(130, 72)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	var state := {"v": value}
	var commit := func(v: int) -> void:
		v = clampi(v, lo, hi)
		edit.text = str(v)
		if v != state.v:
			state.v = v
			on_change.call(v)
	edit.text_submitted.connect(func(t: String) -> void: commit.call(int(t) if t.is_valid_int() else state.v))
	edit.focus_exited.connect(func() -> void: commit.call(int(edit.text) if edit.text.is_valid_int() else state.v))
	for spec: Array in [["-", -step], ["+", step]]:
		var b := UiKit.button(spec[0])
		b.custom_minimum_size = Vector2(72, 72)
		b.focus_mode = Control.FOCUS_NONE
		var delta: int = spec[1]
		b.pressed.connect(func() -> void: commit.call(state.v + delta))
		row.add_child(b)
		if spec[0] == "-":
			row.add_child(edit)
	return row


## Nouvelle taille : la grotte garde son coin haut-gauche, les nouvelles cases sont de la terre, le pourtour
## redevient un mur.
func resize_grid(w: int, h: int) -> void:
	var g := canvas.grid_size()
	if w == g.x and h == g.y:
		return
	var before := canvas.rows.duplicate()
	var rows := PackedStringArray()
	for y in h:
		var row := ""
		for x in w:
			var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
			if edge:
				row += "#"
			elif x < g.x - 1 and y < g.y - 1:
				row += before[y][x]
			else:
				row += ":"
		rows.append(row)
	canvas.set_rows(rows, true)
	_record()
	_changed()


func wall_border() -> void:
	var before := canvas.rows.duplicate()
	var g := canvas.grid_size()
	for y in g.y:
		for x in g.x:
			if x == 0 or y == 0 or x == g.x - 1 or y == g.y - 1:
				canvas.put(Vector2i(x, y), "#")
	if canvas.rows != before:
		_record()
		canvas.queue_redraw()
		_changed()


## Noms des outils (TOOLS), pour l'outil d'extraction (tools/i18n_extract.gd).
static func _i18n() -> void:
	Lang.mark("Crayon")
	Lang.mark("Rectangle")
	Lang.mark("Remplir")
	Lang.mark("Pipette")
	Lang.mark("Déplacer")
