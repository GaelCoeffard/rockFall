extends SceneTree
## Niveaux prédéfinis (data/levels/series) : chacun est valide (LevelValidator, mode « dessiné à la main »),
## rien n'y bouge ni ne meurt pendant 5 s sans commande, et 4 bots y jouent une partie courte.
## godot --headless --path . --script res://tests/series_check.gd -- [secondes de partie des bots, 60]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := int(args[0]) if args.size() > 0 else 60
	var failures := 0
	var files := LevelData.series_files()
	for path in files:
		var level := LevelData.load_level(path)
		var report := LevelValidator.validate(level.rows, {"full": true, "handmade": true})
		var why := "" if report.ok else str(report.errors)
		var world := GridWorld.from_rows(level.rows)
		var players := []
		for i in 4:
			players.append({"id": -(i + 1), "name": "Bot %d" % (i + 1)})
		var options: Dictionary = level.get("rules", {}).duplicate()
		options["duration_ticks"] = seconds * GameConfig.TICK_RATE
		var idle := GameSimulation.new(GridWorld.from_rows(level.rows), players, 3, options)
		for t in 100:
			idle.step({})
			for e in idle.events:
				if e.type == "obj_move" and why == "":
					why = "un objet bouge au départ (%s)" % str(e.from)
		for m in idle.miners:
			if m.deaths > 0 and why == "":
				why = "un mineur meurt sans bouger"
		var sim := GameSimulation.new(world, players, 5, options)
		var bots := {}
		for i in 4:
			bots[-(i + 1)] = BotController.new([0, 1, 2, 1][i], 77 + i)
		while not sim.finished:
			var inputs := {}
			for m in sim.miners:
				inputs[m.id] = bots[m.id].get_input(sim, m)
			sim.step(inputs)
		var scores := sim.miners.map(func(m: Miner) -> int: return m.secured)
		var deaths := sim.miners.map(func(m: Miner) -> int: return m.deaths)
		print("%-18s %s  bots : points %s, morts %s" % [level.name, "OK" if why == "" else "ÉCHEC " + why, str(scores), str(deaths)])
		if why != "":
			failures += 1
	print("%d niveaux" % files.size())
	print("RESULT %s" % ("OK" if failures == 0 and files.size() > 0 else "ÉCHEC (%d)" % failures))
	quit(0 if failures == 0 else 1)
