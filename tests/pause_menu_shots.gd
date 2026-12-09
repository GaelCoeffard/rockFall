extends SceneTree
## Menu pendant la partie (09/12) : bouton pause du bandeau, pause en solo, Recommencer (Aventure seulement),
## Abandonner (retour à l'écran d'origine), Échap ; captures Aventure, partie libre et variante en ligne.
##   godot --path . --script res://tests/pause_menu_shots.gd -- <dossier> [largeur hauteur]

var _out := "user://"
var _main: Node
var _frame := 0
var _fail := 0
var _tick := 0
var _online: Control


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() >= 3:
		DisplayServer.window_set_size(Vector2i(int(args[1]), int(args[2])))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _game() -> GameScreen:
	return _main.current as GameScreen


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		40:
			_main.start_game(AdventureMenu.level_config(0, Adventure.ADVENTURE))
		100:
			var g := _game()
			_check(g.pause_button.visible, "bouton pause visible en partie")
			_shot("partie_bouton_pause.png")
			g.pause_button.pressed.emit()
			_tick = g.session.sim.tick
		130:
			var g := _game()
			_check(g.pause_menu != null, "le bouton ouvre le menu")
			_check(g.session.paused and g.session.sim.tick == _tick, "solo : la partie est en pause")
			_check(g.pause_menu.find_child("Restart", true, false) != null, "Aventure : Recommencer proposé")
			_check(not g.touch_pad.visible, "commandes tactiles masquées pendant le menu")
			_shot("menu_pause_aventure.png")
			(g.pause_menu.find_child("Resume", true, false) as Button).pressed.emit()
		150:
			var g := _game()
			_check(g.pause_menu == null and not g.session.paused and g.session.sim.tick > _tick, "Reprendre : la partie repart")
			_check(g.touch_pad.visible, "commandes tactiles revenues")
			_key(KEY_ESCAPE)
		160:
			var g := _game()
			_check(g.pause_menu != null, "Échap ouvre le menu")
			_tick = g.session.sim.tick
			(g.pause_menu.find_child("Restart", true, false) as Button).pressed.emit()
		165:
			var g := _game()
			_check(g.pause_menu == null and g.session.sim.tick < _tick, "Recommencer : le niveau repart du début")
			_key(KEY_ESCAPE)
		170:
			_key(KEY_ESCAPE)
		175:
			_check(_game().pause_menu == null, "Échap referme le menu")
			_game().back_pressed()   # retour Android
		180:
			(_game().pause_menu.find_child("Quit", true, false) as Button).pressed.emit()
		190:
			_check(_main.current is AdventureMenu, "Abandonner (Aventure) : retour à la liste des niveaux")
			_main.start_game(AdventureMenu.level_config(0, Adventure.TUTORIAL))
		230:
			_game().open_pause_menu()
			_check(_game().pause_menu.find_child("Restart", true, false) != null, "Tutoriel : Recommencer proposé")
			_shot("menu_pause_tutoriel.png")
			(_game().pause_menu.find_child("Quit", true, false) as Button).pressed.emit()
		240:
			_check(_main.current is AdventureMenu and (_main.current as AdventureMenu).get("track") == Adventure.TUTORIAL,
				"Abandonner (Tutoriel) : retour à la liste du Tutoriel")
			var cfg := GameScreen.DEFAULT_CONFIG.duplicate(true)
			cfg.level = "gen:standard"
			cfg.players = [{"id": 1, "name": "Gaël", "bot": -1}, {"id": 2, "name": "Bot", "bot": 1}]
			_main.start_game(cfg)
		290:
			var g := _game()
			g.open_pause_menu()
			_check(g.pause_menu.find_child("Restart", true, false) == null, "partie libre : pas de Recommencer")
			_check(g.session.paused, "partie libre avec bots : en pause")
			_shot("menu_pause_partie_libre.png")
			g.close_pause_menu()
			# Variante en ligne, montrée seule (pas de serveur ici) : titre « Menu », avertissement, Quitter la partie.
			_online = PauseMenu.new("Grotte des Échos", true, false, "Quitter la partie")
			g._ui_layer.add_child(_online)
		300:
			_shot("menu_en_ligne.png")
			_online.queue_free()
			_game().open_pause_menu()
			(_game().pause_menu.find_child("Quit", true, false) as Button).pressed.emit()
		310:
			_check(_main.current is OfflineMenu, "Abandonner (partie libre) : retour à l'écran Solo")
			print("RESULT ", "OK" if _fail == 0 else "FAIL")
			quit(1 if _fail > 0 else 0)
	return false


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)


func _check(ok: bool, what: String) -> void:
	print("OK   " if ok else "FAIL ", what)
	_fail += int(not ok)


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture ", file)
