class_name MinerController
extends Node
## Source des commandes d'un mineur : joueur local, bot (phase 3) ou joueur distant (phase 4).


func get_input(_sim: GameSimulation, _miner: Miner) -> MinerInput:
	return MinerInput.new()
