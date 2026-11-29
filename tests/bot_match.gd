extends SceneTree
## Parties entre bots sans affichage : niveaux, scores, temps de calcul.
## godot --headless --path . --script res://tests/bot_match.gd -- [parties] [minutes] [grotte]
## grotte : chemin d'un fichier JSON, ou « gen:standard » (etc.) : une grotte générée différente par partie.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 4
	var minutes := float(args[1]) if args.size() > 1 else 5.0
	var level := args[2] if args.size() > 2 else "res://data/levels/demo_01.json"
	var totals := {}
	var t0 := Time.get_ticks_msec()
	var ticks := 0
	for g in games:
		# Chaque niveau joue à chaque place (départs différents) : rotation des 3 niveaux + 1 Normal.
		var base := [2, 1, 0, 1]
		var levels := []
		for i in 4:
			levels.append(base[(i + g) % 4])
		var res := play(g + 1, levels, int(minutes * 60 * GameConfig.TICK_RATE), level)
		ticks += res.ticks
		for k: String in res.scores:
			var lvl := k.get_slice("#", 0)
			totals[lvl] = totals.get(lvl, []) + [res.scores[k]]
		print("partie %d : %s, morts %s" % [g + 1, res.scores, res.deaths])
	var ms := Time.get_ticks_msec() - t0
	print("moyennes : ", totals.keys().map(func(k: String) -> String: return "%s %.1f" % [k, totals[k].reduce(func(a, b): return a + b, 0) / float(totals[k].size())]))
	print("%d ms pour %d ticks (%.2f ms par tick à 4 bots, budget 50 ms)" % [ms, ticks, float(ms) / ticks])
	quit(0)


static func play(seed_value: int, levels: Array, duration: int, level: String) -> Dictionary:
	var world := LevelData.load_world(level, seed_value)
	var players := []
	var ctrl := {}
	for i in levels.size():
		players.append({"id": -(i + 1), "name": "Bot %s" % BotController.LEVEL_NAMES[levels[i]]})
		ctrl[-(i + 1)] = BotController.new(levels[i], seed_value * 100 + i)
	var sim := GameSimulation.new(world, players, seed_value, {"duration_ticks": duration})
	while not sim.finished:
		var inputs := {}
		for m in sim.miners:
			inputs[m.id] = ctrl[m.id].get_input(sim, m)
		sim.step(inputs)
	var scores := {}
	var deaths := {}
	for i in levels.size():
		var m := sim.miners[i]
		var key: String = "%s#%d" % [BotController.LEVEL_NAMES[levels[i]], i + 1]
		scores[key] = m.secured
		deaths[key] = m.deaths
	return {"scores": scores, "deaths": deaths, "ticks": sim.tick}
