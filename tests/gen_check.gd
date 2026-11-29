extends SceneTree
## Générateur de grottes : validité, déterminisme, temps de calcul, statistiques.
## godot --headless --path . --script res://tests/gen_check.gd -- [grottes par préréglage, 60] [afficher]
## Termine par « RESULT OK » si toutes les grottes sont valides (du premier coup ou après regénération),
## si la même graine donne toujours la même grotte, et si la vraie simulation confirme qu'au départ rien ne
## tombe et personne ne meurt.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 60
	var show := args.size() > 1
	var failures := 0
	for preset in LevelGenerator.PRESET_ORDER:
		var params := LevelGenerator.params_for(preset)
		var attempts: Array[int] = []
		var errors := {}
		var loot: Array[int] = []
		var gen_ms := 0
		var worst_ms := 0
		for i in count:
			var seed_value := 1000 + i * 7
			var t1 := Time.get_ticks_msec()
			var res := LevelGenerator.generate(params, seed_value)
			var dt := Time.get_ticks_msec() - t1
			gen_ms += dt
			worst_ms = maxi(worst_ms, dt)
			attempts.append(int(res.attempts))
			loot.append(int(res.report.stats.get("loot_total", 0)))
			if not res.ok:
				failures += 1
				print("  graine %d refusée : %s" % [seed_value, str(res.report.errors)])
			# Les essais refusés : motifs les plus fréquents (sur une regénération de la graine).
			if int(res.attempts) > 1:
				for a in int(res.attempts) - 1:
					var gen := LevelGenerator.new()
					var rows := gen.build(params, LevelGenerator._mix(seed_value, a))
					for e: String in LevelValidator.validate(rows, {"extractions": int(params.extractions), "full": true}).errors:
						var key := e.get_slice(":", 0).rstrip("0123456789 ").replace("P1", "P").replace("P2", "P").replace("P3", "P").replace("P4", "P")
						errors[key] = int(errors.get(key, 0)) + 1
			# La vraie simulation confirme la stabilité : 5 s sans commande, rien ne bouge et personne ne meurt.
			if i < 8 and res.ok:
				var why := _sim_stable(res.rows)
				if why != "":
					failures += 1
					print("  graine %d instable : %s" % [seed_value, why])
			if i == 0:
				var again := LevelGenerator.generate(params, seed_value)
				if again.rows != res.rows:
					failures += 1
					print("  NON DÉTERMINISTE : graine %d" % seed_value)
				if show:
					print("\n".join(res.rows))
					print(res.report.stats)
		var ms := gen_ms
		var sum := 0
		for a in attempts:
			sum += a
		print("%s (%d×%d) : %d grottes, %.2f essais en moyenne (max %d), %.0f ms par grotte (max %d), butin %d à %d" % [
			preset, int(params.width), int(params.height), count, float(sum) / count, attempts.max(),
			float(ms) / count, worst_ms, loot.min(), loot.max()])
		if not errors.is_empty():
			print("  motifs de refus : ", errors)
	var demo := LevelData.load_json("res://data/levels/demo_01.json")
	var report := LevelValidator.validate(demo.rows, {"full": true})
	print("grotte de démonstration : %s %s" % ["valide" if report.ok else "refusée", str(report.errors)])
	print("RESULT %s" % ("OK" if failures == 0 else "ÉCHEC (%d)" % failures))
	quit(0 if failures == 0 else 1)


static func _sim_stable(rows: PackedStringArray) -> String:
	var world := GridWorld.from_rows(rows)
	var players := []
	for i in world.spawns.size():
		players.append({"id": i + 1, "name": "P%d" % (i + 1)})
	var sim := GameSimulation.new(world, players, 1, {"duration_ticks": 200})
	var moved := 0
	for t in 100:
		sim.step({})
		for e in sim.events:
			if e.type == "obj_move":
				moved += 1
	var deaths := 0
	for m in sim.miners:
		deaths += m.deaths
	return "" if moved == 0 and deaths == 0 else "%d objets bougent, %d morts" % [moved, deaths]
