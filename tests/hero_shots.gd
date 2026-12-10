extends SceneTree
## Skin Super-héros (10/12) : tenue « hero » + « Masque de super-héros », débloqués ensemble à 140 étoiles de
## l'Aventure (le Tutoriel ne compte pas). Vérifie le déblocage et l'annonce unique, puis capture les planches (homme et
## femme, 4 couleurs), le profil « Mon mineur », l'annonce de fin de niveau et une partie.
##   godot --path . --rendering-driver opengl3 --script res://tests/hero_shots.gd -- <dossier>
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

const NOEL := 7      ## indice de la tenue hero dans MinerSkins.COSTUMES
const BONNET := 7    ## indice du masque dans MinerSkins.HELMETS

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _fails := 0
var _c: Control
var _body := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	_check("catalogue", MinerSkins.COSTUMES[NOEL].id == "hero" and MinerSkins.HELMETS[BONNET].id == "masque")
	var look := MinerSkins.code(NOEL, BONNET, 1)
	_check("code look (femme, super-héros, masque) = %d" % look, MinerSkins.costume_of(look) == NOEL
		and MinerSkins.helmet_of(look) == BONNET and MinerSkins.gender_of(look) == 1)
	_check("solo : bleu d'origine (couleurs de J1)", MinerSkins._tint(MinerSkins.COSTUMES[NOEL], MinerSkins.SOLO)
		== MinerSkins.ORIGINAL and MinerSkins._tint(MinerSkins.HELMETS[BONNET], MinerSkins.SOLO) == MinerSkins.ORIGINAL)
	_check("masque : coiffure entière", MinerSkins.HELMETS[BONNET].get("bare", false)
		and MinerSkins.HELMETS[BONNET].body == "body_bare.png")
	_check("solo : autres tenues aux couleurs de J1", MinerSkins._tint(MinerSkins.COSTUMES[0], MinerSkins.SOLO)
		== MinerSkins.TINTS[0])
	var ed: GDScript = load("res://scripts/editor/skin_editor.gd")
	var lay: Dictionary = ed.layers_for(1, NOEL, BONNET)
	_check("éditeur de skins : femme masquée = corps et cheveux tête nue", str(lay.body.path).ends_with("femme/body_nue.png")
		and str(lay.hair.path).ends_with("femme/hair_nue.png") and str(lay.hat.path).ends_with("femme/masque_hat.png"))
	lay = ed.layers_for(0, NOEL, BONNET)
	_check("éditeur de skins : homme masqué", str(lay.body.path).ends_with("miner/body_bare.png")
		and str(lay.suit.path).ends_with("hero_suit.png") and str(lay.body_mask.path).ends_with("hero_body_mask.png"))
	_reset()
	var tuto := {}
	for path: String in Adventure.levels(Adventure.TUTORIAL):
		tuto[path.get_file()] = 1
	Prefs.set_value(Adventure.TUTORIAL, tuto)
	MinerSkins.new_unlocks()
	_set_stars(100)
	MinerSkins.new_unlocks()   # Père Noël
	_set_stars(120)
	MinerSkins.new_unlocks()   # Dinosaure
	_set_stars(139)
	_check("139 étoiles (+16 du Tutoriel) : pas encore", not MinerSkins.costume_unlocked(NOEL)
		and not MinerSkins.helmet_unlocked(BONNET))
	_check("rien du super-héros annoncé", not _has_noel(MinerSkins.new_unlocks()))
	_set_stars(140)
	_check("140 étoiles : tenue et masque", MinerSkins.costume_unlocked(NOEL) and MinerSkins.helmet_unlocked(BONNET))
	var news := MinerSkins.new_unlocks()
	_check("annonce : tenue puis masque", news.size() == 2 and news[0].kind == "costume" and news[0].index == NOEL
		and news[1].kind == "helmet" and news[1].index == BONNET)
	_check("annoncés une seule fois", MinerSkins.new_unlocks().is_empty())
	Prefs.set_value(Adventure.ADVENTURE, {})
	_check("progression effacée : gardés", MinerSkins.costume_unlocked(NOEL) and MinerSkins.helmet_unlocked(BONNET))
	print("Super-héros : %d vérification(s) en échec" % _fails)
	root.size = Vector2i(1280, 1000)
	_c = Control.new()
	_c.size = Vector2(1280, 1000)
	_c.draw.connect(_draw)
	root.add_child(_c)


func _has_noel(news: Array) -> bool:
	return news.any(func(n: Dictionary) -> bool: return n.index == NOEL)


func _reset() -> void:
	Prefs.set_value("adventure_layout", 3)
	Prefs.set_value(Adventure.TUTORIAL, {})
	Prefs.set_value(Adventure.ADVENTURE, {})
	Prefs.set_value("costume", 0)
	Prefs.set_value("helmet", 0)
	Prefs.set_value("gender", 0)
	Prefs.set_value("outfits", null)


## Étoiles de l'Aventure seule : 3 par niveau, le reste sur le dernier.
func _set_stars(n: int) -> void:
	var left := n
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


## Planche : 4 couleurs (lignes) x 4 directions x 4 images.
func _draw() -> void:
	if _c == null:
		return
	_c.draw_rect(Rect2(Vector2.ZERO, _c.size), Color(0.22, 0.2, 0.24))
	for slot in 4:
		for row in 4:
			for f in 4:
				var center := Vector2(46 + (row * 4 + f) * 79, 120 + slot * 240)
				MinerSkins.draw(_c, MinerSkins.texture(slot, NOEL, BONNET, _body), f, row, center, 100.0)


func _process(_delta: float) -> bool:
	_frame += 1
	if _c != null:
		_c.queue_redraw()
		if _frame % 10 == 0:
			_shot("hero_%s.png" % ["homme", "femme"][_body])
			_body += 1
			if _body >= 2:
				_c.queue_free()
				_c = null
				root.size = Vector2i(720, 1600)
				# Annonce en fin de niveau (homme) : 140 étoiles atteintes depuis la dernière partie.
				_reset()
				_set_stars(139)
				MinerSkins.new_unlocks()
				_set_stars(140)
				_main = load("res://scenes/main.tscn").instantiate()
				root.add_child(_main)
				_frame = 0
		return false
	match _frame:
		20:
			_main.start_game(AdventureMenu.level_config(0, Adventure.ADVENTURE))
		60:
			_main.current._show_results()
		100:
			_shot("hero_annonce_tenue.png")
			_press("Wear")
		130:
			_shot("hero_annonce_masque.png")
			_press("Wear")
		140:
			_check("tenue et masque portés", MinerSkins.selected() == MinerSkins.code(NOEL, BONNET))
			Prefs.set_value("gender", 1)
			_main.show_profile("miner")
		160:
			_shot("hero_profil_femme.png")
			Prefs.set_value("gender", 0)
			var cfg := AdventureMenu.level_config(1, Adventure.ADVENTURE)
			_main.start_game(cfg)
		230:
			_shot("hero_partie_homme.png")
			Prefs.set_value("gender", 1)
			var cfg := AdventureMenu.level_config(2, Adventure.ADVENTURE)
			_main.start_game(cfg)
		300:
			_shot("hero_partie_femme.png")
			_check("partie à un joueur : place solo", MinerSkins.solo_game)
			var cfg := AdventureMenu.level_config(2, Adventure.ADVENTURE)
			cfg.level = "gen:standard"   # plusieurs départs
			cfg.players.append({"id": 2, "name": "Alex", "bot": 1, "look": MinerSkins.code(NOEL, BONNET)})
			_main.start_game(cfg)
		370:
			_shot("hero_partie_deux_joueurs.png")
			_check("partie à deux : couleurs des joueurs", not MinerSkins.solo_game)
			_restore()
			quit(1 if _fails > 0 else 0)
	return false


func _press(button: String) -> void:
	var a: Node = _main.current._announce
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
