extends SceneTree
## Déblocage des tenues (09/12 au soir) : vérifie les nouvelles conditions (Tutoriel, étoiles, niveaux terminés),
## que rien de déjà gagné n'est repris, et que chaque élément n'est annoncé qu'une fois ; puis capture l'annonce
## sur l'écran de fin d'un niveau (femme puis homme) et le profil « Mon mineur ».
##   godot --path . --rendering-driver opengl3 --script res://tests/unlock_shots.gd -- <dossier>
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
	var tuto_files: Array = Adventure.levels(Adventure.TUTORIAL).map(func(p: String) -> String: return p.get_file())
	var adv_files: Array = Adventure.levels(Adventure.ADVENTURE).map(func(p: String) -> String: return p.get_file())

	# Ancienne progression : 1-5 en 3 étoiles (ancienne tenue d'aventurier), difficulté 1 finie (ancien viking).
	_reset({}, {})
	var adv := {}
	for f: String in adv_files:
		if f.begins_with("original-1-"):
			adv[f] = 3 if f == "original-1-005.json" else 1
	Prefs.set_value(Adventure.ADVENTURE, adv)
	Prefs.set_value("outfits", null)
	var stars := Adventure.total_stars()
	_check("migration : %d étoiles, tenues aventurier + viking gardées" % stars,
		MinerSkins.costume_unlocked(1) and MinerSkins.costume_unlocked(2))
	_check("migration : rien à annoncer", MinerSkins.new_unlocks().is_empty())
	Prefs.set_value(Adventure.ADVENTURE, {})
	_check("migration : gardées même sans la progression", MinerSkins.costume_unlocked(1) and MinerSkins.costume_unlocked(2))

	# Nouvelles règles, depuis zéro.
	_reset({}, {})
	_check("départ : mineur + casque seulement", MinerSkins.unlocked_count() == 2)
	_check("départ : rien à annoncer", MinerSkins.new_unlocks().is_empty())
	_set_stars(8)
	_check("8 étoiles : pas de chapeau", not MinerSkins.helmet_unlocked(1))
	_set_stars(9)
	_check("9 étoiles : chapeau d'aventurier", MinerSkins.helmet_unlocked(1) and not MinerSkins.costume_unlocked(1))
	var news := MinerSkins.new_unlocks()
	_check("9 étoiles : annonce du chapeau", news.size() == 1 and news[0].kind == "helmet" and news[0].index == 1)
	_check("annoncé une seule fois", MinerSkins.new_unlocks().is_empty())
	var tuto := {}
	for f: String in tuto_files:
		tuto[f] = 1
	Prefs.set_value(Adventure.TUTORIAL, tuto)
	_check("tutoriel fini (16 étoiles) : tenue d'aventurier", MinerSkins.costume_unlocked(1))
	_set_stars(24)
	_check("24 étoiles : pas de viking", not MinerSkins.costume_unlocked(2))
	_set_stars(25)
	_check("25 étoiles : tenue viking", MinerSkins.costume_unlocked(2) and not MinerSkins.helmet_unlocked(2))
	_set_stars(40)
	_check("40 étoiles : casque à cornes", MinerSkins.helmet_unlocked(2) and not MinerSkins.costume_unlocked(3))
	_set_stars(60)
	_check("60 étoiles : chevalier", MinerSkins.costume_unlocked(3) and not MinerSkins.helmet_unlocked(3))
	_set_stars(80)
	_check("80 étoiles : heaume", MinerSkins.helmet_unlocked(3) and not MinerSkins.costume_unlocked(4))
	news = MinerSkins.new_unlocks()
	_check("annonces : aventurier, viking, cornes, chevalier, heaume (%d)" % news.size(), news.size() == 5)
	var all := {}
	for f: String in adv_files.slice(0, 99):
		all[f] = 1
	Prefs.set_value(Adventure.ADVENTURE, all)
	_check("99 niveaux finis : pas d'astronaute (%d)" % Adventure.levels_done(Adventure.ADVENTURE),
		Adventure.levels_done(Adventure.ADVENTURE) == 99
		and not MinerSkins.costume_unlocked(4))
	all[adv_files[99]] = 1
	Prefs.set_value(Adventure.ADVENTURE, all)
	_check("100 niveaux finis : astronaute", MinerSkins.costume_unlocked(4) and MinerSkins.helmet_unlocked(4))
	news = MinerSkins.new_unlocks()
	# (100 niveaux à 1 étoile = 100 étoiles : le Père Noël arrive en même temps, voir noel_shots.gd)
	_check("astronaute annoncé sans son casque", news.any(func(n: Dictionary) -> bool:
		return n.kind == "costume" and n.index == 4) and not news.any(func(n: Dictionary) -> bool:
		return n.kind == "helmet" and n.index == 4))
	# 140 étoiles : dinosaure (120, voir dino_shots.gd) et super-héros (140, hero_shots.gd), pour que tout soit gagné
	for f: String in adv_files.slice(0, 20):
		all[f] = 3
	Prefs.set_value(Adventure.ADVENTURE, all)
	MinerSkins.new_unlocks()
	Prefs.set_value(Adventure.TUTORIAL, {})
	Prefs.set_value(Adventure.ADVENTURE, {})
	_check("progression effacée : tout reste gagné", MinerSkins.unlocked_count() == MinerSkins.item_count())
	print("déblocages : %d vérification(s) en échec" % _fails)

	# Scène : Tutoriel fini et 30 étoiles depuis la dernière partie -> la fin du niveau annonce la tenue
	# d'aventurier, le chapeau et la tenue viking. Personnage : femme.
	_reset({}, {})
	MinerSkins.new_unlocks()
	Prefs.set_value(Adventure.TUTORIAL, tuto)
	_set_stars(30)
	Prefs.set_value("gender", 1)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _reset(tuto: Dictionary, adv: Dictionary) -> void:
	Prefs.set_value("adventure_layout", 3)
	Prefs.set_value(Adventure.TUTORIAL, tuto)
	Prefs.set_value(Adventure.ADVENTURE, adv)
	Prefs.set_value("costume", 0)
	Prefs.set_value("helmet", 0)
	Prefs.set_value("gender", 0)
	Prefs.set_value("outfits", null)


## Étoiles de l'Aventure seule : n, 3 par niveau, le reste sur le dernier.
func _set_stars(n: int) -> void:
	var left := n   # Aventure seule (le Tutoriel ne compte pas)
	var adv := {}
	for path: String in Adventure.levels(Adventure.ADVENTURE):
		if left <= 0:
			break
		adv[path.get_file()] = mini(3, left)
		left -= 3
	Prefs.set_value(Adventure.ADVENTURE, adv)


func _check(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		push_error("ÉCHEC : " + what)


func _game() -> Node:
	return _main.current


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		20:
			_main.start_game(AdventureMenu.level_config(0, Adventure.ADVENTURE))
		60:
			_game()._show_results()
		64:
			_shot("annonce_apparition.png")
		90:
			_shot("annonce_tenue_femme_1.png")
		120:
			_shot("annonce_tenue_femme_2.png")
		140:
			_press("Wear")   # porte la tenue d'aventurier
		170:
			_shot("annonce_tenue_femme_suivante.png")
			_check("tenue portée", MinerSkins.selected_costume() == 1)
			_press("Continue")
		175:
			_press("Continue")
		180:
			_check("annonce refermée", not is_instance_valid(_game()._announce))
			_shot("annonce_fin.png")
			# Homme : le heaume (80 étoiles) avec la tenue portée.
			Prefs.set_value("gender", 0)
			_set_stars(80)
			MinerSkins.new_unlocks()   # chevalier, cornes : déjà annoncés
			Prefs.set_value("outfits", (Prefs.get_value("outfits", []) as Array).filter(
				func(k: String) -> bool: return k != "helmet:heaume"))
			_game()._show_results()
		230:
			_shot("annonce_heaume_homme.png")
			_press("Continue")
		240:
			_main.show_profile("miner")
		260:
			_main.current._costume = 4   # astronaute : encore verrouillé
			_main.current._refresh_miner()
		266:
			_shot("profil_conditions.png")
			_restore()
			quit(1 if _fails > 0 else 0)
	return false


func _press(button: String) -> void:
	var a: Node = _game()._announce
	if not is_instance_valid(a):
		_check("annonce ouverte pour " + button, false)
		return
	var b := a.find_child(button, true, false) as Button
	_check("bouton " + button, b != null)
	if b != null:
		b.pressed.emit()


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture ", file)


func _restore() -> void:
	if _prefs.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Prefs.PATH))
	else:
		var f := FileAccess.open(Prefs.PATH, FileAccess.WRITE)
		f.store_buffer(_prefs)
