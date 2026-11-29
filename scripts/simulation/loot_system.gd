class_name LootSystem
extends RefCounted
## Collecte, sécurisation et redistribution du butin (CdC §9).


static func collect(sim: GameSimulation, m: Miner, cell: Vector2i, o: int) -> void:
	var value := Cell.crystal_value(o)
	m.carried += value
	m.crystals_collected += 1
	sim.emit("collect", {"miner": m.id, "cell": cell, "obj": o, "value": value})


## Transfère le butin transporté vers le score sécurisé (mineur sur un point d'extraction).
static func secure(sim: GameSimulation, m: Miner) -> void:
	var amount := m.carried
	if amount <= 0:
		return
	m.secured += amount
	m.carried = 0
	m.secured_tick = sim.tick
	sim.emit("secure", {"miner": m.id, "cell": m.cell, "amount": amount})


## Mort : le butin transporté retombe en cristaux sur les cases libres les plus proches, sans perte ni
## duplication (les plus gros cristaux d'abord). S'il n'y a vraiment plus aucune place, le reste est perdu.
static func drop(sim: GameSimulation, m: Miner, origin: Vector2i) -> void:
	var value := m.carried
	m.carried = 0
	if value <= 0:
		return
	var pieces: Array[int] = []
	for o in [Cell.Obj.SUN_CRYSTAL, Cell.Obj.RUBY, Cell.Obj.AMETHYST, Cell.Obj.EMERALD, Cell.Obj.SAPPHIRE]:
		var v := Cell.crystal_value(o)
		while value >= v:
			pieces.append(o)
			value -= v
	var cells := sim.nearest_free_cells(origin, pieces.size())
	var lost := 0
	for i in pieces.size():
		if i < cells.size():
			sim.world.obj[sim.world.idx(cells[i])] = pieces[i]
			sim.emit("crystal_spawn", {"cell": cells[i], "obj": pieces[i]})
		else:
			lost += Cell.crystal_value(pieces[i])
	sim.emit("loot_dropped", {"miner": m.id, "cell": origin, "pieces": pieces.size(), "lost": lost})
