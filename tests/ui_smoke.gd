extends SceneTree
## Lance l'écran de jeu, joue quelques secondes avec des appuis simulés et enregistre des captures.
## godot --path . --script res://tests/ui_smoke.gd -- <dossier de sortie>
## (avec fenêtre : il faut le rendu GPU, comme ui_smoke.gd de VoltRiders)

var _out := "user://"
var _screen: GameScreen
var _frame := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	_screen = GameScreen.new()
	root.add_child(_screen)


func _process(_delta: float) -> bool:
	_frame += 1
	var c := _screen.controller
	match _frame:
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
			var m := c.miner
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
