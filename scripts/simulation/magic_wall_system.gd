class_name MagicWallSystem
extends RefCounted
## Mur magique (terrain Cell.Terrain.MAGIC_WALL, caractère « M »).
##
## Un rocher ou un cristal qui TOMBE sur un mur magique le traverse (GravitySystem) : un rocher en ressort en
## cristal (GameConfig.MAGIC_WALL_CRYSTAL), un cristal en ressort en rocher. Si la case sous le mur n'est pas
## libre (terre, mur, objet, mineur, créature, bord de la grotte…), l'objet est détruit. Un objet posé sur le
## mur sans tomber ne passe pas.
## Tous les murs magiques de la grotte partagent un même état (GameSimulation.magic_wall_end) :
##   en sommeil --(premier objet qui traverse)--> actifs pendant magic_wall_ticks (30 s)
##   --> éteints : ils deviennent des murs standard, définitivement.
## Le mur magique ne se creuse pas et résiste à la dynamite, comme le mur standard ; la foreuse le perce.


## Fin de l'activité : les murs magiques deviennent des murs standard.
static func step(sim: GameSimulation) -> void:
	if sim.magic_wall_end <= 0 or sim.tick < sim.magic_wall_end:
		return
	sim.magic_wall_end = -1
	var w := sim.world
	var list := cells(w)
	for c in list:
		w.set_terrain(c, Cell.Terrain.WALL)
	sim.emit("magic_wall_off", {"cells": list})


## L'objet en chute en c traverse le mur magique situé juste dessous (appelé par GravitySystem).
static func pass_through(sim: GameSimulation, c: Vector2i) -> void:
	var w := sim.world
	var wall := c + Vector2i.DOWN
	var dest := wall + Vector2i.DOWN
	var o := w.obj_at(c)
	var turned := GameConfig.MAGIC_WALL_CRYSTAL if o == Cell.Obj.ROCK else Cell.Obj.ROCK
	if sim.magic_wall_end == 0:
		sim.magic_wall_end = sim.tick + sim.magic_wall_ticks
		sim.emit("magic_wall_on", {"cell": wall, "cells": cells(w), "end": sim.magic_wall_end})
	w.clear_object(c)
	if not sim.is_free(dest):
		sim.emit("magic_pass", {"cell": wall, "from": c, "obj": o, "turned": turned, "destroyed": true})
		return
	var j := w.idx(dest)
	w.obj[j] = turned
	w.state[j] = Cell.State.FALLING
	w.timer[j] = sim.fall_ticks
	w.moved_tick[j] = sim.tick
	sim.emit("magic_pass", {"cell": wall, "from": c, "to": dest, "obj": o, "turned": turned, "destroyed": false})
	# Pour le rendu : l'objet transformé sort du mur et glisse jusqu'à la case du dessous.
	sim.emit("obj_move", {"from": wall, "to": dest, "obj": turned, "ticks": sim.fall_ticks})


## Cases des murs magiques de la grotte.
static func cells(w: GridWorld) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in w.terrain.size():
		if w.terrain[i] == Cell.Terrain.MAGIC_WALL:
			out.append(w.cell_of(i))
	return out


## Secondes d'activité restantes (0 en sommeil ou éteint), pour le rendu.
static func seconds_left(sim: GameSimulation) -> float:
	if sim.magic_wall_end <= 0:
		return 0.0
	return maxf(0.0, (sim.magic_wall_end - sim.tick) / float(GameConfig.TICK_RATE))


## Secondes écoulées depuis l'activation à l'instant affiché display_tick, ou -1 si le mur n'est pas actif.
static func active_seconds(sim: GameSimulation, display_tick: float) -> float:
	if sim.magic_wall_end <= 0:
		return -1.0
	return maxf(0.0, (display_tick - (sim.magic_wall_end - sim.magic_wall_ticks)) / float(GameConfig.TICK_RATE))
