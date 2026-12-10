extends SceneTree
## Captures de la flèche vers la sortie ouverte hors champ (Aventure).
##   godot --path . --script res://tests/exit_arrow_shots.gd -- <dossier de sortie>

const LEVEL := "user://exit_arrow_test.json"
var _out := "user://"
var _main: Node
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var rows := ["#".repeat(60)]
	for y in 40:
		rows.append("#" + ".".repeat(58) + "#")
	rows.append("#".repeat(60))
	rows[3] = "#.1" + ".".repeat(56) + "#"
	rows[36] = "#" + ".".repeat(55) + "X..#"
	f_write(JSON.stringify({"name": "Flèche", "version": 1, "rules": {"quota": 50}, "rows": rows}))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func f_write(t: String) -> void:
	var f := FileAccess.open(LEVEL, FileAccess.WRITE)
	f.store_string(t)
	f.close()


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		10:
			_main.start_game({"level": LEVEL, "mode": "adventure", "seed": 1, "duration_ticks": 3000,
				"players": [{"id": 1, "name": "Gaël", "bot": -1, "look": 0}]})
		40:
			_shot("arrow_1_fermee.png")
			_main.current.session.sim.exit_open = true
		50:
			_shot("arrow_2_ouverte_a.png")
		55:
			_shot("arrow_3_ouverte_b.png")
			print("flèche visible : ", _main.current.exit_arrow.visible)
			_put(Vector2i(10, 30))
		80:
			_shot("arrow_4_descente.png")
			print("flèche visible : ", _main.current.exit_arrow.visible, " cell ", _main.current.focus.cell)
			_put(Vector2i(50, 33))
		110:
			_shot("arrow_5_pres.png")
			print("flèche visible : ", _main.current.exit_arrow.visible, " cell ", _main.current.focus.cell)
			DirAccess.remove_absolute(LEVEL)
			quit(0)
	return false


func _put(c: Vector2i) -> void:
	var m: Miner = _main.current.session.sim.miners[0]
	m.cell = c
	m.from_cell = c


func _shot(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("capture ", file)
