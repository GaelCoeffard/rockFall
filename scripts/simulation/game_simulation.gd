class_name GameSimulation
extends RefCounted
## Simulation complète d'une partie, sans nœud ni affichage (même rôle que MatchSim dans VoltRiders).
## Ne dépend que des commandes reçues à chaque tick : même état + mêmes commandes = même partie,
## sur le téléphone comme sur le serveur. Voir docs/ARCHITECTURE.md pour l'ordre d'un tick.

var world: GridWorld
var miners: Array[Miner] = []
var creatures: Array[Creature] = []
var charges: Array[Charge] = []
var mode: GameMode
var tick: int = 0
var finished := false
var rng: DetRng
## Événements du dernier tick, lus par le rendu, l'audio et les statistiques.
## Chaque événement est un Dictionary avec au moins "type".
var events: Array[Dictionary] = []

# Réglages de la partie (valeurs de GameConfig par défaut, modifiables par les tests et les modes).
var move_ticks: int = GameConfig.MOVE_TICKS
var fall_ticks: int = GameConfig.FALL_TICKS
var fall_grace_ticks: int = GameConfig.FALL_GRACE_TICKS
var respawn_ticks: int = GameConfig.RESPAWN_TICKS
var invulnerable_ticks: int = GameConfig.INVULNERABLE_TICKS
var creature_move_ticks: int = GameConfig.CREATURE_MOVE_TICKS
var dynamite_fuse_ticks: int = GameConfig.DYNAMITE_FUSE_TICKS
var dynamite_radius: int = GameConfig.DYNAMITE_RADIUS
var start_supports: int = GameConfig.START_SUPPORTS
var start_dynamite: int = GameConfig.START_DYNAMITE
var duration_ticks: int = GameConfig.RUSH_DURATION_TICKS


## players : [{id, name}], dans l'ordre des places P1..P4 ; il faut un départ par joueur.
## options : surcharge des réglages ci-dessus ({"fall_grace_ticks": 2, ...}).
## p_mode : règles du mode ; Ruée vers les cristaux par défaut.
func _init(p_world: GridWorld, players: Array, seed_value: int = 1, options: Dictionary = {}, p_mode: GameMode = null) -> void:
	world = p_world
	rng = DetRng.new(seed_value)
	for key: String in options:
		set(key, options[key])
	for i in players.size():
		var p: Dictionary = players[i]
		var spawn := world.spawns[i] if i < world.spawns.size() else Vector2i(1, 1)
		var m := Miner.new(int(p.get("id", i + 1)), i, str(p.get("name", "P%d" % (i + 1))), spawn)
		m.supports = start_supports
		m.dynamite = start_dynamite
		miners.append(m)
	for start in world.creature_starts:
		creatures.append(Creature.new(start[0], start[1]))
	mode = p_mode if p_mode != null else CrystalRushMode.new()


## Avance d'un tick. inputs : {id du mineur: MinerInput} ; un mineur absent ne fait rien.
func step(inputs: Dictionary) -> void:
	events.clear()
	if finished:
		return
	tick += 1
	MovementSystem.step(self, inputs)
	GadgetSystem.step(self)
	GravitySystem.step(self)
	CreatureSystem.step(self)
	SpawnSystem.step(self)
	mode.step(self)


func miner(id: int) -> Miner:
	for m in miners:
		if m.id == id:
			return m
	return null


## Mineur vivant sur la case c (le premier dans l'ordre des places si plusieurs se croisent).
func miner_at(c: Vector2i) -> Miner:
	for m in miners:
		if m.alive and m.cell == c:
			return m
	return null


func creature_at(c: Vector2i) -> Creature:
	for cr in creatures:
		if cr.alive and cr.cell == c:
			return cr
	return null


func charge_at(c: Vector2i) -> Charge:
	for ch in charges:
		if ch.cell == c:
			return ch
	return null


## Case libre pour un objet : vide, sans objet, sans structure, sans mineur ni créature.
func is_free(c: Vector2i) -> bool:
	return world.is_open_for_object(c) and miner_at(c) == null and creature_at(c) == null


## Jusqu'à count cases libres (is_free) autour d'origin, la plus proche d'abord, dans un ordre fixe
## (anneaux de distance croissante, puis haut → bas, gauche → droite). Sert à la redistribution
## du butin et aux cristaux du papillon.
func nearest_free_cells(origin: Vector2i, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var limit := maxi(world.width, world.height)
	for r in limit:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if is_free(c):
					out.append(c)
					if out.size() >= count:
						return out
	return out


func emit(type: String, data: Dictionary = {}) -> void:
	data["type"] = type
	events.append(data)


## Hash de l'état complet : sert aux tests de déterminisme et, en ligne, à détecter un écart.
func state_hash() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var head := StreamPeerBuffer.new()
	head.put_32(tick)
	head.put_32(rng.state)
	head.put_32(int(finished))
	ctx.update(head.data_array)
	ctx.update(world.encode_state())
	for m in miners:
		ctx.update(m.encode_state())
	for cr in creatures:
		ctx.update(cr.encode_state())
	for ch in charges:
		ctx.update(ch.encode_state())
	return ctx.finish().hex_encode()
