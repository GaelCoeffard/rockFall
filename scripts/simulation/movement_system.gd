class_name MovementSystem
extends RefCounted
## Actions et déplacements des mineurs (CdC §6, §11, §15) : une case à la fois, creuser, collecter,
## pousser un rocher, interagir, poser un support ou une dynamite.
## Les mineurs se traversent : ils ne peuvent jamais se bloquer mutuellement (GAME_DESIGN.md).


static func step(sim: GameSimulation, inputs: Dictionary) -> void:
	var n := sim.miners.size()
	if n == 0:
		return
	# Priorité tournante : à chaque tick, un autre mineur passe en premier (équité des conflits,
	# par exemple deux mineurs qui visent le même cristal au même tick).
	var first := sim.tick % n
	for k in n:
		var m := sim.miners[(first + k) % n]
		if not m.alive:
			continue
		if m.cooldown > 0:
			m.cooldown -= 1
		var input: MinerInput = inputs.get(m.id)
		if input == null:
			continue
		# L'action passe avant le déplacement et ne dépend pas de lui (gadget utilisable en marchant).
		if input.action != MinerInput.Action.NONE:
			GadgetSystem.use(sim, m, input.action)
			if not m.alive:
				continue
		if input.dir == Cell.Dir.NONE or m.cooldown > 0:
			continue
		m.attempts += 1
		m.facing = input.dir
		_try_move(sim, m, input.dir)


static func _try_move(sim: GameSimulation, m: Miner, dir: int) -> void:
	var w := sim.world
	var target := m.cell + Cell.DIR_VECTORS[dir]
	if not w.in_bounds(target):
		return
	var ter := w.terrain_at(target)
	if Cell.is_hard_wall(ter) or ter == Cell.Terrain.CRACKED_WALL or ter == Cell.Terrain.MAGMA:
		return
	if ter == Cell.Terrain.EXIT and not sim.exit_open:
		return   # sortie de l'Aventure fermée tant que le quota n'est pas atteint
	var o := w.obj_at(target)
	if o == Cell.Obj.ROCK:
		if not _push_rock(sim, target, dir):
			return
	elif Cell.is_crystal(o):
		w.clear_object(target)
		LootSystem.collect(sim, m, target, o)
	elif Cell.is_item(o):
		w.clear_object(target)
		GadgetSystem.pick_up(sim, m, target, o)
	if ter == Cell.Terrain.DIRT:
		w.set_terrain(target, Cell.Terrain.EMPTY)
		sim.emit("dig", {"miner": m.id, "cell": target})
	m.from_cell = m.cell
	m.cell = target
	m.move_tick = sim.tick
	m.cooldown = sim.move_ticks
	sim.emit("move", {"miner": m.id, "from": m.from_cell, "to": target})
	if sim.creature_at(target) != null:
		if m.invulnerable == 0:
			SpawnSystem.kill(sim, m, "creature")
			return
		if m.shield > 0:
			sim.emit("shield_block", {"miner": m.id, "cell": target, "cause": "creature"})
	if ter == Cell.Terrain.EXTRACTION and m.carried > 0:
		LootSystem.secure(sim, m)


## Poussée horizontale d'un seul rocher immobile vers une case libre (CdC §6).
## Un rocher poussé au-dessus du vide part aussitôt en chute (sans délai de grâce) : on ne peut
## pas le pousser plus loin. Un rocher qui attend de tomber ou de rouler ne se pousse pas non plus.
static func _push_rock(sim: GameSimulation, rock: Vector2i, dir: int) -> bool:
	if dir != Cell.Dir.LEFT and dir != Cell.Dir.RIGHT:
		return false
	var w := sim.world
	if w.state_at(rock) != Cell.State.IDLE or w.moved_tick[w.idx(rock)] == sim.tick:
		return false
	var dest := rock + Cell.DIR_VECTORS[dir]
	if not sim.is_free(dest):
		return false
	w.move_object(rock, dest, sim.tick)
	var j := w.idx(dest)
	if w.is_open_for_object(dest + Vector2i.DOWN):
		# Chute dès la fin de la poussée : le rocher descend d'une case à chaque cycle de chute.
		w.state[j] = Cell.State.FALLING
		w.timer[j] = sim.move_ticks
	else:
		w.state[j] = Cell.State.IDLE
		w.timer[j] = 0
	sim.emit("obj_move", {"from": rock, "to": dest, "obj": Cell.Obj.ROCK, "ticks": sim.move_ticks, "push": true})
	return true
