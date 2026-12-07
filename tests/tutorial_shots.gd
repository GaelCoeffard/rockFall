extends SceneTree
## Section Tutoriel du solo (07/12) : vérifie que les anciennes étoiles des niveaux NN.json passent au Tutoriel,
## puis capture l'écran Solo, la liste du Tutoriel et celle de l'Aventure.
##   godot --path . --script res://tests/tutorial_shots.gd -- <dossier> [largeur hauteur]
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _fail := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() >= 3:
		DisplayServer.window_set_size(Vector2i(int(args[1]), int(args[2])))
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	# Progression d'avant le 07/12 : tout dans « adventure ».
	Prefs.set_value("adventure", {"01.json": 3, "02.json": 2, "03.json": 1, "15.json": 2, "original-1-001.json": 3,
		"original-1-002.json": 1})
	Prefs.set_value("tutorial", {})
	Prefs.set_value("adventure_layout", 2)
	_check(Adventure.levels(Adventure.TUTORIAL).size() == 16, "16 niveaux dans le Tutoriel")
	_check(Adventure.levels(Adventure.ADVENTURE).size() == 100, "100 niveaux dans l'Aventure")
	_check(Adventure.total_stars(Adventure.TUTORIAL) == 8, "étoiles du Tutoriel migrées (8)")
	_check(Adventure.total_stars(Adventure.ADVENTURE) == 4, "étoiles de l'Aventure gardées (4)")
	_check(Adventure.total_stars() == 12, "total des deux parcours (12, pour les chapeaux)")
	_check(Adventure.is_open(3, Adventure.TUTORIAL) and not Adventure.is_open(4, Adventure.TUTORIAL), "Tutoriel ouvert jusqu'au 4")
	_check(Adventure.is_open(2, Adventure.ADVENTURE) and not Adventure.is_open(3, Adventure.ADVENTURE), "Aventure ouverte jusqu'au 3")
	var cfg := AdventureMenu.level_config(1, Adventure.TUTORIAL)
	_check(Adventure.track_of(cfg.level) == Adventure.TUTORIAL, "niveau du Tutoriel reconnu")
	_check(Adventure.record(cfg.level, 3) and Adventure.total_stars(Adventure.TUTORIAL) == 9, "record dans le Tutoriel")
	_check(Adventure.total_stars(Adventure.ADVENTURE) == 4, "l'Aventure n'a pas bougé")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		60:
			_main.show_solo()
		90:
			_shot("solo_tutoriel.png")
			_main.current.tutorial_requested.emit()
		100:
			_check(_main.current.track == Adventure.TUTORIAL, "le bouton Tutoriel ouvre le Tutoriel")
			_shot("tutoriel_liste.png")
			_main.current.back_requested.emit()
			_main.current.adventure_requested.emit()
		110:
			_check(_main.current.track == Adventure.ADVENTURE, "le bouton Aventure ouvre l'Aventure")
			_shot("aventure_liste.png")
			_restore()
			print("RESULT ", "OK" if _fail == 0 else "FAIL")
			quit(1 if _fail > 0 else 0)
	return false


func _check(ok: bool, what: String) -> void:
	print("OK   " if ok else "FAIL ", what)
	_fail += int(not ok)


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture ", file)


func _restore() -> void:
	if _prefs.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Prefs.PATH))
	else:
		var f := FileAccess.open(Prefs.PATH, FileAccess.WRITE)
		f.store_buffer(_prefs)
