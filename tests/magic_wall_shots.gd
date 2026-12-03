extends SceneTree
## Captures du mur magique (avec fenêtre) : en sommeil, actif (passage des objets), en fin d'activité, éteint.
##   godot --path . --script res://tests/magic_wall_shots.gd -- <dossier de sortie>

const LEVEL := "user://magic_wall_test.json"
var _out := "user://"
var _main: Node
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var f := FileAccess.open(LEVEL, FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Mur magique", "version": 1, "rows": [
		"############",
		"#.O.e.O.r..#",
		"#.:.:.:.:..#",
		"#..........#",
		"#.MMMMMMM..#",
		"#..........#",
		"#1.....:...#",
		"############"]}))
	f.close()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		10:
			_main.start_game({"level": LEVEL, "mode": "rush", "seed": 1, "duration_ticks": 3000,
				"players": [{"id": 1, "name": "Gaël", "bot": -1, "look": 0}]})
		40:
			_shot("magic_1_sommeil.png")
			var w: GridWorld = _main.current.session.sim.world
			for x in w.width:
				if w.terrain_at(Vector2i(x, 2)) == Cell.Terrain.DIRT:
					w.set_terrain(Vector2i(x, 2), Cell.Terrain.EMPTY)
		64:
			_shot("magic_2_passage.png")
		100:
			_shot("magic_3_actif.png")
			var sim: GameSimulation = _main.current.session.sim
			sim.magic_wall_end = sim.tick + 3 * GameConfig.TICK_RATE
		140:
			_shot("magic_4_fin.png")
		330:
			_shot("magic_5_eteint.png")
			DirAccess.remove_absolute(LEVEL)
			quit(0)
	return false


func _shot(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("capture ", file)
