extends SceneTree
## Captures du HUD Aventure : une fois la porte ouverte, le compteur passe au seuil des 3 étoiles.
##   godot --path . --script res://tests/hud_bonus_shots.gd -- <dossier de sortie>

const LEVEL := "user://hud_bonus_test.json"
var _out := "user://"
var _main: Node
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var rows := ["#".repeat(20)]
	for y in 12:
		rows.append("#" + ".".repeat(18) + "#")
	rows.append("#".repeat(20))
	rows[3] = "#.1" + ".".repeat(16) + "#"
	rows[10] = "#" + ".".repeat(15) + "X..#"
	var f := FileAccess.open(LEVEL, FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Seuil", "version": 1, "rows": rows}))
	f.close()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	var sim: GameSimulation = _main.current.session.sim if _frame > 10 else null
	match _frame:
		10:
			_main.start_game({"level": LEVEL, "mode": "adventure", "seed": 1, "duration_ticks": 3000,
				"players": [{"id": 1, "name": "Gaël", "bot": -1, "look": 0}]})
		30:
			sim.quota = 10
			sim.bonus = 15
			sim.exit_open = false
			sim.miners[0].carried = 6
		40:
			_shot("hud_1_quota.png")
			print(sim.mode.objective_text(sim, sim.miners[0]))
			sim.miners[0].carried = 12
		60:
			_shot("hud_2_seuil.png")
			print(sim.mode.objective_text(sim, sim.miners[0]), " ", sim.mode.objective_stars(sim, sim.miners[0]))
			sim.miners[0].carried = 15
		70:
			_shot("hud_3_atteint.png")
			print(sim.mode.objective_text(sim, sim.miners[0]), " ", sim.mode.objective_stars(sim, sim.miners[0]))
			sim.miners[0].carried = 12
			sim.miners[0].deaths = 1
		80:
			_shot("hud_4_apres_mort.png")
			print(sim.mode.objective_text(sim, sim.miners[0]), " ", sim.mode.objective_stars(sim, sim.miners[0]))
			DirAccess.remove_absolute(LEVEL)
			quit(0)
	return false


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name))
