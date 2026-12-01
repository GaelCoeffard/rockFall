class_name OfflineMenu
extends Control
## Écran « Hors ligne » (CdC §18) : mode, grotte, nombre et niveau des bots, durée, lancer, retour.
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
	UiKit.background(self)
	var box := UiKit.column(self, 18)
	box.add_child(UiKit.title("Hors ligne", 64))
	var modes := GameConfig.MODES.map(func(m: String) -> Array: return [GameConfig.MODE_NAMES[m], m])
	box.add_child(UiKit.selector("Mode", modes, maxi(0, GameConfig.MODES.find(_mode)), func(v: Variant) -> void:
		_mode = str(v)
		_refresh()))
	_mode_hint = UiKit.label("", 22, Color(0.85, 0.8, 0.7))
	_mode_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_mode_hint)
	var quotas := GameConfig.RACE_QUOTAS.map(func(q: int) -> Array: return ["%d points" % q, q])
	_quota_row = UiKit.selector("Quota", quotas, maxi(0, GameConfig.RACE_QUOTAS.find(_quota)),
		func(v: Variant) -> void: _quota = int(v))
	box.add_child(_quota_row)
	var levels := LevelData.menu_entries(true)
	box.add_child(UiKit.selector("Grotte", levels, maxi(0, levels.map(func(o: Array) -> String: return o[1]).find(_level_entry)),
		func(v: Variant) -> void:
			_level_entry = str(v)
			_refresh()))
	_difficulty_row = UiKit.selector("Difficulté", LevelData.DIFFICULTIES, clampi(_difficulty - 1, 0, 4),
		func(v: Variant) -> void: _difficulty = int(v))
	box.add_child(_difficulty_row)
	box.add_child(UiKit.selector("Durée", DURATIONS, maxi(0, DURATIONS.map(func(o: Array) -> int: return o[1]).find(_duration)),
		func(v: Variant) -> void: _duration = int(v)))
	box.add_child(UiKit.selector("Joueurs", [["1", 1], ["2", 2], ["3", 3], ["4", 4]], _players - 1,
		func(v: Variant) -> void:
			_players = int(v)
			_refresh()))
	box.add_child(UiKit.selector("P1 (toi)", [["Humain", false], ["Bot", true]], 0, func(v: Variant) -> void:
		_p1_bot = bool(v)
		_refresh()))
	for i in 4:
		var row := UiKit.selector("P%d bot" % (i + 1), LEVEL_OPTIONS, int(_levels[i]), func(v: Variant) -> void: _levels[i] = int(v))
		_level_rows.append(row)
		box.add_child(row)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	var play := UiKit.button("Jouer", true)
	play.pressed.connect(_play)
	box.add_child(play)
	var back := UiKit.button("Retour")
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)
	_refresh()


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
	_mode_hint.text = MODE_HINTS.get(_mode, "")
	for i in 4:
		_level_rows[i].visible = i < _players and (i > 0 or _p1_bot)


func _play() -> void:
	Prefs.set_value("offline_players", _players)
	Prefs.set_value("offline_duration", _duration)
	Prefs.set_value("offline_levels", _levels)
	Prefs.set_value("offline_level", _level_entry)
	Prefs.set_value("offline_difficulty", _difficulty)
	Prefs.set_value("offline_mode", _mode)
	Prefs.set_value("offline_quota", _quota)
	var players := []
	var nick := str(Prefs.get_value("name", "Mineur"))
	for i in _players:
		if i == 0 and not _p1_bot:
			players.append({"id": 1, "name": nick if nick != "" else "Mineur", "bot": -1, "look": Looks.selected()})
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
