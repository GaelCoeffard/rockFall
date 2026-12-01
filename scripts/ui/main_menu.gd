class_name MainMenu
extends Control
## Menu principal (CdC §18) : logo, pseudo, créer un salon, rejoindre par code, hors ligne,
## réglages, options avancées (serveur), version.

signal offline_requested
signal create_requested
signal join_requested(code: String)
signal advanced_requested
signal settings_requested
signal adventure_requested
signal looks_requested
signal editor_requested

var name_edit: LineEdit
var code_edit: LineEdit
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.background(self)
	var box := UiKit.column(self, 22)
	box.add_child(UiKit.logo(250))
	var sub := UiKit.label("Ruée vers les cristaux", 32)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(_spacer(20))
	box.add_child(UiKit.label("Pseudo", 28))
	name_edit = UiKit.line_edit(str(Prefs.get_value("name", "Mineur")), 16)
	name_edit.text_changed.connect(func(t: String) -> void: Prefs.set_value("name", t.strip_edges()))
	box.add_child(name_edit)
	box.add_child(_spacer(10))
	var create := UiKit.button("Créer un salon", true)
	create.pressed.connect(func() -> void: create_requested.emit())
	box.add_child(create)
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 14)
	code_edit = UiKit.line_edit("", 4)
	code_edit.placeholder_text = "CODE"
	code_edit.custom_minimum_size = Vector2(200, 96)
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_edit.text_changed.connect(func(t: String) -> void:
		var pos := code_edit.caret_column
		code_edit.text = t.to_upper()
		code_edit.caret_column = pos)
	code_edit.text_submitted.connect(func(_t: String) -> void: _join())
	join_row.add_child(code_edit)
	var join := UiKit.button("Rejoindre", true)
	join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join.pressed.connect(_join)
	join_row.add_child(join)
	box.add_child(join_row)
	var play_row := HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 14)
	var offline := UiKit.button("Hors ligne")
	offline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offline.pressed.connect(func() -> void: offline_requested.emit())
	play_row.add_child(offline)
	var editor := UiKit.button("Éditeur")
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.pressed.connect(func() -> void: editor_requested.emit())
	play_row.add_child(editor)
	box.add_child(play_row)
	var adventure := UiKit.button("Aventure solo  ★ %d / %d" % [Adventure.total_stars(), Adventure.max_stars()])
	adventure.pressed.connect(func() -> void: adventure_requested.emit())
	box.add_child(adventure)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var looks := UiKit.button("Mon mineur")
	looks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	looks.pressed.connect(func() -> void: looks_requested.emit())
	row.add_child(looks)
	var settings := UiKit.button("Réglages")
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func() -> void: settings_requested.emit())
	row.add_child(settings)
	box.add_child(row)
	_status = UiKit.label("", 26, UiKit.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	var bottom := HBoxContainer.new()
	var version := UiKit.label("version %s" % Net.app_version(), 22, Color(0.7, 0.65, 0.6))
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(version)
	var adv := UiKit.button("Options avancées")
	adv.custom_minimum_size = Vector2(0, 64)
	adv.add_theme_font_size_override("font_size", 24)
	adv.pressed.connect(func() -> void: advanced_requested.emit())
	bottom.add_child(adv)
	box.add_child(bottom)


func player_name() -> String:
	var n := name_edit.text.strip_edges()
	return n if not n.is_empty() else "Mineur"


func set_status(text: String) -> void:
	_status.text = text


func _join() -> void:
	var code := code_edit.text.strip_edges().to_upper()
	if code.length() != Net.CODE_LENGTH:
		set_status("Entre le code à 4 lettres du salon.")
		return
	join_requested.emit(code)


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
