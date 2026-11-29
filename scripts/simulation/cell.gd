class_name Cell
extends RefCounted
## Codes des couches de la grille (CdC §5) et petites règles associées.

## MAGMA : se propage dans la terre et le vide, tue ce qu'il recouvre (MagmaSystem).
enum Terrain { EMPTY, DIRT, WALL, CRACKED_WALL, EXTRACTION, MAGMA }
## SUPPORT_ITEM et DYNAMITE_ITEM : caisses de gadgets à ramasser (ne tombent pas).
enum Obj { NONE, ROCK, SAPPHIRE, EMERALD, AMETHYST, RUBY, SUN_CRYSTAL, SUPPORT_ITEM, DYNAMITE_ITEM }
enum Struct { NONE, SUPPORT }
## État d'un objet soumis à la gravité. Les états PENDING_* attendent le délai de grâce (CdC §7).
enum State { IDLE, PENDING_FALL, PENDING_ROLL_LEFT, PENDING_ROLL_RIGHT, FALLING }

## Directions : index utilisés par MinerInput et Miner.facing.
enum Dir { NONE, UP, RIGHT, DOWN, LEFT }
enum Creature { BEETLE, BUTTERFLY }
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


static func is_item(o: int) -> bool:
	return o == Obj.SUPPORT_ITEM or o == Obj.DYNAMITE_ITEM


## Tourne une direction d'un quart de tour (sens horaire si clockwise).
static func turn(dir: int, clockwise: bool) -> int:
	return (dir % 4) + 1 if clockwise else ((dir + 2) % 4) + 1


static func opposite(dir: int) -> int:
	return ((dir + 1) % 4) + 1


static func falls(o: int) -> bool:
	return o == Obj.ROCK or (GameConfig.CRYSTALS_FALL and is_crystal(o))
