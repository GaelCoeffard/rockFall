extends SceneTree
## Niveaux de l'Aventure (phase 8) : contrôles de tools/build_adventure.gd sur les fichiers livrés, puis un bot
## Difficile joue chaque niveau avec 4 graines (indication de difficulté : un bot ne pose ni étai ni dynamite,
## certains niveaux en demandent).
##   godot --headless --path . --script res://tests/adventure_check.gd
## RESULT OK si tous les niveaux sont valables et que le bot en réussit au moins la moitié.

const BUILDER := preload("res://tools/build_adventure.gd")
const SEEDS := 4


func _init() -> void:
	var files := LevelData.tutorial_files()
	var failures := 0
	var solved_levels := 0
	for i in files.size():
		var data := LevelData.load_json(files[i])
		var errors: Array = BUILDER.check(data.rows, int(data.quota), data.rules)
		var wins := 0
		var best := 0
		var ms := 0.0
		for s in SEEDS:
			var r := _play(files[i], s + 1)
			wins += int(r.stars > 0)
			best = maxi(best, int(r.stars))
			ms = maxf(ms, float(r.ms))
		solved_levels += int(wins > 0)
		print("%02d %-26s %s  bot : %d / %d réussites, %d étoile(s) au mieux, %.2f ms/tick" % [i + 1, data.name,
			"OK " if errors.is_empty() else "REFUS", wins, SEEDS, best, ms])
		if not errors.is_empty():
			failures += 1
			print("    ", errors)
	var ok := failures == 0 and files.size() == 16 and solved_levels * 2 >= files.size()
	print("%d niveaux, %d réussis par le bot" % [files.size(), solved_levels])
	print("RESULT ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)


func _play(path: String, seed_value: int) -> Dictionary:
	var cfg := AdventureMenu.level_config(LevelData.tutorial_files().find(path), Adventure.TUTORIAL)
	var world := LevelData.load_world(path)
	var options := LevelData.sim_options(path, 1, int(cfg.duration_ticks), "adventure")
	var sim := GameSimulation.new(world, [{"id": -1, "name": "Bot"}], seed_value, options)
	var bot := BotController.new(BotController.Level.HARD, seed_value * 13)
	var t0 := Time.get_ticks_usec()
	while not sim.finished:
		sim.step({-1: bot.get_input(sim, sim.miners[0])})
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / maxf(1.0, sim.tick)
	var stars := AdventureMode.stars(sim, sim.miners[0])
	bot.free()
	return {"stars": stars, "ms": ms}
