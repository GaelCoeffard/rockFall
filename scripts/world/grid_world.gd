class_name GridWorld
extends RefCounted
## Stockage de la grille : une couche par tableau, indexée y * width + x (CdC §5, §21).
## Ne connaît ni les mineurs ni les règles : c'est GameSimulation qui les applique.

## Caractères des niveaux (JSON et tests). Voir docs/LEVEL_FORMAT.md.
const CHAR_EMPTY := "."
const CHARS := {
	".": [Cell.Terrain.EMPTY, Cell.Obj.NONE],
	":": [Cell.Terrain.DIRT, Cell.Obj.NONE],
	"#": [Cell.Terrain.WALL, Cell.Obj.NONE],
	"%": [Cell.Terrain.CRACKED_WALL, Cell.Obj.NONE],
	"E": [Cell.Terrain.EXTRACTION, Cell.Obj.NONE],
	"~": [Cell.Terrain.MAGMA, Cell.Obj.NONE],
	"O": [Cell.Terrain.EMPTY, Cell.Obj.ROCK],
	"s": [Cell.Terrain.EMPTY, Cell.Obj.SAPPHIRE],
	"e": [Cell.Terrain.EMPTY, Cell.Obj.EMERALD],
	"a": [Cell.Terrain.EMPTY, Cell.Obj.AMETHYST],
	"r": [Cell.Terrain.EMPTY, Cell.Obj.RUBY],
	"g": [Cell.Terrain.EMPTY, Cell.Obj.SUN_CRYSTAL],
	"H": [Cell.Terrain.EMPTY, Cell.Obj.NONE],   # support (structure)
	"S": [Cell.Terrain.EMPTY, Cell.Obj.SUPPORT_ITEM],
	"D": [Cell.Terrain.EMPTY, Cell.Obj.DYNAMITE_ITEM],
	"b": [Cell.Terrain.EMPTY, Cell.Obj.NONE],   # scarabée (créature)
	"f": [Cell.Terrain.EMPTY, Cell.Obj.NONE],   # papillon de cristal (créature)
	"h": [Cell.Terrain.EMPTY, Cell.Obj.NONE],   # chasseur (créature, phase 8)
	"m": [Cell.Terrain.DIRT, Cell.Obj.NONE],    # taupe (créature, phase 8), dans la terre
	"X": [Cell.Terrain.EXIT, Cell.Obj.NONE],    # sortie de l'Aventure (phase 8)
	"M": [Cell.Terrain.MAGIC_WALL, Cell.Obj.NONE],   # mur magique
	"?": [Cell.Terrain.EMPTY, Cell.Obj.GADGET_ITEM],   # caisse mystère (phase 8)
	"B": [Cell.Terrain.EMPTY, Cell.Obj.SHIELD_ITEM],   # caisse à gadget imposé : bouclier
	"F": [Cell.Terrain.EMPTY, Cell.Obj.DRILL_ITEM],    # … foreuse
	"A": [Cell.Terrain.EMPTY, Cell.Obj.MAGNET_ITEM],   # … aimant
	"T": [Cell.Terrain.EMPTY, Cell.Obj.TELEPORT_ITEM], # … téléporteur
}
const CREATURE_CHARS := {"b": Cell.Creature.BEETLE, "f": Cell.Creature.BUTTERFLY, "h": Cell.Creature.HUNTER,
	"m": Cell.Creature.MOLE}
const SPAWN_CHARS := "1234"

var width: int
var height: int
var terrain := PackedByteArray()
var obj := PackedByteArray()
var state := PackedByteArray()
var timer := PackedByteArray()
var structure := PackedByteArray()
var moved_tick := PackedInt32Array()   ## dernier tick où l'objet de la case a bougé (un seul mouvement par tick)
var spawns: Array[Vector2i] = []        ## départs P1..P4
var creature_starts: Array[Array] = []  ## [[Cell.Creature, Vector2i], ...] dans l'ordre de lecture


func _init(w: int, h: int) -> void:
	width = w
	height = h
	var n := w * h
	for layer: PackedByteArray in [terrain, obj, state, timer, structure]:
		layer.resize(n)
		layer.fill(0)
	moved_tick.resize(n)
	moved_tick.fill(-1)


## Construit une grille depuis des lignes de texte (une ligne par rangée). Renvoie null si invalide.
static func from_rows(rows: PackedStringArray) -> GridWorld:
	if rows.is_empty():
		push_error("Niveau vide")
		return null
	var w := rows[0].length()
	var world := GridWorld.new(w, rows.size())
	var found := {}
	for y in rows.size():
		var row := rows[y]
		if row.length() != w:
			push_error("Ligne %d : %d caractères au lieu de %d" % [y, row.length(), w])
			return null
		for x in w:
			var ch := row[x]
			var c := Vector2i(x, y)
			if SPAWN_CHARS.contains(ch):
				found[SPAWN_CHARS.find(ch)] = c
				continue
			if not CHARS.has(ch):
				push_error("Caractère inconnu '%s' en %s" % [ch, c])
				return null
			var def: Array = CHARS[ch]
			world.terrain[world.idx(c)] = def[0]
			world.obj[world.idx(c)] = def[1]
			if ch == "H":
				world.structure[world.idx(c)] = Cell.Struct.SUPPORT
			if CREATURE_CHARS.has(ch):
				world.creature_starts.append([CREATURE_CHARS[ch], c])
	for k in range(SPAWN_CHARS.length()):
		if found.has(k):
			world.spawns.append(found[k])
		else:
			break
	return world


func idx(c: Vector2i) -> int:
	return c.y * width + c.x


func cell_of(i: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(i % width, i / width)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func terrain_at(c: Vector2i) -> int:
	return terrain[idx(c)] if in_bounds(c) else Cell.Terrain.WALL


func obj_at(c: Vector2i) -> int:
	return obj[idx(c)] if in_bounds(c) else Cell.Obj.NONE


func state_at(c: Vector2i) -> int:
	return state[idx(c)] if in_bounds(c) else Cell.State.IDLE


func structure_at(c: Vector2i) -> int:
	return structure[idx(c)] if in_bounds(c) else Cell.Struct.NONE


## Case où un objet peut entrer (sans tenir compte des mineurs) : vide, sans objet ni structure.
func is_open_for_object(c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	var i := idx(c)
	return terrain[i] == Cell.Terrain.EMPTY and obj[i] == Cell.Obj.NONE and structure[i] == Cell.Struct.NONE


func set_terrain(c: Vector2i, t: int) -> void:
	terrain[idx(c)] = t


func clear_object(c: Vector2i) -> void:
	var i := idx(c)
	obj[i] = Cell.Obj.NONE
	state[i] = Cell.State.IDLE
	timer[i] = 0


## Déplace l'objet de from vers to avec son état et son minuteur.
func move_object(from: Vector2i, to: Vector2i, tick: int) -> void:
	var a := idx(from)
	var b := idx(to)
	obj[b] = obj[a]
	state[b] = state[a]
	timer[b] = timer[a]
	moved_tick[b] = tick
	obj[a] = Cell.Obj.NONE
	state[a] = Cell.State.IDLE
	timer[a] = 0


## Octets décrivant l'état (sans moved_tick, qui n'est qu'un marqueur interne au tick).
func encode_state() -> PackedByteArray:
	var out := PackedByteArray()
	for layer: PackedByteArray in [terrain, obj, state, timer, structure]:
		out.append_array(layer)
	return out
