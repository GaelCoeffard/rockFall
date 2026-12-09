extends SceneTree
## Tenues et couvre-chefs (07/12 au soir) : vérifie les déblocages par le Tutoriel et l'Aventure, puis capture
## la section « Mon mineur » du profil.
##   godot --path . --script res://tests/outfit_shots.gd -- <dossier>
## Progression simulée (règles du 09/12, étoiles de l'Aventure seule) : Tutoriel terminé, puis 10 niveaux de l'Aventure à 3 étoiles.
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	Prefs.set_value("adventure_layout", 3)
	Prefs.set_value(Adventure.TUTORIAL, {})
	Prefs.set_value(Adventure.ADVENTURE, {})
	Prefs.set_value("costume", 2)   # viking, encore verrouillé
	Prefs.set_value("helmet", 1)
	Prefs.set_value("outfits", null)   # liste des éléments gagnés recréée d'après la progression vide
	_check("départ : tout verrouillé sauf le mineur", MinerSkins.selected() == 0 and MinerSkins.unlocked_count() == 2)
	var tuto := {}
	for path: String in Adventure.levels(Adventure.TUTORIAL):
		tuto[path.get_file()] = 1
	Prefs.set_value(Adventure.TUTORIAL, tuto)
	_check("tutoriel fini : tenue d'aventurier, pas le chapeau (étoiles de l'Aventure seule)",
		MinerSkins.costume_unlocked(1) and not MinerSkins.helmet_unlocked(1))
	var adv := {}
	for path: String in Adventure.levels(Adventure.ADVENTURE).slice(0, 10):
		adv[path.get_file()] = 3
	Prefs.set_value(Adventure.ADVENTURE, adv)
	_check("%d étoiles : chapeau, tenue viking, pas le casque" % Adventure.total_stars(Adventure.ADVENTURE),
		MinerSkins.helmet_unlocked(1) and MinerSkins.costume_unlocked(2) and not MinerSkins.helmet_unlocked(2))
	_check("pas encore le chevalier ni l'astronaute", not MinerSkins.costume_unlocked(3) and not MinerSkins.costume_unlocked(4))
	_check("choix gardé : viking + chapeau d'aventurier", MinerSkins.selected() == MinerSkins.code(2, 1))
	_check("astronaute : casque imposé", MinerSkins.helmet_of(MinerSkins.code(4, 1)) == 4)
	_check("couvre-chef réservé refusé seul", MinerSkins.helmet_of(MinerSkins.code(0, 4)) == 0)
	print("tenues : %d vérification(s) en échec" % _fails)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _check(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		push_error("ÉCHEC : " + what)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		60:
			_main.show_profile("miner")
		70:
			_shot("tenues_profil.png")
			_main.current._helmet = 2   # casque à cornes : encore verrouillé
			_main.current._refresh_miner()
		76:
			_shot("tenues_verrouille.png")
			_main.current._costume = 4
			_main.current._refresh_miner()
		82:
			_shot("tenues_astronaute.png")
			_restore()
			quit(1 if _fails > 0 else 0)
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
