class_name CrystalRushMode
extends GameMode
## Ruée vers les cristaux (CdC §9) : à la fin du chronomètre, le plus haut score sécurisé gagne ;
## le butin transporté ne compte pas. Égalité : celui qui a atteint ce score le plus tôt.


func step(sim: GameSimulation) -> void:
	if sim.tick >= sim.duration_ticks and not sim.finished:
		sim.finished = true
		var order: Array = []
		for m in ranking(sim):
			order.append(m.id)
		sim.emit("game_over", {"ranking": order})


func remaining_ticks(sim: GameSimulation) -> int:
	return maxi(0, sim.duration_ticks - sim.tick)


func ranking(sim: GameSimulation) -> Array[Miner]:
	var list := sim.miners.duplicate()
	list.sort_custom(func(a: Miner, b: Miner) -> bool:
		if a.secured != b.secured:
			return a.secured > b.secured
		if a.secured_tick != b.secured_tick:
			return a.secured_tick < b.secured_tick
		return a.slot < b.slot)
	return list
