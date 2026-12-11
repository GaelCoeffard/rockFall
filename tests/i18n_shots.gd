extends SceneTree
## Captures des écrans en anglais (11/12) pour repérer les textes non traduits ou trop longs.
##   godot --path . --script res://tests/i18n_shots.gd -- <dossier> [langue] [largeur hauteur]
## langue : en (par défaut) ou fr. Les préférences du joueur (user://prefs.cfg) sont remises comme avant.

var _out := "user://"
var _lang := "en"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _steps: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		_out = args[0]
	if args.size() >= 2:
		_lang = args[1]
	if args.size() >= 4:
		DisplayServer.window_set_size(Vector2i(int(args[2]), int(args[3])))
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	Settings.set_value("language", _lang)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_steps = [
		["accueil", func() -> void: pass],
		["solo", func() -> void: _main.show_solo()],
		["aventure", func() -> void: _main.show_adventure()],
		["tutoriel", func() -> void: _main.show_adventure(Adventure.TUTORIAL)],
		["partie_libre", func() -> void: _main.show_offline_menu()],
		["reglages", func() -> void: _main.show_settings()],
		["profil", func() -> void: _main.show_profile()],
		["succes", func() -> void: _main.show_profile("achievements")],
		["options_avancees", func() -> void: _main.show_advanced()],
		["editeur_menu", func() -> void: _main.show_editor_menu()],
		["editeur", func() -> void: _main.show_editor({"data": UserLevels.blank(20, 13, true), "path": ""})],
		["editeur_reglages", func() -> void: _main.current._open_settings()],
		["partie", func() -> void: _main.start_game(AdventureMenu.level_config(0, Adventure.TUTORIAL))],
		["pause", func() -> void: _main.current.open_pause_menu()],
		["resultats", func() -> void:
			_main.current.close_pause_menu()
			_main.current._show_results()],
	]


func _process(_delta: float) -> bool:
	_frame += 1
	var i := _frame / 30 - 2
	if _frame % 30 == 0 and i >= 0:
		if i > 0:
			_shot("%02d_%s_%s.png" % [i, _steps[i - 1][0], _lang])
		if i < _steps.size():
			_steps[i][1].call()
		else:
			_restore()
			quit(0)
	return false


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture ", file)


func _restore() -> void:
	if _prefs.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Prefs.PATH))
	else:
		var f := FileAccess.open(Prefs.PATH, FileAccess.WRITE)
		f.store_buffer(_prefs)
		f.close()
