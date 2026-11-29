class_name CreatureSystem
extends RefCounted
## Comportement des créatures (CdC §12) : simple, prévisible et exploitable.
##
## Scarabée : longe les parois en gardant le mur à sa gauche (essaie gauche, tout droit, droite,
## demi-tour). Papillon de cristal : même principe, mur à droite. Les deux tuent au contact
## (même case) et meurent écrasés par un objet qui tombe ; le papillon se transforme alors en
## cristaux sur les cases libres les plus proches. Ils ne se déplacent que dans les galeries vides.


static func step(sim: GameSimulation) -> void:
	for cr in sim.creatures:
		if not cr.alive:
			continue
		if cr.cooldown > 0:
			cr.cooldown -= 1
			continue
		cr.cooldown = sim.creature_move_ticks - 1
		var clockwise := cr.kind == Cell.Creature.BUTTERFLY
		# Ordre d'essai : côté du mur, tout droit, autre côté, demi-tour.
		var order := [Cell.turn(cr.dir, clockwise), cr.dir, Cell.turn(cr.dir, not clockwise), Cell.opposite(cr.dir)]
		for d: int in order:
			var c := cr.cell + Cell.DIR_VECTORS[d]
			if _can_enter(sim, c):
				cr.dir = d
				cr.from_cell = cr.cell
				cr.cell = c
				cr.move_tick = sim.tick
				break
	# Contact avec les mineurs.
	for cr in sim.creatures:
		if not cr.alive:
			continue
		for m in sim.miners:
			if m.alive and m.cell == cr.cell and m.invulnerable == 0:
				SpawnSystem.kill(sim, m, "creature")
	sim.creatures = sim.creatures.filter(func(cr: Creature) -> bool: return cr.alive)


## Les créatures traversent les mineurs (pour les tuer) mais pas le reste.
static func _can_enter(sim: GameSimulation, c: Vector2i) -> bool:
	return sim.world.is_open_for_object(c) and sim.creature_at(c) == null


## Écrasée par un objet ou prise dans une explosion.
static func destroy(sim: GameSimulation, cr: Creature, cause: String) -> void:
	if not cr.alive:
		return
	cr.alive = false
	sim.emit("creature_death", {"cell": cr.cell, "kind": cr.kind, "cause": cause})
	if cr.kind == Cell.Creature.BUTTERFLY:
		var drop := GameConfig.BUTTERFLY_DROP
		var cells := sim.nearest_free_cells(cr.cell, drop.size())
		for i in cells.size():
			sim.world.obj[sim.world.idx(cells[i])] = drop[i]
			sim.emit("crystal_spawn", {"cell": cells[i], "obj": drop[i]})
