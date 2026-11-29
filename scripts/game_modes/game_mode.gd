class_name GameMode
extends RefCounted
## Règles propres à un mode de jeu (CdC §10) : la simulation de base ne change pas d'un mode à l'autre.


func step(_sim: GameSimulation) -> void:
	pass


## Temps restant en ticks (-1 si le mode n'a pas de chronomètre).
func remaining_ticks(_sim: GameSimulation) -> int:
	return -1


## Classement : mineurs du premier au dernier.
func ranking(sim: GameSimulation) -> Array[Miner]:
	return sim.miners.duplicate()
