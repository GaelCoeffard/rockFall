extends SceneTree
## Génère une grotte et l'enregistre au format JSON des niveaux manuels (docs/LEVEL_FORMAT.md), pour la
## retoucher à la main ou la garder telle quelle dans data/levels.
##   godot --headless --path . --script res://tools/generate_level.gd -- <standard|small|large> <graine> [fichier.json]
## Sans fichier, la grotte est seulement affichée.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var preset := args[0] if args.size() > 0 else "standard"
	var seed_value := int(args[1]) if args.size() > 1 else 1
	var res := LevelGenerator.generate_preset(preset, seed_value)
	print("\n".join(res.rows))
	print("%s : %d essai(s), %s, %s" % [res.name, res.attempts, "valide" if res.ok else "NON VALIDE " + str(res.report.errors), str(res.report.stats)])
	if args.size() > 2:
		var data := {"name": res.name, "version": 1, "generator": {"preset": preset, "seed": seed_value}, "rows": Array(res.rows)}
		var path := args[2]
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			printerr("Impossible d'écrire %s" % path)
			quit(1)
			return
		f.store_string(JSON.stringify(data, " "))
		print("enregistrée : %s" % path)
	quit(0)
