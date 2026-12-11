class_name GadgetSystem
extends RefCounted
## Interaction, supports en bois et dynamite (CdC §11, §15).
##
## Support : posé sur la case regardée (vide, ou terre remplacée dans le même tick : aucun tick de
## gravité entre les deux), laisse passer les mineurs, empêche les objets d'entrer dans sa case,
## retirable par n'importe quel mineur, détruit par les explosions.
## Dynamite : posée sur la case du mineur, explose après la mèche sur une zone carrée ; détruit terre,
## murs fissurés, supports, rochers et créatures, élimine les mineurs ; cristaux, murs et extractions
## résistent ; une charge prise dans une explosion explose aussitôt (réaction en chaîne).
## Scarabée détruit : explose exactement comme une dynamite (creature_blast).
##
## Gadgets spéciaux (phase 8) : la caisse mystère donne un gadget tiré au sort (générateur de la partie) ;
## le mineur n'en porte qu'un, une nouvelle caisse le remplace. Bouton Gadget / G pour l'utiliser :
## - Bouclier : invulnérable SHIELD_TICKS (rochers, explosions, créatures, magma) ;
## - Foreuse : creuse devant le mineur une galerie droite de DRILL_LENGTH cases ; perce tout (terre, magma,
##   murs fissurés, murs standard et murs magiques, rochers) sauf le bord de la grotte, une extraction ou une
##   sortie, où elle s'arrête ; tue les créatures de la galerie (un scarabée explose) ; cristaux, caisses et
##   supports restent en place ;
## - Aimant : ramasse tous les cristaux à MAGNET_RADIUS cases ou moins ;
## - Téléporteur : transporte le mineur sur l'extraction la plus proche (le butin est aussitôt sécurisé), ou à
##   son départ s'il n'y en a pas.


static func use(sim: GameSimulation, m: Miner, action: int) -> void:
	match action:
		MinerInput.Action.INTERACT:
			_interact(sim, m)
		MinerInput.Action.SUPPORT:
			_place_support(sim, m)
		MinerInput.Action.DYNAMITE:
			_place_dynamite(sim, m)
		MinerInput.Action.SPECIAL:
			use_special(sim, m)


## Retire un support (case regardée, sinon sa propre case), ramasse le cristal regardé ou creuse la case
## regardée, toujours sans avancer (comme le « snap » de Boulder Dash).
static func _interact(sim: GameSimulation, m: Miner) -> void:
	var w := sim.world
	var target := m.cell + Cell.DIR_VECTORS[m.facing]
	for c: Vector2i in [target, m.cell]:
		if w.structure_at(c) == Cell.Struct.SUPPORT:
			w.structure[w.idx(c)] = Cell.Struct.NONE
			m.supports += 1
			sim.emit("support_removed", {"miner": m.id, "cell": c})
			return
	if not w.in_bounds(target):
		return
	var o := w.obj_at(target)
	if Cell.is_crystal(o):
		w.clear_object(target)
		LootSystem.collect(sim, m, target, o)
		return
	if w.terrain_at(target) == Cell.Terrain.DIRT:
		w.set_terrain(target, Cell.Terrain.EMPTY)
		sim.emit("dig", {"miner": m.id, "cell": target})


static func can_place_support(sim: GameSimulation, c: Vector2i) -> bool:
	var w := sim.world
	if not w.in_bounds(c) or w.structure_at(c) != Cell.Struct.NONE or w.obj_at(c) != Cell.Obj.NONE:
		return false
	if sim.creature_at(c) != null:
		return false
	var ter := w.terrain_at(c)
	return ter == Cell.Terrain.EMPTY or ter == Cell.Terrain.DIRT


static func _place_support(sim: GameSimulation, m: Miner) -> void:
	if m.supports <= 0:
		return
	var w := sim.world
	var target := m.cell + Cell.DIR_VECTORS[m.facing]
	if not can_place_support(sim, target):
		return
	# Remplacement atomique : la terre disparaît et le support apparaît dans le même tick,
	# avant la gravité (GameSimulation.step) : le rocher au-dessus ne voit jamais de case vide.
	if w.terrain_at(target) == Cell.Terrain.DIRT:
		w.set_terrain(target, Cell.Terrain.EMPTY)
	w.structure[w.idx(target)] = Cell.Struct.SUPPORT
	m.supports -= 1
	sim.emit("support_placed", {"miner": m.id, "cell": target})


static func _place_dynamite(sim: GameSimulation, m: Miner) -> void:
	if m.dynamite <= 0 or sim.charge_at(m.cell) != null:
		return
	sim.charges.append(Charge.new(m.cell, sim.dynamite_fuse_ticks, m.id, sim.tick))
	m.dynamite -= 1
	sim.emit("dynamite_placed", {"miner": m.id, "cell": m.cell})


static func pick_up(sim: GameSimulation, m: Miner, cell: Vector2i, o: int) -> void:
	if o == Cell.Obj.SUPPORT_ITEM:
		m.supports += GameConfig.SUPPORT_PICKUP_AMOUNT
	elif o == Cell.Obj.DYNAMITE_ITEM:
		m.dynamite += GameConfig.DYNAMITE_PICKUP_AMOUNT
	elif o == Cell.Obj.GADGET_ITEM:
		m.special = draw_gadget(sim)
	else:
		m.special = Cell.fixed_gadget(o)   # caisse à gadget imposé : jamais de tirage
	var given := m.special if o != Cell.Obj.SUPPORT_ITEM and o != Cell.Obj.DYNAMITE_ITEM else 0
	sim.emit("pickup", {"miner": m.id, "cell": cell, "obj": o, "gadget": given})


## Gadget tiré au sort selon GADGET_WEIGHTS.
static func draw_gadget(sim: GameSimulation) -> int:
	var total := 0
	for wgt in GameConfig.GADGET_WEIGHTS:
		total += wgt
	var r := sim.rng.range_int(total)
	for g in GameConfig.GADGET_WEIGHTS.size():
		r -= GameConfig.GADGET_WEIGHTS[g]
		if r < 0:
			return g
	return Cell.Gadget.SHIELD


# --- Gadgets spéciaux (phase 8) -------------------------------------------------------

static func use_special(sim: GameSimulation, m: Miner) -> void:
	var g := m.special
	if g == Cell.Gadget.NONE:
		return
	m.special = Cell.Gadget.NONE
	match g:
		Cell.Gadget.SHIELD:
			m.shield = GameConfig.SHIELD_TICKS
			m.invulnerable = maxi(m.invulnerable, GameConfig.SHIELD_TICKS)
			sim.emit("shield", {"miner": m.id, "cell": m.cell})
		Cell.Gadget.DRILL:
			_drill(sim, m)
		Cell.Gadget.MAGNET:
			_magnet(sim, m)
		Cell.Gadget.TELEPORT:
			_teleport(sim, m)


static func _drill(sim: GameSimulation, m: Miner) -> void:
	var w := sim.world
	var step := Cell.DIR_VECTORS[m.facing]
	var cells: Array[Vector2i] = []
	var c := m.cell
	for k in GameConfig.DRILL_LENGTH:
		c += step
		if not w.in_bounds(c):
			break
		if _is_border(w, c):
			break
		var ter := w.terrain_at(c)
		if ter == Cell.Terrain.EXTRACTION or ter == Cell.Terrain.EXIT:
			break
		if ter != Cell.Terrain.EMPTY:
			w.set_terrain(c, Cell.Terrain.EMPTY)
		if w.obj_at(c) == Cell.Obj.ROCK:
			w.clear_object(c)
		cells.append(c)
	sim.emit("drill", {"miner": m.id, "cell": m.cell, "dir": m.facing, "cells": cells})
	# Créatures touchées, après le décor (un scarabée explose sur une galerie déjà creusée).
	for cc in cells:
		var cr := sim.creature_at(cc)
		if cr != null:
			CreatureSystem.destroy(sim, cr, "drill", m.id)


## Case du bord de la grille : le mur d'enceinte de la grotte, que même la foreuse ne perce pas.
static func _is_border(w: GridWorld, c: Vector2i) -> bool:
	return c.x <= 0 or c.y <= 0 or c.x >= w.width - 1 or c.y >= w.height - 1


static func _magnet(sim: GameSimulation, m: Miner) -> void:
	var w := sim.world
	var r := GameConfig.MAGNET_RADIUS
	var count := 0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := m.cell + Vector2i(dx, dy)
			var o := w.obj_at(c)
			if Cell.is_crystal(o):
				w.clear_object(c)
				LootSystem.collect(sim, m, c, o)
				count += 1
	sim.emit("magnet", {"miner": m.id, "cell": m.cell, "count": count})


static func _teleport(sim: GameSimulation, m: Miner) -> void:
	var w := sim.world
	var best := Vector2i(-1, -1)
	var best_d := 1 << 30
	for i in w.terrain.size():
		if w.terrain[i] == Cell.Terrain.EXTRACTION:
			var c := w.cell_of(i)
			var d := absi(c.x - m.cell.x) + absi(c.y - m.cell.y)
			if d < best_d:
				best_d = d
				best = c
	if best.x < 0:
		best = SpawnSystem.find_spawn_cell(sim, m.spawn)
	var from := m.cell
	m.cell = best
	m.from_cell = best
	m.move_tick = sim.tick
	m.cooldown = sim.move_ticks
	sim.emit("teleport", {"miner": m.id, "from": from, "cell": best})
	if w.terrain_at(best) == Cell.Terrain.EXTRACTION and m.carried > 0:
		LootSystem.secure(sim, m)


## Comptes à rebours et explosions (dans l'ordre de pose).
static func step(sim: GameSimulation) -> void:
	var due: Array[Charge] = []
	for ch in sim.charges:
		ch.timer -= 1
		if ch.timer <= 0:
			due.append(ch)
	for ch in due:
		if sim.charges.has(ch):
			explode(sim, ch)


## Explose une charge, puis les charges prises dans la zone (file d'attente, ordre déterministe).
static func explode(sim: GameSimulation, first: Charge) -> void:
	_run_blasts(sim, [{"cell": first.cell, "owner": first.owner, "charge": first}])


## Explosion d'un scarabée détruit (écrasé, pris dans une explosion ou dans le magma), comme dans les niveaux
## originaux : même zone et mêmes effets que la dynamite (murs fissurés détruits, murs normaux intacts).
## owner : poseur de la dynamite qui l'a déclenchée (0 sinon), pour les succès.
static func creature_blast(sim: GameSimulation, center: Vector2i, owner: int = 0) -> void:
	_run_blasts(sim, [{"cell": center, "owner": owner, "creature": true}])


## Une explosion par entrée : {cell, owner, charge (dynamite) ou creature (scarabée)}. Les charges prises
## dans la zone s'ajoutent à la file ; un scarabée pris dans la zone explose aussitôt (CreatureSystem.destroy).
static func _run_blasts(sim: GameSimulation, queue: Array) -> void:
	while not queue.is_empty():
		var b: Dictionary = queue.pop_front()
		var ch: Charge = b.get("charge")
		if ch != null:
			if not sim.charges.has(ch):
				continue
			sim.charges.erase(ch)
		var by_creature: bool = b.get("creature", false)
		var center: Vector2i = b.cell
		var owner: int = b.owner
		var cells := _zone(sim, center)
		sim.emit("explosion", {"cell": center, "radius": sim.dynamite_radius, "owner": owner,
				"source": "creature" if by_creature else "dynamite"})
		# 1. Décor et objets.
		for c in cells:
			_blast_cell(sim, c)
		# 2. Créatures et mineurs (après le décor : le butin et les cristaux du papillon tombent
		#    sur des cases déjà dégagées).
		for c in cells:
			var cr := sim.creature_at(c)
			if cr != null:
				CreatureSystem.destroy(sim, cr, "explosion", owner)
		for c in cells:
			for m in sim.miners:
				if m.alive and m.cell == c:
					if m.invulnerable == 0:
						SpawnSystem.kill(sim, m, "explosion", owner)
					elif m.shield > 0:
						sim.emit("shield_block", {"miner": m.id, "cell": c, "cause": "explosion"})
		# 3. Réaction en chaîne.
		for other in sim.charges:
			if cells.has(other.cell) and not queue.any(func(q: Dictionary) -> bool: return q.get("charge") == other):
				queue.append({"cell": other.cell, "owner": other.owner, "charge": other})


static func _zone(sim: GameSimulation, center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := sim.dynamite_radius
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := center + Vector2i(dx, dy)
			if sim.world.in_bounds(c):
				out.append(c)
	return out


static func _blast_cell(sim: GameSimulation, c: Vector2i) -> void:
	var w := sim.world
	var i := w.idx(c)
	var ter := w.terrain[i]
	if Cell.is_hard_wall(ter) or ter == Cell.Terrain.EXTRACTION or ter == Cell.Terrain.EXIT:
		return
	if ter == Cell.Terrain.DIRT or ter == Cell.Terrain.CRACKED_WALL or ter == Cell.Terrain.MAGMA:
		w.terrain[i] = Cell.Terrain.EMPTY
	if w.structure[i] == Cell.Struct.SUPPORT:
		w.structure[i] = Cell.Struct.NONE
		sim.emit("support_destroyed", {"cell": c})
	var o := w.obj[i]
	if (o == Cell.Obj.ROCK and GameConfig.DYNAMITE_DESTROYS_ROCKS) or Cell.is_item(o):
		w.clear_object(c)
