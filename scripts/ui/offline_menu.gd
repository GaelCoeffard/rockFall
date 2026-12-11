class_name OfflineMenu
extends Control
## Écran « Solo » (hors ligne, CdC §18 ; refait le 03/12 au style de l'accueil) : mode, grotte, durée, nombre
## de joueurs et niveau des bots, jouer, retour.
## Le joueur P1 peut aussi être un bot, pour regarder les bots jouer entre eux.

signal play_requested(config: Dictionary)
signal back_requested

const DURATIONS := [["2 min", 2], ["3 min", 3], ["5 min", 5], ["8 min", 8]]
const LEVEL_OPTIONS := [["Facile", 0], ["Normal", 1], ["Difficile", 2]]

var _players := 4
var _duration := 5
var _p1_bot := false
var _levels: Array = [1, 1, 1, 1]
var _level_entry := "gen:standard"   ## valeur du menu Grotte (voir LevelData.menu_entries)
var _difficulty := 1
var _mode := "rush"
var _quota := GameConfig.RACE_QUOTA
var _quota_row: Control
var _mode_hint: Label
var _difficulty_row: Control
var _level_rows: Array[Control] = []
var _faces: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_players = int(Prefs.get_value("offline_players", 4))
	_duration = int(Prefs.get_value("offline_duration", 5))
	_levels = Prefs.get_value("offline_levels", [1, 1, 1, 1])
	_level_entry = str(Prefs.get_value("offline_level", _level_entry))
	_difficulty = int(Prefs.get_value("offline_difficulty", 1))
	_mode = str(Prefs.get_value("offline_mode", "rush"))
	if not _mode in GameConfig.MODES:
		_mode = "rush"
	_quota = int(Prefs.get_value("offline_quota", GameConfig.RACE_QUOTA))
	var box := HomeKit.page(self, 10)
	box.add_child(HomeKit.title_plate(Lang.t("Solo"), "gamepad"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var pad := MarginContainer.new()   # place pour les ombres des panneaux
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["top", "left", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 6)
	scroll.add_child(pad)
	var panels := VBoxContainer.new()
	panels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panels.add_theme_constant_override("separation", 14)
	pad.add_child(panels)

	# --- Configuration de partie.
	var game := _rows()
	var modes := GameConfig.MODES.map(func(m: String) -> Array: return [GameConfig.MODE_NAMES[m], m])
	game.add_child(_selector(Lang.t("Mode"), "flag", modes, maxi(0, GameConfig.MODES.find(_mode)), func(v: Variant) -> void:
		_mode = str(v)
		_refresh()))
	_mode_hint = HomeKit.text("", 22, Color(0.88, 0.85, 0.92))
	_mode_hint.add_theme_constant_override("outline_size", 6)
	_mode_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.add_child(_mode_hint)
	var quotas := GameConfig.RACE_QUOTAS.map(func(q: int) -> Array: return [Lang.t("%d points") % q, q])
	_quota_row = _selector(Lang.t("Quota"), "", quotas, maxi(0, GameConfig.RACE_QUOTAS.find(_quota)),
		func(v: Variant) -> void: _quota = int(v))
	game.add_child(_quota_row)
	var levels := LevelData.menu_entries(true).map(func(o: Array) -> Array: return [Lang.level(str(o[0])), o[1]])
	game.add_child(_selector(Lang.t("Grotte"), "cave", levels,
		maxi(0, levels.map(func(o: Array) -> String: return o[1]).find(_level_entry)),
		func(v: Variant) -> void:
			_level_entry = str(v)
			_refresh()))
	_difficulty_row = _selector(Lang.t("Difficulté"), "difficulty", LevelData.DIFFICULTIES, clampi(_difficulty - 1, 0, 4),
		func(v: Variant) -> void: _difficulty = int(v))
	game.add_child(_difficulty_row)
	game.add_child(_selector(Lang.t("Durée"), "stopwatch", DURATIONS,
		maxi(0, DURATIONS.map(func(o: Array) -> int: return o[1]).find(_duration)),
		func(v: Variant) -> void: _duration = int(v)))
	panels.add_child(TabbedPanel.new(HomeKit.tab(Lang.t("Configuration de partie"), "pickaxes"), HomeKit.stone_panel(game, 40)))

	# --- Joueurs : leur nombre, P1 (toi ou un bot), puis le niveau de chaque bot.
	var team := _rows()
	team.add_child(_selector(Lang.t("Nombre"), "players", [["1", 1], ["2", 2], ["3", 3], ["4", 4]], _players - 1,
		func(v: Variant) -> void:
			_players = int(v)
			_refresh()))
	team.add_child(_selector(Lang.t("P1 (toi)"), "", [[Lang.t("Humain"), false], [Lang.t("Bot"), true]], 0, func(v: Variant) -> void:
		_p1_bot = bool(v)
		_refresh(), 0))
	for i in 4:
		var row := _selector(Lang.t("P%d bot") % (i + 1), "", LEVEL_OPTIONS, int(_levels[i]),
			func(v: Variant) -> void: _levels[i] = int(v), i)
		_level_rows.append(row)
		team.add_child(row)
	panels.add_child(TabbedPanel.new(HomeKit.tab(Lang.t("Joueurs"), "group"), HomeKit.stone_panel(team, 40)))

	var play := HomeKit.button(Lang.t("Jouer"), BevelStyle.Kind.GOLD, 96)
	play.add_theme_font_size_override("font_size", 54)
	play.pressed.connect(_play)
	box.add_child(play)
	var back := HomeKit.button(Lang.t("Retour"), BevelStyle.Kind.STONE, 70)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 400
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)
	_refresh()


func _rows() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	return v


## Ligne de réglage compacte ; avatar >= 0 : portrait du mineur de cette place devant le libellé.
func _selector(caption: String, icon_name: String, options: Array, index: int, on_change: Callable,
		avatar := -1) -> PanelContainer:
	var row := HomeKit.selector(caption, icon_name, options, index, on_change, true,
		132.0 if icon_name != "" or avatar >= 0 else 198.0, 44.0)
	if avatar >= 0:
		var face := Control.new()
		face.custom_minimum_size = Vector2(56, 56)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.draw.connect(func() -> void:
			HomeKit.draw_avatar(face, avatar, MinerSkins.selected() if avatar == 0 and not _p1_bot else 0))
		_faces.append(face)
		var line := row.get_child(0)
		line.add_child(face)
		line.move_child(face, 0)
		var cap := line.get_child(1) as Control
	return row


## Textes des constantes, pour l'outil d'extraction (tools/i18n_extract.gd) : traduits à l'affichage.
static func _i18n() -> void:
	Lang.mark("Sécurise le plus de cristaux avant la fin du temps.")
	Lang.mark("Le premier qui sécurise le quota gagne.")
	Lang.mark("La grotte s'effondre : 3 vies, le dernier debout gagne.")
	Lang.mark("Tous ensemble : sécurisez le quota de l'équipe à temps.")


## Une phrase par mode, sous le sélecteur.
const MODE_HINTS := {
	"rush": "Sécurise le plus de cristaux avant la fin du temps.",
	"race": "Le premier qui sécurise le quota gagne.",
	"survival": "La grotte s'effondre : 3 vies, le dernier debout gagne.",
	"expedition": "Tous ensemble : sécurisez le quota de l'équipe à temps.",
}


func _refresh() -> void:
	_difficulty_row.visible = _level_entry.begins_with("series:")
	_quota_row.visible = _mode == "race"
	_mode_hint.text = Lang.t(MODE_HINTS.get(_mode, ""))
	for i in 4:
		_level_rows[i].visible = i < _players and (i > 0 or _p1_bot)
	for f in _faces:
		f.queue_redraw()   # P1 : chapeau du joueur, ou mineur nu s'il est remplacé par un bot


func _play() -> void:
	Prefs.set_value("offline_players", _players)
	Prefs.set_value("offline_duration", _duration)
	Prefs.set_value("offline_levels", _levels)
	Prefs.set_value("offline_level", _level_entry)
	Prefs.set_value("offline_difficulty", _difficulty)
	Prefs.set_value("offline_mode", _mode)
	Prefs.set_value("offline_quota", _quota)
	var players := []
	var nick := str(Prefs.get_value("name", Lang.t("Mineur")))
	for i in _players:
		if i == 0 and not _p1_bot:
			players.append({"id": 1, "name": nick if nick != "" else Lang.t("Mineur"), "bot": -1, "look": MinerSkins.selected()})
		else:
			var lv := int(_levels[i])
			players.append({"id": -(i + 1), "name": "Bot %s" % BotController.LEVEL_NAMES[lv], "bot": lv})
	play_requested.emit({
		"level": LevelData.resolve(_level_entry, _difficulty),
		"duration_ticks": _duration * 60 * GameConfig.TICK_RATE,
		"players": players,
		"seed": int(Time.get_unix_time_from_system()) & 0x7FFFFFFF,
		"mode": _mode,
		"quota": _quota if _mode == "race" else 0,
	})
