class_name LobbyMenu
extends Control
## Salon en ligne (refait le 03/12 d'après la maquette, au style de l'accueil) : titre sur le décor de la mine,
## code à donner aux autres, mineurs (P1 à P4, joueurs et bots, places libres), réglages de la partie
## (mode, grotte, durée : choisis par l'hôte) et lancement. Les bots sont ajoutés par l'hôte et joués par le serveur.

signal leave_requested

const DURATIONS := [["2 min", 2], ["3 min", 3], ["5 min", 5], ["8 min", 8]]
const LEVEL_OPTIONS := [["Facile", 0], ["Normal", 1], ["Difficile", 2]]
const GOLD_TEXT := Color(1.0, 0.8, 0.2)
const DIM := Color(0.55, 0.53, 0.65)
const HOST_TAG := Color(0.3, 0.85, 1.0)

var _code: Label
var _dynamic: VBoxContainer
var _actions: VBoxContainer
var _status: Label
var _bot_level := 1


func _ready() -> void:
	_bot_level = int(Prefs.get_value("lobby_bot_level", 1))
	var box := HomeKit.page(self, 8)
	box.add_child(HomeKit.title_plate(Lang.t("SALON")))

	# --- Code du salon.
	var code_row := HomeKit.row()
	var code_box := PanelContainer.new()
	code_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_box.add_theme_stylebox_override("panel", HomeKit.inset(Color(0.06, 0.05, 0.09, 0.95), 16))
	_code = HomeKit.text(Net.room_code, 66, GOLD_TEXT)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.add_theme_color_override("font_outline_color", Color(0.35, 0.15, 0.02))
	_code.add_theme_constant_override("outline_size", 14)
	code_box.add_child(_code)
	code_row.add_child(code_box)
	var copy := HomeKit.button(Lang.t("Copier"), BevelStyle.Kind.GOLD, 76, 54, HomeKit.icon("copy", 0.85))
	copy.custom_minimum_size.x = 240
	copy.size_flags_horizontal = Control.SIZE_SHRINK_END
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Net.room_code)
		set_status(Lang.t("Code copié !")))
	code_row.add_child(copy)
	box.add_child(HomeKit.stone_panel(code_row, 16))
	var hint := HomeKit.text(Lang.t("Donne ce code aux autres joueurs."), 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

	# --- Mineurs et réglages (défilent si l'écran est trop court : mode Course, difficulté...).
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var pad := MarginContainer.new()   # place pour les ombres et les avatars qui débordent
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(pad)
	_dynamic = VBoxContainer.new()
	_dynamic.add_theme_constant_override("separation", 12)
	_dynamic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_dynamic)

	_status = HomeKit.text("", 26, UiKit.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.visible = false
	box.add_child(_status)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 10)
	box.add_child(_actions)
	Net.room_state_changed.connect(_refresh)
	_refresh()


func set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _refresh() -> void:
	_code.text = Net.room_code
	for c in _dynamic.get_children() + _actions.get_children():
		c.queue_free()
	var host := Net.is_host()
	var editable := host and not Net.room_playing

	# --- Mineurs : les places occupées puis les places libres.
	var slots := VBoxContainer.new()
	slots.add_theme_constant_override("separation", 6)
	for i in GameConfig.MAX_PLAYERS:
		slots.add_child(_player_slot(i, Net.room_players[i] if i < Net.room_players.size() else {}, editable))
	var full := Net.room_players.size() >= GameConfig.MAX_PLAYERS
	if editable and not full:
		slots.add_child(HomeKit.selector(Lang.t("Niveau bot"), "", LEVEL_OPTIONS, _bot_level, func(v: Variant) -> void:
			_bot_level = int(v)
			Prefs.set_value("lobby_bot_level", _bot_level)))
		var add := HomeKit.button(Lang.t("+ Ajouter un bot"), BevelStyle.Kind.GOLD, 66)
		add.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add.custom_minimum_size.x = 480
		add.pressed.connect(func() -> void: Net.add_bot(_bot_level))
		slots.add_child(add)
	var tab := HomeKit.tab(Lang.t("Mineurs (%d / %d)") % [Net.room_players.size(), GameConfig.MAX_PLAYERS], "group")
	_dynamic.add_child(TabbedPanel.new(tab, HomeKit.stone_panel(slots)))

	# --- Réglages de la partie.
	var settings := Net.room_settings
	var level := str(settings.get("level", ""))
	var levels := LevelData.menu_entries()
	var entry := LevelData.entry_of(level)
	var level_index := maxi(0, levels.map(func(o: Array) -> String: return o[1]).find(entry))
	var series := LevelData.split_series(level)
	var difficulty: int = series[1] if not series.is_empty() else 1
	var dur_index := maxi(0, DURATIONS.map(func(o: Array) -> int: return o[1]).find(int(settings.get("duration_min", 5))))
	var mode := str(settings.get("mode", "rush"))
	var quota := int(settings.get("quota", GameConfig.RACE_QUOTA))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	var modes := GameConfig.MODES.map(func(m: String) -> Array: return [GameConfig.MODE_NAMES[m], m])
	rows.add_child(HomeKit.selector(Lang.t("Mode"), "flag", modes, maxi(0, GameConfig.MODES.find(mode)),
		func(v: Variant) -> void: Net.set_settings({"mode": str(v)}), editable))
	if mode == "race":
		var quotas := GameConfig.RACE_QUOTAS.map(func(q: int) -> Array: return [Lang.t("%d points") % q, q])
		var qi := GameConfig.RACE_QUOTAS.find(quota)
		if qi < 0:
			quotas.append([Lang.t("%d points") % quota, quota])
			qi = quotas.size() - 1
		rows.add_child(HomeKit.selector(Lang.t("Quota"), "", quotas, qi,
			func(v: Variant) -> void: Net.set_settings({"quota": int(v)}), editable))
	var level_options := levels.map(func(o: Array) -> Array: return [Lang.level(str(o[0])), o[1]])
	if not editable:   # le nom exact de la grotte (y compris une grotte hors menu)
		level_options = [[Lang.level(LevelData.level_name(level)) if level != "" else "…", level]]
		level_index = 0
	rows.add_child(HomeKit.selector(Lang.t("Grotte"), "cave", level_options, level_index,
		func(v: Variant) -> void: Net.set_settings({"level": LevelData.resolve(str(v), difficulty)}), editable))
	if not series.is_empty() and editable:
		rows.add_child(HomeKit.selector(Lang.t("Difficulté"), "", LevelData.DIFFICULTIES, clampi(difficulty - 1, 0, 4),
			func(v: Variant) -> void: Net.set_settings({"level": LevelData.resolve(entry, int(v))})))
	rows.add_child(HomeKit.selector(Lang.t("Durée"), "stopwatch", DURATIONS, dur_index,
		func(v: Variant) -> void: Net.set_settings({"duration_min": int(v)}), editable))
	_dynamic.add_child(HomeKit.stone_panel(rows, 18))

	# --- Lancer / attendre, puis quitter.
	if Net.room_playing:
		_actions.add_child(_centered(HomeKit.text(Lang.t("Partie en cours…"), 32, UiKit.ACCENT)))
	elif host:
		var start := HomeKit.button(Lang.t("Lancer la partie"), BevelStyle.Kind.GOLD, 86)
		start.add_theme_font_size_override("font_size", 48)
		start.pressed.connect(func() -> void: Net.start_match())
		_actions.add_child(start)
	else:
		_actions.add_child(_centered(HomeKit.text(Lang.t("En attente de l'hôte…"), 32, UiKit.ACCENT)))
	var leave := HomeKit.button(Lang.t("Quitter le salon"), BevelStyle.Kind.STONE, 68)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.custom_minimum_size.x = 440
	leave.add_theme_font_size_override("font_size", 34)
	leave.pressed.connect(func() -> void: leave_requested.emit())
	_actions.add_child(leave)


# ---------------------------------------------------------------- éléments

func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Une place du salon : avatar (mineur de la couleur de la place, ou cercle pointillé si libre), Pn, nom.
func _player_slot(i: int, p: Dictionary, editable: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", -22)   # l'avatar chevauche la ligne
	var free := p.is_empty()
	var avatar := Control.new()
	avatar.custom_minimum_size = Vector2(70, 70)
	avatar.z_index = 1
	avatar.draw.connect(HomeKit.draw_avatar.bind(avatar, i, -1 if free else int(p.get("look", 0))))
	row.add_child(avatar)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size = Vector2(0, 56)
	panel.add_theme_stylebox_override("panel", HomeKit.inset(Color(0.07, 0.06, 0.1, 0.85 if not free else 0.55), 14, 40))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	panel.add_child(line)
	row.add_child(panel)
	if free:
		line.add_child(HomeKit.text(Lang.t("Place libre"), 30, DIM))
		return row
	var color: Color = GameConfig.PLAYER_COLORS[i % GameConfig.PLAYER_COLORS.size()]
	line.add_child(HomeKit.text("P%d" % (i + 1), 32, color))
	var name_l := HomeKit.text(Lang.player(str(p.name)), 32)
	line.add_child(name_l)
	var tag := ""
	if int(p.id) == Net.room_host:
		tag = Lang.t("(hôte)")
	elif int(p.id) == Net.my_id():
		tag = Lang.t("(toi)")
	if tag != "":
		line.add_child(HomeKit.text(tag, 30, HOST_TAG))
	line.add_child(HomeKit.flex_h())
	if editable and int(p.bot) >= 0:
		var rm := HomeKit.button(Lang.t("Retirer"), BevelStyle.Kind.GOLD, 54, 0.0, Callable(), 14)
		rm.size_flags_horizontal = Control.SIZE_SHRINK_END
		rm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rm.add_theme_font_size_override("font_size", 26)
		rm.add_theme_constant_override("outline_size", 7)
		var bid := int(p.id)
		rm.pressed.connect(func() -> void: Net.remove_bot(bid))
		line.add_child(rm)
	return row
