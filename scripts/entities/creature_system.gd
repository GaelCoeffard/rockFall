class_name CreatureSystem
extends RefCounted
## Comportement des créatures (CdC §12) : simple, prévisible et exploitable.
##
## Scarabée : longe les parois en gardant le mur à sa gauche (essaie gauche, tout droit, droite,
## demi-tour). Papillon de cristal : même principe, mur à droite. Les deux tuent au contact
## (même case) et meurent écrasés par un objet qui tombe ; le papillon se transforme alors en
## cristaux sur les cases libres les plus proches, le scarabée explose en 3 × 3 comme une dynamite. Ils ne se déplacent que dans les galeries vides.
##
## Phase 8 :
## - Chasseur : plus lent qu'un mineur ; s'il en voit un à HUNTER_RANGE cases ou moins (Manhattan), il fait
##   le pas qui l'en rapproche le plus (sans demi-tour, sauf s'il n'a pas le choix) ; sinon il longe les parois
##   comme le scarabée. Galeries vides seulement : la terre le bloque. Tue au contact.
## - Taupe : creuse la terre en ligne droite, tourne quand elle est bloquée et parfois au hasard (générateur de
##   la partie). Inoffensive, mais ses galeries libèrent les rochers. Ne traverse ni rocher, ni cristal, ni mur.


static func step(sim: GameSimulation) -> void:
	for cr in sim.creatures:
		if not cr.alive:
			continue
		if cr.cooldown > 0:
			cr.cooldown -= 1
			continue
		cr.cooldown = move_ticks(sim, cr.kind) - 1
		match cr.kind:
			Cell.Creature.HUNTER:
				_hunt(sim, cr)
			Cell.Creature.MOLE:
				_burrow(sim, cr)
			_:
				_follow_wall(sim, cr, cr.kind == Cell.Creature.BUTTERFLY)
	# Contact avec les mineurs (la taupe est inoffensive).
	for cr in sim.creatures:
		if not cr.alive or cr.kind == Cell.Creature.MOLE:
			continue
		for m in sim.miners:
			if m.alive and m.cell == cr.cell:
				if m.invulnerable == 0:
					SpawnSystem.kill(sim, m, "creature")
				elif m.shield > 0:
					sim.emit("shield_block", {"miner": m.id, "cell": m.cell, "cause": "creature"})
	sim.creatures = sim.creatures.filter(func(cr: Creature) -> bool: return cr.alive)


static func move_ticks(sim: GameSimulation, kind: int) -> int:
	match kind:
		Cell.Creature.HUNTER:
			return maxi(1, sim.hunter_move_ticks)
		Cell.Creature.MOLE:
			return maxi(1, sim.mole_move_ticks)
	return maxi(1, sim.creature_move_ticks)


static func _go(sim: GameSimulation, cr: Creature, d: int) -> void:
	cr.dir = d
	cr.from_cell = cr.cell
	cr.cell = cr.cell + Cell.DIR_VECTORS[d]
	cr.move_tick = sim.tick


## Longe les parois : mur à gauche (sens antihoraire d'essai) ou à droite (clockwise).
static func _follow_wall(sim: GameSimulation, cr: Creature, clockwise: bool) -> void:
	# Ordre d'essai : côté du mur, tout droit, autre côté, demi-tour.
	var order := [Cell.turn(cr.dir, clockwise), cr.dir, Cell.turn(cr.dir, not clockwise), Cell.opposite(cr.dir)]
	for d: int in order:
		if _can_enter(sim, cr.cell + Cell.DIR_VECTORS[d]):
			_go(sim, cr, d)
			return


static func _hunt(sim: GameSimulation, cr: Creature) -> void:
	var target: Miner = null
	var best := GameConfig.HUNTER_RANGE + 1
	for m in sim.miners:
		if not m.alive:
			continue
		var d := absi(m.cell.x - cr.cell.x) + absi(m.cell.y - cr.cell.y)
		if d < best:
			best = d
			target = m
	if target == null:
		_follow_wall(sim, cr, false)
		return
	# Directions classées par distance au mineur après le pas (à égalité : la direction actuelle, puis
	# haut, droite, bas, gauche) ; le demi-tour n'est pris qu'en dernier recours.
	var dirs: Array[int] = [cr.dir, Cell.Dir.UP, Cell.Dir.RIGHT, Cell.Dir.DOWN, Cell.Dir.LEFT]
	var back := Cell.opposite(cr.dir)
	var choice := Cell.Dir.NONE
	var choice_d := 1 << 30
	for d in dirs:
		if d == back:
			continue
		var c := cr.cell + Cell.DIR_VECTORS[d]
		if not _can_enter(sim, c):
			continue
		var dist := absi(target.cell.x - c.x) + absi(target.cell.y - c.y)
		if dist < choice_d:
			choice_d = dist
			choice = d
	if choice == Cell.Dir.NONE and _can_enter(sim, cr.cell + Cell.DIR_VECTORS[back]):
		choice = back
	if choice != Cell.Dir.NONE:
		_go(sim, cr, choice)


static func _burrow(sim: GameSimulation, cr: Creature) -> void:
	var order: Array[int] = [cr.dir, Cell.turn(cr.dir, true), Cell.turn(cr.dir, false), Cell.opposite(cr.dir)]
	if sim.rng.range_int(100) < GameConfig.MOLE_TURN_PERCENT:
		var side := Cell.turn(cr.dir, sim.rng.range_int(2) == 0)
		order = [side, cr.dir, Cell.opposite(side), Cell.opposite(cr.dir)]
	for d in order:
		var c := cr.cell + Cell.DIR_VECTORS[d]
		if _mole_can_enter(sim, c):
			if sim.world.terrain_at(c) == Cell.Terrain.DIRT:
				sim.world.set_terrain(c, Cell.Terrain.EMPTY)
				sim.emit("dig", {"cell": c, "miner": 0})
			_go(sim, cr, d)
			return


static func _mole_can_enter(sim: GameSimulation, c: Vector2i) -> bool:
	var w := sim.world
	if not w.in_bounds(c):
		return false
	var ter := w.terrain_at(c)
	return (ter == Cell.Terrain.EMPTY or ter == Cell.Terrain.DIRT) and w.obj_at(c) == Cell.Obj.NONE \
			and w.structure_at(c) == Cell.Struct.NONE and sim.creature_at(c) == null


## Les créatures traversent les mineurs (pour les tuer) mais pas le reste.
static func _can_enter(sim: GameSimulation, c: Vector2i) -> bool:
	return sim.world.is_open_for_object(c) and sim.creature_at(c) == null


## Écrasée par un objet, prise dans une explosion ou dans le magma. Un scarabée explose alors en 3 × 3
## comme une dynamite (GadgetSystem.creature_blast) ; owner : poseur de la dynamite en cause, 0 sinon.
static func destroy(sim: GameSimulation, cr: Creature, cause: String, owner: int = 0) -> void:
	if not cr.alive:
		return
	cr.alive = false
	sim.emit("creature_death", {"cell": cr.cell, "kind": cr.kind, "cause": cause, "owner": owner})
	if cr.kind == Cell.Creature.BEETLE:
		GadgetSystem.creature_blast(sim, cr.cell, owner)
	if cr.kind == Cell.Creature.BUTTERFLY:
		var drop := GameConfig.BUTTERFLY_DROP
		var cells := sim.nearest_free_cells(cr.cell, drop.size())
		for i in cells.size():
			sim.world.obj[sim.world.idx(cells[i])] = drop[i]
			sim.emit("crystal_spawn", {"cell": cells[i], "obj": drop[i]})
