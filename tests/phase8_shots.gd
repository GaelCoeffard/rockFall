extends SceneTree
## Captures de la phase 8 (avec fenêtre) : menu principal, Hors ligne (mode Survie), salon (Course), Aventure,
## « Mon mineur », une partie d'Aventure (chapeau, gadget, sortie), une Survie entre bots, des résultats.
##   godot --path . --script res://tests/phase8_shots.gd -- <dossier de sortie>
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _prefs := PackedByteArray()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	Prefs.set_value("offline_mode", "survival")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		10:
			_shot("p8_menu.png")
			_main.show_offline_menu()
		16:
			_shot("p8_offline.png")
			var net := root.get_node("Net")
			net.room_code = "KTPZ"
			net.room_host = 1
			net.room_settings = {"level": "gen:standard", "duration_min": 5, "mode": "race", "quota": 80}
			net.room_players = [{"id": 1, "name": "Gaël", "bot": -1}, {"id": -1, "name": "Bot Difficile", "bot": 2}]
			_main.show_lobby()
		22:
			_shot("p8_lobby.png")
			_main.show_adventure()
		28:
			_shot("p8_adventure_menu.png")
			_main.show_looks()
		31:
			# Galerie des chapeaux, dessinés sur le mineur à la taille du jeu (× 2) et en grand.
			var gallery := HatGallery.new()
			_main.current.add_child(gallery)
		33:
			_shot("p8_hats.png")
		34:
			_shot("p8_looks.png")
			var cfg := AdventureMenu.level_config(11)   # Caisses mystère
			cfg.players[0].look = 3
			_main.start_game(cfg)
		40:
			var g = _main.current
			var m = g.controller.miner
			m.special = Cell.Gadget.MAGNET
			m.carried = 12
		90:
			_shot("p8_adventure_game.png")
			var g = _main.current
			g.controller.queue_action(MinerInput.Action.SPECIAL)
			g.session.sim.miners[0].special = Cell.Gadget.SHIELD
		96:
			var g = _main.current
			g.controller.queue_action(MinerInput.Action.SPECIAL)
		104:
			_shot("p8_adventure_shield.png")
			var g = _main.current
			g.session.sim.exit_open = true
		110:
			_shot("p8_adventure_exit.png")
			var g = _main.current
			g.session.sim.duration_ticks = g.session.sim.tick + 1   # temps écoulé : niveau perdu, rien d'enregistré
		130:
			_shot("p8_adventure_results.png")
			var players := []
			for i in 4:
				players.append({"id": -(i + 1), "name": "Bot %s" % BotController.LEVEL_NAMES[i % 3], "bot": i % 3,
					"look": i * 2})
			_main.start_game({"level": "gen:small", "duration_ticks": 6000, "seed": 3, "players": players,
				"mode": "survival"})
		140:
			var g = _main.current
			for k in 900:   # 45 s de Survie entre bots, sans affichage
				g.session.step_once()
		200:
			_shot("p8_survival.png")
			var g = _main.current
			g.session.sim.duration_ticks = g.session.sim.tick + 1
		230:
			_shot("p8_survival_results.png")
			_restore()
			quit(0)
	return false


func _restore() -> void:
	if _prefs.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Prefs.PATH))
		return
	var f := FileAccess.open(Prefs.PATH, FileAccess.WRITE)
	f.store_buffer(_prefs)
	f.close()


func _shot(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("capture : ", _out.path_join(file))


class HatGallery extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.07, 0.1))
		var art := ArtSet.get_set()
		for look in Looks.COUNT:
			for big in 2:
				var s := 128.0 if big == 0 else 200.0
				var p := Vector2(110 + (look % 4) * 170, 120 + int(look / 4) * 300 + big * 0) + Vector2(0, big * 150)
				if big == 1:
					s = 90.0
				var sz := s * 1.2
				var dir: int = [Cell.Dir.DOWN, Cell.Dir.LEFT, Cell.Dir.RIGHT, Cell.Dir.DOWN][look % 4]
				draw_texture_rect_region(art.miners[look % 4], Rect2(p + Vector2(0, -s * 0.08) - Vector2(sz, sz) * 0.5,
					Vector2(sz, sz)), ArtSet.region(0, ArtSet.dir_row(dir)))
				Looks.draw(self, look, p + Vector2(0, -s * 0.6), s, dir)
