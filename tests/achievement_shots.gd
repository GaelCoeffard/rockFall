extends SceneTree
## Captures des succès (07/12) : onglet « Succès » du profil (haut et plus bas) et notification de déblocage.
##   godot --path . --script res://tests/achievement_shots.gd -- <dossier> [largeur hauteur]
## Les fichiers du joueur (succès, préférences) sont remis comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _saved := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() >= 3:
		DisplayServer.window_set_size(Vector2i(int(args[1]), int(args[2])))
	for p: String in [Achievements.PATH, Prefs.PATH]:
		_saved[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()
	# Une partie de démonstration : quelques succès et des compteurs entamés.
	Achievements.reset()
	for id: String in ["first_shard", "boom", "close_call", "host", "first_contact", "architect"]:
		Achievements.unlock(id)
	Achievements.add("crystals", 412)
	Achievements.add("pushes", 37)
	Achievements.add("moves", 2650)
	Achievements.add("supports", 12)
	Achievements.pending.clear()
	var adv := {}
	for p: String in Achievements.difficulty_levels(1):
		adv[p.get_file()] = 3
	for p: String in Achievements.difficulty_levels(2).slice(0, 7):
		adv[p.get_file()] = 2
	Prefs.set_value("adventure_layout", 3)
	Prefs.set_value(Adventure.ADVENTURE, adv)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		60:
			_main.show_profile("achievements")
			Achievements.pending.clear()
		70:
			_shot("succes_profil_haut.png")
			_main.current._scroll.scroll_vertical = 1500
		76:
			_shot("succes_profil_aventure.png")
			_main.current._scroll.scroll_vertical = 4200
		82:
			_shot("succes_profil_bas.png")
			_main.show_main_menu()
			Achievements.unlock("diff2_done")
		110:
			_shot("succes_notification.png")
			_restore()
			quit(0)
	return false


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture ", file)


func _restore() -> void:
	for p: String in _saved:
		var bytes: PackedByteArray = _saved[p]
		if bytes.is_empty():
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_buffer(bytes)
			f.close()
	Achievements.reload_file()
