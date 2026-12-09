extends SceneTree
## Vérifications des succès (07/12), sans affichage :
##   godot --headless --path . --script res://tests/achievements_check.gd
## Catalogue, statistiques enregistrées, détection en partie (AchievementTracker) et progression solo.
## Les fichiers du joueur (user://achievements.cfg, user://prefs.cfg) sont remis comme avant à la fin.

const U := Cell.Dir.UP
const R := Cell.Dir.RIGHT
const D := Cell.Dir.DOWN
const L := Cell.Dir.LEFT

var _failures := 0
var _checks := 0
var _saved := {}


func _init() -> void:
	for p: String in [Achievements.PATH, Prefs.PATH]:
		_saved[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()
	Achievements.reset()
	_check_catalog()
	_check_stats_and_save()
	_check_collect_push_move()
	_check_close_call()
	_check_butterfly_and_double()
	_check_shield()
	_check_tnt_chain()
	_check_level_result()
	_check_progress()
	_restore()
	print("%d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("ÉCHEC : ", message)


func _restore() -> void:
	for p: String in _saved:
		var bytes: PackedByteArray = _saved[p]
		if bytes.is_empty():
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_buffer(bytes)
			f.close()
	Achievements.reload_file()


func _sim(rows: Array, options: Dictionary = {}) -> GameSimulation:
	var world := GridWorld.from_rows(PackedStringArray(rows))
	var opts := {"fall_grace_ticks": 2, "fall_ticks": 1, "move_ticks": 1, "respawn_ticks": 3, "invulnerable_ticks": 0}
	opts.merge(options, true)
	var sim := GameSimulation.new(world, [{"id": 1, "name": "P1"}], 1, opts)
	sim.miners[0].invulnerable = 0
	return sim


## n ticks, direction maintenue (NONE : rien), événements passés au suivi.
func _run(sim: GameSimulation, tr: AchievementTracker, n: int, dir := Cell.Dir.NONE, action := 0) -> void:
	for t in n:
		sim.step({1: MinerInput.new(dir, action if t == 0 else 0)})
		tr.on_events(sim.events)


func _check_catalog() -> void:
	var ids := {}
	var groups := Achievements.GROUPS.map(func(g: Array) -> String: return g[0])
	for a: Dictionary in Achievements.CATALOG:
		_expect(not ids.has(a.id), "succès en double : %s" % a.id)
		ids[a.id] = true
		_expect(groups.has(a.group), "groupe inconnu pour %s" % a.id)
		_expect(Achievements.goal(a.id) >= 1, "objectif nul pour %s" % a.id)
		_expect(not Achievements.description(a.id).contains("%d"), "description mal remplie : %s" % a.id)
	_expect(Achievements.CATALOG.size() == 70, "70 succès (60 + 10 de difficulté), pas %d" % Achievements.CATALOG.size())
	_expect(Achievements.goal("legend") == Adventure.levels(Adventure.ADVENTURE).size(), "Légende : tous les niveaux de l'Aventure")
	_expect(Achievements.goal("milky_way") == Adventure.max_stars(), "Voie lactée : toutes les étoiles (%d)" % Adventure.max_stars())
	_expect(Achievements.goal("graduate") == Adventure.levels(Adventure.TUTORIAL).size(), "Diplômé : tout le Tutoriel")
	# 09/12 : 40 niveaux par difficulté (variantes « b » comprises) ; le compte suit les fichiers.
	var per_diff := 0
	for d in range(1, 6):
		var n := Achievements.difficulty_levels(d).size()
		per_diff += n
		_expect(n > 0, "difficulté %d : des niveaux" % d)
		_expect(Achievements.goal("diff%d_done" % d) == n, "difficulté %d : %d niveaux" % [d, n])
		_expect(Achievements.goal("diff%d_stars" % d) == n * 3, "difficulté %d : %d étoiles" % [d, n * 3])
	_expect(per_diff == Adventure.levels(Adventure.ADVENTURE).size(), "difficultés : tous les niveaux de l'Aventure")


func _check_stats_and_save() -> void:
	Achievements.add("levels_created")
	_expect(Achievements.is_unlocked("architect"), "Architecte au premier niveau créé")
	_expect(not Achievements.is_unlocked("builder") and Achievements.progress("builder") == 1, "Bâtisseur : 1 / 10")
	Achievements.add_to_set("days", "2026-12-01")
	Achievements.add_to_set("days", "2026-12-01")
	_expect(Achievements.stat("days") == 1, "un même jour ne compte qu'une fois")
	Achievements.save()
	Achievements.reload_file()
	_expect(Achievements.is_unlocked("architect") and Achievements.stat("levels_created") == 1 and Achievements.stat("days") == 1,
		"succès et statistiques relus après enregistrement")
	Achievements.streak(true)
	Achievements.streak(true)
	Achievements.streak(false)
	Achievements.streak(true)
	_expect(Achievements.stat("best_streak") == 2 and Achievements.stat("streak") == 1, "Sans faute : série remise à zéro")
	_expect(Achievements.pending.has("architect"), "le déblocage attend sa notification %s" % [Achievements.pending])
	Achievements.pending.clear()


func _check_collect_push_move() -> void:
	var sim := _sim([
		"#######",
		"#1sO..#",
		"#:::::#",
		"#######"])
	var tr := AchievementTracker.new(sim, 1)
	_run(sim, tr, 1, R)
	_expect(Achievements.is_unlocked("first_shard"), "Premier éclat")
	_run(sim, tr, 1, R)
	_expect(Achievements.stat("pushes") == 1, "rocher poussé compté (%d)" % Achievements.stat("pushes"))
	_expect(Achievements.stat("moves") == 2, "cases parcourues comptées (%d)" % Achievements.stat("moves"))


func _check_close_call() -> void:
	var rows := [
		"#####",
		"#:O:#",
		"#:::#",
		"#:1:#",
		"#:::#",
		"#:::#",
		"#:::#",
		"#:::#",
		"#####"]
	var opts := {"move_ticks": GameConfig.MOVE_TICKS, "fall_ticks": GameConfig.FALL_TICKS, "fall_grace_ticks": GameConfig.FALL_GRACE_TICKS}
	var sim := _sim(rows, opts)
	var tr := AchievementTracker.new(sim, 1)
	var mt := GameConfig.MOVE_TICKS
	_run(sim, tr, mt, U)
	_run(sim, tr, mt * 3, D)
	_expect(not Achievements.is_unlocked("close_call"), "pas encore de justesse")
	_run(sim, tr, mt, R)
	_run(sim, tr, mt * 8)
	_expect(sim.miners[0].deaths == 0 and Achievements.is_unlocked("close_call"), "Ça passe de justesse")


func _check_butterfly_and_double() -> void:
	var sim := _sim([
		"#######",
		"#1.O..#",
		"#.....#",
		"#..f..#",
		"#.....#",
		"#..b..#",
		"#:::::#",
		"#######"], {"creature_move_ticks": 1000})
	for cr in sim.creatures:
		cr.cooldown = 1000
	var tr := AchievementTracker.new(sim, 1)
	_run(sim, tr, 12)
	_expect(sim.creatures.is_empty(), "le rocher écrase les deux créatures")
	_expect(Achievements.stat("butterflies") == 1 and Achievements.is_unlocked("butterfly_hunter"), "Chasseur de papillons")
	_expect(Achievements.is_unlocked("beetle_crusher"), "Scarabée écrasé")
	_expect(Achievements.is_unlocked("double"), "Coup double : deux créatures, un seul rocher")
	_expect(Achievements.stat("creatures") == 2, "créatures éliminées : 2")


func _check_shield() -> void:
	var sim := _sim([
		"#####",
		"#.O.#",
		"#...#",
		"#...#",
		"#.1.#",
		"#####"])
	var tr := AchievementTracker.new(sim, 1)
	sim.miners[0].special = Cell.Gadget.SHIELD
	_run(sim, tr, 1, Cell.Dir.NONE, MinerInput.Action.SPECIAL)   # bouclier, puis le rocher lui tombe dessus
	_run(sim, tr, 10)
	_expect(sim.miners[0].deaths == 0, "le bouclier protège du rocher")
	_expect(Achievements.is_unlocked("protected"), "Protégé")
	_expect(Achievements.stat("gadgets_used") == 1, "gadget utilisé noté")


func _check_tnt_chain() -> void:
	var sim := _sim([
		"#########",
		"#1......#",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########"])
	var tr := AchievementTracker.new(sim, 1)
	sim.charges.append(Charge.new(Vector2i(5, 3), 3, 1, 0))
	sim.charges.append(Charge.new(Vector2i(6, 3), 100, 1, 0))
	_run(sim, tr, 4)
	_expect(Achievements.stat("tnt") == 2 and Achievements.is_unlocked("boom"), "Boum : 2 TNT comptées")
	_expect(Achievements.is_unlocked("chain"), "Réaction en chaîne")


func _check_level_result() -> void:
	var rows := [
		"#######",
		"#1ssX.#",
		"#:::::#",
		"#######"]
	var world := GridWorld.from_rows(PackedStringArray(rows))
	var sim := GameSimulation.new(world, [{"id": 1, "name": "P1"}], 1,
		{"move_ticks": 1, "mode_id": "adventure", "quota": 2, "duration_ticks": 100 * GameConfig.TICK_RATE})
	var tr := AchievementTracker.new(sim, 1)
	_run(sim, tr, 3, R)
	_expect(sim.finished, "niveau fini en entrant dans la sortie")
	for id: String in ["sweep", "exact", "tightrope", "lightning", "on_time"]:
		_expect(Achievements.is_unlocked(id), "fin de niveau : %s" % id)
	_expect(not Achievements.is_unlocked("greedy") and not Achievements.is_unlocked("cold_sweat"), "pas Gourmand ni Sueurs froides")
	_expect(Achievements.stat("deathless_wins") == 1, "niveau fini sans mourir compté")
	# Partie de test de l'éditeur : seulement « Testé et approuvé ».
	Achievements.reset()
	sim = GameSimulation.new(GridWorld.from_rows(PackedStringArray(rows)), [{"id": 1, "name": "P1"}], 1,
		{"move_ticks": 1, "mode_id": "adventure", "quota": 2, "duration_ticks": 100 * GameConfig.TICK_RATE})
	tr = AchievementTracker.new(sim, 1, false, true)
	_run(sim, tr, 3, R)
	_expect(Achievements.is_unlocked("tested") and not Achievements.is_unlocked("lightning"), "éditeur : Testé et approuvé seulement")


func _check_progress() -> void:
	Achievements.reset()
	var adv := {}
	for p: String in Achievements.difficulty_levels(1):
		adv[p.get_file()] = 3
	# Difficulté 1 en 3 étoiles, puis assez de niveaux de difficulté 2 (2 étoiles) pour 49 niveaux finis.
	var rest := 49 - Achievements.difficulty_levels(1).size()
	for p: String in Achievements.difficulty_levels(2).slice(0, rest):
		adv[p.get_file()] = 2
	Prefs.set_value("adventure_layout", 3)
	Prefs.set_value(Adventure.ADVENTURE, adv)
	Prefs.set_value(Adventure.TUTORIAL, {Adventure.levels(Adventure.TUTORIAL)[0].get_file(): 2})
	Achievements.check_progress()
	for id: String in ["diff1_done", "diff1_stars", "explorer", "first_steps", "constellation"]:
		_expect(Achievements.is_unlocked(id), "progression : %s" % id)
	for id: String in ["diff2_done", "diff2_stars", "diff3_done", "adventurer", "legend", "graduate", "milky_way"]:
		_expect(not Achievements.is_unlocked(id), "progression : pas encore %s" % id)
	_expect(Achievements.progress("adventurer") == 49, "Aventurier : 49 / 50")
	_expect(Achievements.progress("diff2_stars") == rest * 2, "Étoile d'argent : %d / %d" % [rest * 2,
		Achievements.goal("diff2_stars")])
