extends SceneTree
## Parcourt menu principal -> Hors ligne -> partie (toi + 3 bots), joue quelques secondes
## avec des appuis simulés et enregistre des captures.
## godot --path . --script res://tests/ui_smoke.gd -- <dossier de sortie> [grotte, par défaut demo_01]
## (avec fenêtre : il faut le rendu GPU, comme ui_smoke.gd de VoltRiders)

var _out := "user://"
var _main: Node
var _screen
var _frame := 0
var _level := "res://data/levels/demo_01.json"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() > 1:
		_level = args[1]
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_shot("ui_menu.png")
		_main.show_offline_menu()
		return false
	if _frame == 14:
		_shot("ui_offline.png")
		var net := root.get_node("Net")
		net.room_code = "KTPZ"
		net.room_host = 1
		net.room_settings = {"level": "res://data/levels/demo_01.json", "duration_min": 5}
		net.room_players = [{"id": 1, "name": "Gaël", "bot": -1}, {"id": 7, "name": "Léa", "bot": -1},
			{"id": -1, "name": "Bot Difficile", "bot": 2}]
		_main.show_lobby()
		return false
	if _frame == 20:
		_shot("ui_lobby.png")
		var players := [{"id": 1, "name": "Gaël", "bot": -1}]
		for i in range(1, 4):
			players.append({"id": -(i + 1), "name": "Bot %s" % BotController.LEVEL_NAMES[i - 1], "bot": i - 1})
		_main.start_game({"level": _level, "duration_ticks": 6000, "seed": 7, "players": players})
		return false
	if _frame < 20:
		return false
	_screen = _main.current
	var c: LocalController = _screen.controller
	match _frame - 20:
		20: _key(KEY_DOWN, true)
		60: _key(KEY_DOWN, false)
		70: _key(KEY_LEFT, true)
		130: _key(KEY_LEFT, false)
		135: c.queue_action(MinerInput.Action.DYNAMITE)
		140: _shot("ui_smoke_1.png")
		150: c.set_touch_dir(Cell.Dir.UP)
		205: _shot("ui_smoke_explosion.png")
		260: c.set_touch_dir(Cell.Dir.NONE)
		300:
			_shot("ui_smoke_2.png")
			var m: Miner = c.miner
			print("mineur en %s, butin %d, morts %d, tick %d" % [m.cell, m.carried, m.deaths, _screen.session.sim.tick])
			_screen.session.sim.duration_ticks = _screen.session.sim.tick + 1
		330:
			_shot("ui_smoke_results.png")
			quit(0)
	return false


func _key(code: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _shot(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("capture : ", _out.path_join(file))
