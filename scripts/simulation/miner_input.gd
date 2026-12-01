class_name MinerInput
extends RefCounted
## Commande d'un mineur pour un tick : direction maintenue + action. Tient sur un octet
## (bits 0-2 : direction Cell.Dir, bits 3-4 et 6 : action, bit 5 : nouvel appui), prêt pour le réseau.
## Le bit 6 (phase 8) porte le bit fort de l'action (SPECIAL = 4).
## Le bit « nouvel appui » ne sert qu'entre le téléphone et le serveur (RemoteController) : la simulation l'ignore.

## SPECIAL (phase 8) : utilise le gadget spécial porté (Cell.Gadget).
enum Action { NONE, INTERACT, SUPPORT, DYNAMITE, SPECIAL }

var dir: int = Cell.Dir.NONE
var action: int = Action.NONE
var press := false          ## en ligne : un appui de direction commence à ce tick (pression courte)


func _init(p_dir: int = Cell.Dir.NONE, p_action: int = Action.NONE) -> void:
	dir = p_dir
	action = p_action


func encode() -> int:
	return (dir & 7) | ((action & 3) << 3) | (((action >> 2) & 1) << 6) | (32 if press else 0)


static func decode(byte: int) -> MinerInput:
	var inp := MinerInput.new(byte & 7, ((byte >> 3) & 3) | (((byte >> 6) & 1) << 2))
	inp.press = (byte & 32) != 0
	return inp
