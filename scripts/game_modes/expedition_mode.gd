class_name ExpeditionMode
extends GameMode
## Expédition coopérative (CdC §10) : tous les mineurs (bots compris) forment une équipe. Ensemble, ils doivent
## sécuriser un quota de cristaux avant la fin du chronomètre ; tout le monde gagne ou perd ensemble.
## Quota par défaut : EXPEDITION_PERCENT % des cristaux de la grotte à 4 mineurs, moins s'ils sont moins
## nombreux (le butin d'un mineur mort reste dans la grotte : rien n'est perdu pour l'équipe).


func setup(sim: GameSimulation) -> void:
	if sim.quota <= 0:
		var n := sim.miners.size()
		@warning_ignore("integer_division")
		sim.quota = maxi(10, GameMode.crystal_total(sim) * GameConfig.EXPEDITION_PERCENT * (n + 2) / 600)


static func team_secured(sim: GameSimulation) -> int:
	var total := 0
	for m in sim.miners:
		total += m.secured
	return total


func step(sim: GameSimulation) -> void:
	if team_secured(sim) >= sim.quota or sim.tick >= sim.duration_ticks:
		finish(sim)


## Classement par contribution à l'équipe.
func ranking(sim: GameSimulation) -> Array[Miner]:
	var list := sim.miners.duplicate()
	list.sort_custom(GameMode.by_secured)
	return list


func objective_text(sim: GameSimulation, _focus: Miner) -> String:
	return Lang.t("Expédition : %d / %d points pour l'équipe") % [team_secured(sim), sim.quota]


func result(sim: GameSimulation, _focus: Miner) -> Dictionary:
	var win := team_secured(sim) >= sim.quota
	return {"title": Lang.t("Expédition réussie !") if win else Lang.t("Expédition manquée"),
		"subtitle": Lang.t("L'équipe a sécurisé %d points sur %d.") % [team_secured(sim), sim.quota], "win": win, "stars": 0}
