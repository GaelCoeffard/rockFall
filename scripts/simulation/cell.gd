class_name Cell
extends RefCounted
## Codes des couches de la grille (CdC §5) et petites règles associées.

## MAGMA : se propage dans la terre et le vide, tue les créatures qu'il recouvre ; les mineurs le bloquent (MagmaSystem).
## EXIT : sortie de l'Aventure (phase 8), fermée comme un mur tant que le quota n'est pas atteint.
## MAGIC_WALL : mur magique (MagicWallSystem) ; un objet qui tombe le traverse et change de nature.
enum Terrain { EMPTY, DIRT, WALL, CRACKED_WALL, EXTRACTION, MAGMA, EXIT, MAGIC_WALL }
## SUPPORT_ITEM et DYNAMITE_ITEM : caisses de gadgets à ramasser (ne tombent pas).
## GADGET_ITEM : caisse mystère (phase 8), donne un gadget spécial tiré au sort (Cell.Gadget).
## SHIELD_ITEM… TELEPORT_ITEM : caisses à gadget imposé (posées par le concepteur du niveau, toujours le même gadget).
enum Obj { NONE, ROCK, SAPPHIRE, EMERALD, AMETHYST, RUBY, SUN_CRYSTAL, SUPPORT_ITEM, DYNAMITE_ITEM, GADGET_ITEM,
	SHIELD_ITEM, DRILL_ITEM, MAGNET_ITEM, TELEPORT_ITEM }
enum Struct { NONE, SUPPORT }
## État d'un objet soumis à la gravité. Les états PENDING_* attendent le délai de grâce (CdC §7).
enum State { IDLE, PENDING_FALL, PENDING_ROLL_LEFT, PENDING_ROLL_RIGHT, FALLING }

## Directions : index utilisés par MinerInput et Miner.facing.
enum Dir { NONE, UP, RIGHT, DOWN, LEFT }
## HUNTER (chasseur) et MOLE (taupe) : créatures de la phase 8 (CreatureSystem).
enum Creature { BEETLE, BUTTERFLY, HUNTER, MOLE }
## Gadgets spéciaux (phase 8) : un seul à la fois, trouvé dans une caisse mystère (GadgetSystem).
enum Gadget { NONE, SHIELD, DRILL, MAGNET, TELEPORT }
const GADGET_NAMES := ["", "Bouclier", "Foreuse", "Aimant", "Téléporteur"]
const DIR_VECTORS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

const CRYSTAL_KEYS := {
	Obj.SAPPHIRE: "sapphire",
	Obj.EMERALD: "emerald",
	Obj.AMETHYST: "amethyst",
	Obj.RUBY: "ruby",
	Obj.SUN_CRYSTAL: "sun_crystal",
}


static func is_crystal(o: int) -> bool:
	return o >= Obj.SAPPHIRE and o <= Obj.SUN_CRYSTAL


static func crystal_value(o: int) -> int:
	return int(GameConfig.CRYSTAL_VALUES.get(CRYSTAL_KEYS.get(o, ""), 0))


## Objet sur lequel un rocher peut rouler (CdC §7 « objet arrondi »).
static func is_rounded(o: int) -> bool:
	return o == Obj.ROCK or is_crystal(o)


## Terrain sur lequel un objet roule comme sur un rocher (Boulder Dash : mur de briques). Le mur magique,
## lui, ne fait pas rouler (comme dans l'original) ; éteint, il devient un mur standard et fait rouler.
static func is_rounded_terrain(t: int) -> bool:
	return t == Terrain.WALL or t == Terrain.CRACKED_WALL


static func is_item(o: int) -> bool:
	return o == Obj.SUPPORT_ITEM or o == Obj.DYNAMITE_ITEM or o == Obj.GADGET_ITEM or fixed_gadget(o) != Gadget.NONE


## Gadget d'une caisse à gadget imposé (Gadget.NONE pour tout autre objet, caisse mystère comprise).
static func fixed_gadget(o: int) -> int:
	return o - Obj.SHIELD_ITEM + Gadget.SHIELD if o >= Obj.SHIELD_ITEM and o <= Obj.TELEPORT_ITEM else Gadget.NONE


## Tourne une direction d'un quart de tour (sens horaire si clockwise).
static func turn(dir: int, clockwise: bool) -> int:
	return (dir % 4) + 1 if clockwise else ((dir + 2) % 4) + 1


static func opposite(dir: int) -> int:
	return ((dir + 1) % 4) + 1


## Mur que la dynamite ne détruit pas : mur standard ou mur magique (la foreuse, elle, le perce).
static func is_hard_wall(t: int) -> bool:
	return t == Terrain.WALL or t == Terrain.MAGIC_WALL


static func falls(o: int) -> bool:
	return o == Obj.ROCK or (GameConfig.CRYSTALS_FALL and is_crystal(o))


## Noms des gadgets (GADGET_NAMES), pour l'outil d'extraction (tools/i18n_extract.gd) : traduits à l'affichage.
static func _i18n() -> void:
	Lang.mark("Bouclier")
	Lang.mark("Foreuse")
	Lang.mark("Aimant")
	Lang.mark("Téléporteur")
