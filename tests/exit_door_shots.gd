extends SceneTree
## Captures de la porte de sortie de l'Aventure (avec fenêtre) : fermée, ouverte, mineur qui y entre, niveau fini.
##   godot --path . --script res://tests/exit_door_shots.gd -- <dossier de sortie>

const LEVEL := "user://exit_door_test.json"
var _out := "user://"
var _main: Node
var _frame := 0
var _end := -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var f := FileAccess.open(LEVEL, FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Porte", "version": 1, "rules": {"quota": 50}, "rows": [
		"##########",
		"#.:.e.:..#",
		"#.:::::..#",
		"#...1X...#",
		"#........#",
		"#.:..O.:.#",
		"##########"]}))
	f.close()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		10:
			_main.start_game({"level": LEVEL, "mode": "adventure", "seed": 1, "duration_ticks": 3000,
				"players": [{"id": 1, "name": "Gaël", "bot": -1, "look": 0}]})
		40:
			_shot("exit_1_fermee.png")
			_main.current.session.sim.exit_open = true
		70:
			_shot("exit_2_ouverte.png")
			_main.current.controller.press(Cell.Dir.RIGHT)
	if _frame > 70 and _frame < 200 and _main.current != null and _main.current.get("session") != null:
		var sim: GameSimulation = _main.current.session.sim
		if _frame % 10 == 0:
			print(_frame, " tick ", sim.tick, " cell ", sim.miners[0].cell, " fini ", sim.finished)
		if sim.miners[0].cell != Vector2i(4, 3) and not sim.finished and _frame % 2 == 0:
			_shot("exit_3_entree_%d.png" % _frame)
		if sim.finished:
			if _end < 0:
				_end = _frame
			var ws: WorldRenderer = _main.current.renderer
			if (_frame - _end) % 3 == 0:
				print("fini +%d images, opacité du mineur = %.2f" % [_frame - _end, ws.miner_alpha(sim.miners[0])])
				_shot("exit_4_fini_%02d.png" % (_frame - _end))
			if _frame - _end >= 24:
				DirAccess.remove_absolute(LEVEL)
				quit(0)
	return false


func _shot(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("capture ", file)
