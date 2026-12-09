extends SceneTree
## Personnage homme / femme (09/12) : vérifie le code look (corps * 256 + costume * 8 + couvre-chef), puis
## capture les planches de la femme (4 couleurs, toutes les tenues), le profil, l'accueil, le salon et une partie.
##   godot --path . --rendering-driver opengl3 --script res://tests/gender_shots.gd -- <dossier>
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _fails := 0
var _c: Control
var _look := 0
const F := 1   ## corps : femme (MinerSkins.body_code(1))
const LOOKS := [[0, 0], [1, 1], [2, 2], [3, 3], [4, 4], [0, -1], [2, 1], [3, 0]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	var look := MinerSkins.code(3, 2, F)
	_check("code femme", look == 256 + 26)
	_check("corps", MinerSkins.body_of(look) == 1 and MinerSkins.gender_of(look) == 1 and MinerSkins.tone_of(look) == 0)
	_check("costume", MinerSkins.costume_of(look) == 3)
	_check("couvre-chef", MinerSkins.helmet_of(look) == 2)
	_check("ancien code homme inchangé", MinerSkins.body_of(26) == 0 and MinerSkins.costume_of(26) == 3)
	_check("astronaute femme : casque imposé", MinerSkins.helmet_of(MinerSkins.code(4, 1, F)) == 4)
	_check("corps inconnu -> homme", MinerSkins.body_of(9 * 256) == 0)
	Prefs.set_value("gender", 1)
	Prefs.set_value("costume", 0)
	Prefs.set_value("helmet", 0)
	_check("choix enregistré", MinerSkins.selected() == MinerSkins.code(0, 0, F))
	print("personnage : %d vérification(s) en échec" % _fails)
	root.size = Vector2i(1280, 1180)
	_c = Control.new()
	_c.size = Vector2(1280, 1180)
	_c.draw.connect(_draw)
	root.add_child(_c)


func _check(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		push_error("ÉCHEC : " + what)


## Planche : 4 couleurs (lignes) x 4 directions x 4 images ; en bas, l'homme et la femme côte à côte.
func _draw() -> void:
	if _c == null or _look >= LOOKS.size():
		return
	_c.draw_rect(Rect2(Vector2.ZERO, _c.size), Color(0.22, 0.2, 0.24))
	var l: Array = LOOKS[_look]
	var s := 76.0
	for slot in 4:
		for row in 4:
			for f in 4:
				var center := Vector2(60 + (row * 4 + f) * 72, 110 + slot * 230)
				MinerSkins.draw(_c, MinerSkins.texture(slot, l[0], l[1], F), f, row, center, s * 1.2)
	for b in 2:
		for row in 4:
			var center := Vector2(330 + (b * 4 + row) * 90, 1050)
			MinerSkins.draw(_c, MinerSkins.texture(0, l[0], l[1], b), 0, row, center, s * 1.3)


func _process(_delta: float) -> bool:
	_frame += 1
	if _c != null:
		_c.queue_redraw()
		if _frame % 10 == 0:
			var l: Array = LOOKS[_look]
			_shot("femme_%d_%d.png" % [l[0], l[1]])
			_look += 1
			if _look >= LOOKS.size():
				_c.queue_free()
				_c = null
				root.size = Vector2i(720, 1600)
				_main = load("res://scenes/main.tscn").instantiate()
				root.add_child(_main)
				_frame = 0
		return false
	match _frame:
		40:
			_shot("femme_accueil.png")
			_main.show_profile("miner")
		50:
			_shot("femme_profil.png")
			var net := root.get_node("Net")
			net.room_code = "KTPZ"
			net.room_host = 1
			net.room_settings = {"level": "gen:standard", "duration_min": 5, "mode": "race", "quota": 80}
			net.room_players = [{"id": 1, "name": "Gaël", "bot": -1, "look": MinerSkins.code(0, 0, F)},
				{"id": 2, "name": "Alex", "bot": -1, "look": MinerSkins.code(2, 2)},
				{"id": 3, "name": "Zoé", "bot": -1, "look": MinerSkins.code(3, 3, F)},
				{"id": -1, "name": "Bot", "bot": 2, "look": MinerSkins.code(1, 1, F)}]
			_main.show_lobby()
		58:
			_shot("femme_salon.png")
			var cfg := AdventureMenu.level_config(1, Adventure.TUTORIAL)
			cfg.players[0].look = MinerSkins.code(1, 1, F)
			_main.start_game(cfg)
		120:
			_shot("femme_partie.png")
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
