class_name LobbyMenu
extends Control
## Salon en ligne : code à donner aux autres, mineurs (P1 à P4, joueurs et bots), réglages de la partie
## (grotte, durée : choisis par l'hôte) et lancement. Les bots sont ajoutés par l'hôte et joués par le serveur.

signal leave_requested

const DURATIONS := [["2 min", 2], ["3 min", 3], ["5 min", 5], ["8 min", 8]]
const LEVEL_OPTIONS := [["Facile", 0], ["Normal", 1], ["Difficile", 2]]

var _code: Label
var _dynamic: VBoxContainer
var _status: Label
var _bot_level := 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bot_level = int(Prefs.get_value("lobby_bot_level", 1))
	UiKit.background(self)
	var box := UiKit.column(self, 12)
	box.add_child(UiKit.title("Salon", 48))
	var code_row := HBoxContainer.new()
	code_row.alignment = BoxContainer.ALIGNMENT_CENTER
	code_row.add_theme_constant_override("separation", 30)
	_code = UiKit.label(Net.room_code, 84, UiKit.ACCENT)
	code_row.add_child(_code)
	var copy := UiKit.button("Copier")
	copy.custom_minimum_size = Vector2(170, 80)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Net.room_code)
		set_status("Code copié !"))
	code_row.add_child(copy)
	box.add_child(code_row)
	var hint := UiKit.label("Donne ce code aux autres joueurs.", 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	# Défilement : avec le mode et le quota (phase 8), les réglages peuvent dépasser l'écran.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_dynamic = VBoxContainer.new()
	_dynamic.add_theme_constant_override("separation", 14)
	_dynamic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_dynamic)
	_status = UiKit.label("", 26, UiKit.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	var leave := UiKit.button("Quitter le salon")
	leave.pressed.connect(func() -> void: leave_requested.emit())
	box.add_child(leave)
	Net.room_state_changed.connect(_refresh)
	_refresh()


func set_status(text: String) -> void:
	_status.text = text


func _refresh() -> void:
	_code.text = Net.room_code
	for c in _dynamic.get_children():
		c.queue_free()
	var host := Net.is_host()
	_dynamic.add_child(UiKit.label("Mineurs (%d / %d)" % [Net.room_players.size(), GameConfig.MAX_PLAYERS], 30))
	for i in Net.room_players.size():
		var p: Dictionary = Net.room_players[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var tag := ""
		if int(p.id) == Net.room_host:
			tag = "  (hôte)"
		elif int(p.id) == Net.my_id():
			tag = "  (toi)"
		var l := UiKit.label("P%d  %s%s" % [i + 1, p.name, tag], 32, GameConfig.PLAYER_COLORS[i % GameConfig.PLAYER_COLORS.size()])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if host and int(p.bot) >= 0 and not Net.room_playing:
			var rm := UiKit.button("Retirer")
			rm.custom_minimum_size = Vector2(150, 64)
			rm.add_theme_font_size_override("font_size", 26)
			var bid := int(p.id)
			rm.pressed.connect(func() -> void: Net.remove_bot(bid))
			row.add_child(rm)
		_dynamic.add_child(row)
	var full := Net.room_players.size() >= GameConfig.MAX_PLAYERS
	if host and not full and not Net.room_playing:
		_dynamic.add_child(UiKit.selector("Niveau bot", LEVEL_OPTIONS, _bot_level, func(v: Variant) -> void:
			_bot_level = int(v)
			Prefs.set_value("lobby_bot_level", _bot_level)))
		var add := UiKit.button("+ Ajouter un bot")
		add.pressed.connect(func() -> void: Net.add_bot(_bot_level))
		_dynamic.add_child(add)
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
	if host and not Net.room_playing:
		var modes := GameConfig.MODES.map(func(m: String) -> Array: return [GameConfig.MODE_NAMES[m], m])
		_dynamic.add_child(UiKit.selector("Mode", modes, maxi(0, GameConfig.MODES.find(mode)),
			func(v: Variant) -> void: Net.set_settings({"mode": str(v)})))
		if mode == "race":
			var quotas := GameConfig.RACE_QUOTAS.map(func(q: int) -> Array: return ["%d points" % q, q])
			_dynamic.add_child(UiKit.selector("Quota", quotas, maxi(0, GameConfig.RACE_QUOTAS.find(quota)),
				func(v: Variant) -> void: Net.set_settings({"quota": int(v)})))
		_dynamic.add_child(UiKit.selector("Grotte", levels, level_index,
			func(v: Variant) -> void: Net.set_settings({"level": LevelData.resolve(str(v), difficulty)})))
		if not series.is_empty():
			_dynamic.add_child(UiKit.selector("Difficulté", LevelData.DIFFICULTIES, clampi(difficulty - 1, 0, 4),
				func(v: Variant) -> void: Net.set_settings({"level": LevelData.resolve(entry, int(v))})))
		_dynamic.add_child(UiKit.selector("Durée", DURATIONS, dur_index,
			func(v: Variant) -> void: Net.set_settings({"duration_min": int(v)})))
	else:
		var mode_text: String = GameConfig.MODE_NAMES.get(mode, "Ruée")
		if mode == "race":
			mode_text += " (%d points)" % quota
		_dynamic.add_child(UiKit.label("Mode : %s" % mode_text, 30))
		_dynamic.add_child(UiKit.label("Grotte : %s" % (LevelData.level_name(level) if level != "" else "…"), 30))
		_dynamic.add_child(UiKit.label("Durée : %s" % DURATIONS[dur_index][0], 30))
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dynamic.add_child(filler)
	if Net.room_playing:
		_dynamic.add_child(UiKit.label("Partie en cours…", 30, UiKit.ACCENT))
	elif host:
		var start := UiKit.button("Lancer la partie", true)
		start.pressed.connect(func() -> void: Net.start_match())
		_dynamic.add_child(start)
	else:
		var wait := UiKit.label("En attente de l'hôte…", 30, UiKit.ACCENT)
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dynamic.add_child(wait)
