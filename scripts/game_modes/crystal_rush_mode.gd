class_name CrystalRushMode
extends GameMode
## Ruée vers les cristaux (CdC §9) : à la fin du chronomètre, le plus haut score sécurisé gagne ;
## le butin transporté ne compte pas. Égalité : celui qui a atteint ce score le plus tôt.


func step(sim: GameSimulation) -> void:
	if sim.tick >= sim.duration_ticks:
		finish(sim)


func ranking(sim: GameSimulation) -> Array[Miner]:
	var list := sim.miners.duplicate()
	list.sort_custom(GameMode.by_secured)
	return list


func result(sim: GameSimulation, focus: Miner) -> Dictionary:
	var first: Miner = ranking(sim)[0]
	return {"title": Lang.t("Fin de la Ruée !"), "subtitle": "", "win": first == focus, "stars": 0}
