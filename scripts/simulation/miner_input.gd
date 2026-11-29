class_name MinerInput
extends RefCounted
## Commande d'un mineur pour un tick : direction maintenue + action. Tient sur un octet
## (bits 0-2 : direction Cell.Dir, bits 3-4 : action), prêt pour le réseau (phase 4).

enum Action { NONE, INTERACT, SUPPORT, DYNAMITE }

var dir: int = Cell.Dir.NONE
var action: int = Action.NONE


func _init(p_dir: int = Cell.Dir.NONE, p_action: int = Action.NONE) -> void:
	dir = p_dir
	action = p_action


func encode() -> int:
	return (dir & 7) | ((action & 3) << 3)


static func decode(byte: int) -> MinerInput:
	return MinerInput.new(byte & 7, (byte >> 3) & 3)
