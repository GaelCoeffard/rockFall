class_name ExtractionRaceMode
extends GameMode
## Course à l'extraction (CdC §10) : le premier mineur dont le score sécurisé atteint le quota gagne aussitôt.
## Si personne ne l'atteint avant la fin du chronomètre, le classement est celui de la Ruée.


func setup(sim: GameSimulation) -> void:
	if sim.quota <= 0:
		sim.quota = GameConfig.RACE_QUOTA


func step(sim: GameSimulation) -> void:
	for m in sim.miners:
		if m.secured >= sim.quota:
			finish(sim)
			return
	if sim.tick >= sim.duration_ticks:
		finish(sim)


## Ceux qui ont atteint le quota d'abord (le plus tôt en tête), puis les autres comme dans la Ruée.
func ranking(sim: GameSimulation) -> Array[Miner]:
	var list := sim.miners.duplicate()
	var q := sim.quota
	list.sort_custom(func(a: Miner, b: Miner) -> bool:
		var ra := a.secured >= q
		var rb := b.secured >= q
		if ra != rb:
			return ra
		if ra and a.secured_tick != b.secured_tick:
			return a.secured_tick < b.secured_tick
		return GameMode.by_secured(a, b))
	return list


func objective_text(sim: GameSimulation, focus: Miner) -> String:
	return Lang.t("Course : sécurise %d points le premier  (toi : %d)") % [sim.quota, focus.secured]


func result(sim: GameSimulation, focus: Miner) -> Dictionary:
	var first: Miner = ranking(sim)[0]
	var reached := first.secured >= sim.quota
	var sub := Lang.t("%s atteint %d points en premier.") % [GameMode.winner_name(first), sim.quota] if reached \
		else Lang.t("Personne n'a atteint le quota : le meilleur score l'emporte.")
	return {"title": Lang.t("Course gagnée !") if first == focus else Lang.t("Fin de la Course"), "subtitle": sub,
		"win": first == focus, "stars": 0}
