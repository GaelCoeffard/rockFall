extends SceneTree
## Page Aventure refaite (09/12) : captures de l'Aventure (page 1, page 2 après la flèche) et du Tutoriel,
## avec une progression de test ; vérifie pages, sélection et bouton Jouer.
##   godot --path . --script res://tests/adventure_menu_shots.gd -- <dossier> [largeur hauteur]
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _fail := 0
var _played := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() >= 3:
		DisplayServer.window_set_size(Vector2i(int(args[1]), int(args[2])))
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	var levels := Adventure.levels(Adventure.ADVENTURE)
	var prog := {}
	for i in 3:
		prog[levels[i].get_file()] = 3
	prog[levels[4].get_file()] = 3
	prog[levels[5].get_file()] = 1
	Prefs.set_value("adventure", prog)
	Prefs.set_value("tutorial", {"01.json": 3, "02.json": 2})
	Prefs.set_value("adventure_layout", 3)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		60:
			_main.show_adventure()
		90:
			var m: Control = _main.current
			_check(m.get("_chosen") == 3, "niveau 4 choisi (premier ouvert sans étoile)")
			_check(m.get("_cards").size() == 20, "20 cartes sur la page")
			_shot("aventure_page1.png")
			m.get("_cards")[1].pressed.emit()
			_check(m.get("_chosen") == 1, "toucher une carte la choisit")
			m.get("_cards")[10].pressed.emit()
			_check(m.get("_chosen") == 1, "carte fermée : rien ne change")
			for con: Dictionary in m.play_requested.get_connections():   # ne pas lancer la partie pour de vrai
				m.play_requested.disconnect(con.callable)
			m.play_requested.connect(func(cfg: Dictionary) -> void: _played = cfg)
			m.get("_play").pressed.emit()
			_check(int(_played.get("adventure_index", -1)) == 1, "Jouer lance le niveau choisi")
			m.get("_cards")[3].pressed.emit()
		95:
			_shot("aventure_choix.png")
			_main.current.get("_next").pressed.emit()
		110:
			var m: Control = _main.current
			_check(m.get("_page") == 1 and m.get("_cards").has(20), "flèche : page 2 (niveaux 21 à 40)")
			_check(m.get("_chosen") == -1 and m.get("_play").disabled, "page fermée : Jouer désactivé")
			_shot("aventure_page2.png")
			_main.show_adventure(Adventure.TUTORIAL)
		130:
			var m: Control = _main.current
			_check(m.get("_cards").size() == 16 and not m.get("_prev").visible, "Tutoriel : une page de 16, sans flèches")
			_shot("tutoriel_page.png")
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
