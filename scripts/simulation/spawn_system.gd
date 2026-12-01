class_name SpawnSystem
extends RefCounted
## Mort, réapparition et invulnérabilité des mineurs (CdC §9).
## Vies limitées (sim.lives > 0 : Survie, Aventure) : après sa dernière vie, le mineur est éliminé (out).


static func step(sim: GameSimulation) -> void:
	for m in sim.miners:
		if m.alive:
			if m.invulnerable > 0:
				m.invulnerable -= 1
			if m.shield > 0:
				m.shield -= 1
			continue
		if m.left or m.out:
			continue
		m.respawn_timer -= 1
		if m.respawn_timer <= 0:
			_respawn(sim, m)


## killer : id du mineur responsable (dynamite), 0 sinon.
static func kill(sim: GameSimulation, m: Miner, cause: String, killer: int = 0) -> void:
	if not m.alive:
		return
	m.alive = false
	m.respawn_timer = sim.respawn_ticks
	m.deaths += 1
	m.shield = 0
	sim.emit("death", {"miner": m.id, "cell": m.cell, "cause": cause, "killer": killer, "lost": m.carried})
	LootSystem.drop(sim, m, m.cell)
	if sim.lives > 0 and m.deaths >= sim.lives:
		m.out = true
		m.out_tick = sim.tick
		sim.emit("eliminated", {"miner": m.id, "cell": m.cell})


static func _respawn(sim: GameSimulation, m: Miner) -> void:
	var c := find_spawn_cell(sim, m.spawn)
	m.alive = true
	m.cell = c
	m.from_cell = c
	m.cooldown = 0
	m.invulnerable = sim.invulnerable_ticks
	sim.emit("respawn", {"miner": m.id, "cell": c})


## Case de réapparition : le départ s'il est praticable, sinon la case praticable la plus proche,
## cherchée par anneaux de distance croissante dans un ordre fixe (déterministe).
static func find_spawn_cell(sim: GameSimulation, origin: Vector2i) -> Vector2i:
	var w := sim.world
	var limit := maxi(w.width, w.height)
	for r in limit:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if w.in_bounds(c) and w.obj_at(c) == Cell.Obj.NONE and sim.creature_at(c) == null \
						and (w.terrain_at(c) == Cell.Terrain.EMPTY or w.terrain_at(c) == Cell.Terrain.EXTRACTION):
					return c
	return origin
