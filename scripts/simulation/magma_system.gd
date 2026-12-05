class_name MagmaSystem
extends RefCounted
## Magma (terrain Cell.Terrain.MAGMA) : une coulée qui grandit d'elle-même.
##
## Toutes les magma_check_ticks, chaque case de magma qui touche de la terre ou du vide a magma_grow_percent
## chances de s'étendre sur l'une de ces cases (tirage avec le générateur de la partie : identique partout).
## Au bout de magma_fast_ticks, il s'étend plus vite (magma_fast_percent). Ce qu'il recouvre meurt : créature
## (le papillon laisse ses cristaux). Un mineur, lui, le bloque comme un obstacle : le magma ne s'étend pas
## sur sa case et attend qu'il s'en aille. Il ne recouvre ni objet, ni support, ni mur, ni extraction ; les
## objets se posent dessus ; la dynamite le détruit ; on ne peut pas y entrer.
## - Enfermé (plus aucune case à envahir) : il refroidit, chaque case devient une émeraude. Un mineur compte
##   comme une paroi : boucher le dernier passage avec son mineur change la coulée en émeraudes.
## - Trop grand (magma_max_cells cases) : il durcit d'un coup, chaque case devient un rocher.


static func step(sim: GameSimulation) -> void:
	if sim.magma_check_ticks <= 0 or sim.tick % sim.magma_check_ticks != 0:
		return
	var w := sim.world
	var cells := PackedInt32Array()
	for i in w.terrain.size():
		if w.terrain[i] == Cell.Terrain.MAGMA:
			cells.append(i)
	if cells.is_empty():
		return
	var percent := sim.magma_fast_percent if sim.tick >= sim.magma_fast_ticks else sim.magma_grow_percent
	var can_grow := false
	var targets: Array[Vector2i] = []
	for i in cells:
		var c := w.cell_of(i)
		var options: Array[Vector2i] = []
		for d in range(1, 5):
			var n := c + Cell.DIR_VECTORS[d]
			if _growable(sim, n):
				options.append(n)
		if options.is_empty():
			continue
		can_grow = true
		if sim.rng.range_int(100) < percent:
			targets.append(options[sim.rng.range_int(options.size())])
	if not can_grow:
		_turn_into(sim, cells, GameConfig.MAGMA_COOL_OBJ, "magma_cool")
		return
	var count := cells.size()
	for n in targets:
		if not _growable(sim, n):
			continue   # déjà prise par une autre case de magma ce tick-ci
		w.terrain[w.idx(n)] = Cell.Terrain.MAGMA
		count += 1
		sim.emit("magma_grow", {"cell": n})
		var cr := sim.creature_at(n)
		if cr != null:
			CreatureSystem.destroy(sim, cr, "magma")
	if count >= sim.magma_max_cells:
		var all := PackedInt32Array()
		for i in w.terrain.size():
			if w.terrain[i] == Cell.Terrain.MAGMA:
				all.append(i)
		_turn_into(sim, all, Cell.Obj.ROCK, "magma_harden")


## Case libre (terre ou vide, sans objet ni support) et sans mineur dessus : le magma peut s'y étendre.
static func _growable(sim: GameSimulation, c: Vector2i) -> bool:
	if not _free(sim, c):
		return false
	for m in sim.miners:
		if m.alive and m.cell == c:
			return false
	return true


## Terre ou vide, sans objet ni support (sans regarder les mineurs).
static func _free(sim: GameSimulation, c: Vector2i) -> bool:
	var w := sim.world
	if not w.in_bounds(c):
		return false
	var i := w.idx(c)
	var t := w.terrain[i]
	return (t == Cell.Terrain.EMPTY or t == Cell.Terrain.DIRT) and w.obj[i] == Cell.Obj.NONE and w.structure[i] == Cell.Struct.NONE


static func _turn_into(sim: GameSimulation, cells: PackedInt32Array, obj: int, event: String) -> void:
	var w := sim.world
	var list: Array[Vector2i] = []
	for i in cells:
		w.terrain[i] = Cell.Terrain.EMPTY
		w.obj[i] = obj
		w.state[i] = Cell.State.IDLE
		w.timer[i] = 0
		list.append(w.cell_of(i))
	sim.emit(event, {"cells": list, "obj": obj})
