extends SceneTree
## Phase 7 : réglages, commandes tactiles multitouch, gaucher, pavé flottant, zones sûres, vibrations.
## godot --path . --script res://tests/touch_check.gd -- <dossier des captures>
## (avec fenêtre : il faut le rendu GPU). Les réglages du joueur sont rétablis à la fin.

var _out := "user://"
var _main: Node
var _frame := 0
var _saved := {}
var _checks := 0
var _fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not args[0].begins_with("--"):
		_out = args[0]
	for key: String in Settings.DEFAULTS:
		_saved[key] = Settings.get_value(key)
	Settings.reset()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		5:
			_main.show_settings()
		10:
			_shot("p7_settings.png")
			# Réglages appliqués au moteur
			Settings.set_value("fps", 30)
			_check(Engine.max_fps == 30, "30 img/s appliqué")
			Settings.set_value("fps", 60)
			_check(Engine.max_fps == 60, "60 img/s appliqué")
			Settings.set_value("music_volume", 0)
			_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "musique coupée")
			Settings.set_value("music_volume", 50)
			_check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.5)) < 0.01,
				"musique à 50 %")
			_check(bool(Settings.get_value("floating_pad")) and int(Settings.get_value("controls_scale")) == 70,
				"par défaut : pavé sous le pouce, commandes à 70 %")
			Settings.set_value("floating_pad", false)   # la suite teste d'abord le pavé fixe
			Settings.set_value("controls_scale", 100)
			_start_game()
		20:
			var g: GameScreen = _main.current
			var pad := g.touch_pad
			var inter: ActionButton = g.buttons[MinerInput.Action.INTERACT]
			var vp := g.get_viewport().get_visible_rect().size
			_check(pad.position.x < vp.x * 0.5 and inter.position.x > vp.x * 0.5, "droitier : pavé à gauche")
			# Multitouch : doigt 0 sur le pavé (vers la droite), doigt 1 sur le bouton Creuser, en même temps.
			var c := pad.get_global_rect().get_center()
			_touch(0, c + Vector2(pad.size.x * 0.35, 0), true)
			_touch(1, inter.get_global_rect().get_center(), true)
		22:
			var g: GameScreen = _main.current
			_check(g.controller.touch_dir == Cell.Dir.RIGHT, "doigt 0 : direction droite")
			_check((g.buttons[MinerInput.Action.INTERACT] as ActionButton)._flash > 0.0, "doigt 1 : action Creuser")
			_check(Haptics.last_pulse > 0, "vibration au bouton")
			_touch(1, Vector2.ZERO, false)
			var pad := g.touch_pad
			_drag(0, pad.get_global_rect().get_center() + Vector2(0, -pad.size.x * 0.35))
		24:
			var g: GameScreen = _main.current
			_check(g.controller.touch_dir == Cell.Dir.UP, "glisser le doigt 0 : direction haut (doigt 1 relâché)")
			_touch(0, Vector2.ZERO, false)
		26:
			var g: GameScreen = _main.current
			_check(g.controller.touch_dir == Cell.Dir.NONE, "doigt 0 relâché : arrêt")
			_shot("p7_game_default.png")
			# Gaucher, commandes à 130 %, pavé flottant, encoche simulée (90 px en haut, 60 px en bas).
			Settings.set_value("left_handed", true)
			Settings.set_value("controls_scale", 130)
			Settings.set_value("floating_pad", true)
			Settings.set_value("controls_opacity", 80)
			Settings.set_value("show_fps", true)
			Settings.set_value("vibration", false)
			SafeArea.debug_insets = Rect2(0, 90, 0, 60)
			_start_game()
		36:
			var g: GameScreen = _main.current
			var pad := g.touch_pad
			var vp := g.get_viewport().get_visible_rect().size
			_check(pad.get_global_rect().get_center().x > vp.x * 0.5 and (g.buttons[MinerInput.Action.INTERACT] as ActionButton).position.x < vp.x * 0.5, "gaucher : pavé à droite, boutons à gauche")
			_check(absf(pad.size.x - 390.0) < 0.5, "commandes à 130 %")
			_check(absf(pad.modulate.a - 0.8) < 0.01, "opacité appliquée au pavé")
			for b: ActionButton in g.buttons.values():
				_check(b.modulate.a == 1.0, "boutons toujours opaques")
			_check(g.hud_bar.position.y == 90.0, "bandeau sous l'encoche")
			_check(pad.get_global_rect().end.y <= vp.y - 60.0, "pavé au-dessus de la barre de gestes")
			# Pavé « sous le pouce » : caché au repos, il apparaît là où le doigt se pose, même loin de sa place.
			_check(not pad.shown(), "pavé flottant caché au repos")
			var p := Vector2(vp.x * 0.25, vp.y * 0.5)
			Haptics.last_pulse = 0
			_touch(2, p, true)
			_check(pad.shown(), "pavé flottant apparu")
			_check(pad.get_global_rect().get_center().distance_to(p) < 1.0, "pavé flottant apparu sous le doigt")
			_drag(2, p + Vector2(-400, 0))
			_check(g.controller.touch_dir == Cell.Dir.LEFT, "pavé flottant : direction gauche")
			_check(pad.get_global_rect().get_center().distance_to(p + Vector2(-400, 0)) <= pad.size.x * 0.6 + 1.0,
				"pavé flottant : suit le pouce")
		38:
			_shot("p7_game_lefthanded_notch.png")
			var g: GameScreen = _main.current
			_touch(2, Vector2.ZERO, false)
			_check(not g.touch_pad.shown(), "pavé flottant caché au relâcher")
			# Vrai parcours des événements (Viewport) : un appui sur un bouton ne fait pas apparaître le pavé.
			var inter: ActionButton = g.buttons[MinerInput.Action.INTERACT]
			inter._flash = 0.0
			_push(3, inter.get_global_rect().get_center(), true)
			_check(inter._flash > 0.0 and not g.touch_pad.shown(), "bouton pressé sans faire apparaître le pavé")
			_check(Haptics.last_pulse == 0, "vibrations coupées")
			_push(3, inter.get_global_rect().get_center(), false)
			var q := Vector2(g.get_viewport().get_visible_rect().size.x * 0.8, 500)
			_push(4, q, true)
			_check(g.touch_pad.shown() and g.touch_pad.get_global_rect().get_center().distance_to(q) < 1.0,
				"pavé flottant apparu à un autre endroit")
			_push(4, q, false)
			_check(not g.touch_pad.shown(), "pavé flottant caché")
		80:
			var g: GameScreen = _main.current
			_check(g.perf_label.visible and g.perf_label.text.contains("img/s"), "compteur de performances")
			_shot("p7_game_lefthanded_rest.png")
			_main.show_settings()
		84:
			_shot("p7_settings_notch.png")
			_finish()
			return true
	return false


func _start_game() -> void:
	var players := [{"id": 1, "name": "Gaël", "bot": -1}]
	for i in range(1, 4):
		players.append({"id": -(i + 1), "name": "Bot %d" % i, "bot": 0})
	_main.start_game({"level": "res://data/levels/demo_01.json", "duration_ticks": 6000, "seed": 3, "players": players})


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	_dispatch(e)


## Appui envoyé au Viewport, qui le distribue aux contrôles dans l'ordre réel du jeu.
func _push(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	(_main.current as Node).get_viewport().push_input(e, true)


func _drag(index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	_dispatch(e)


## Événement envoyé directement aux contrôles (déjà en coordonnées de l'interface).
func _dispatch(e: InputEvent) -> void:
	var g: GameScreen = _main.current
	if e is InputEventScreenTouch and not (e as InputEventScreenTouch).pressed:
		# relâcher : on cherche le doigt chez tous les contrôles
		g.touch_pad._input(e)
		return
	g.touch_pad._input(e)
	for b: ActionButton in g.buttons.values():
		b._input(e)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("ÉCHEC : ", what)


func _shot(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("capture : ", _out.path_join(file))


func _finish() -> void:
	for key: String in _saved:
		Prefs.set_value("set_" + key, _saved[key])
	print("RESULT %s — %d vérifications, %d échecs" % ["OK" if _fails == 0 else "ÉCHEC", _checks, _fails])
	quit(0 if _fails == 0 else 1)
