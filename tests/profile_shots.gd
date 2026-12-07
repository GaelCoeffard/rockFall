extends SceneTree
## Captures du profil (07/12) : accueil avec le portrait-bouton, profil (Mon mineur, Succès), puis vérifie
## que toucher le portrait ouvre bien le profil.
##   godot --path . --script res://tests/profile_shots.gd -- <dossier> [largeur hauteur]
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() >= 3:
		DisplayServer.window_set_size(Vector2i(int(args[1]), int(args[2])))
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		90:
			_shot("profil_accueil.png")
			_main.current._avatar.pressed.emit()
		96:
			if _screen() != &"ProfileMenu":
				push_error("le portrait n'ouvre pas le profil")
				quit(1)
			_shot("profil_mineur.png")
			_main.current._open("achievements")
		100:
			_shot("profil_succes.png")
			_main.current._open("miner")
			_main.current.back_requested.emit()
		104:
			if _screen() != &"MainMenu":
				push_error("Retour ne revient pas à l'accueil")
			_restore()
			quit(0)
	return false


## Nom de classe de l'écran affiché (pas de type MainMenu ici : il dépend de l'autoload Net, absent avec --script).
func _screen() -> StringName:
	return _main.current.get_script().get_global_name()


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture ", file)


func _restore() -> void:
	if _prefs.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Prefs.PATH))
	else:
		var f := FileAccess.open(Prefs.PATH, FileAccess.WRITE)
		f.store_buffer(_prefs)
