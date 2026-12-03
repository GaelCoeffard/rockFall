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
var _early_events: Array[Dictionary] = []   ## émis entre deux ticks (départ d'un joueur), publiés au tick suivant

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
var magma_check_ticks: int = GameConfig.MAGMA_CHECK_TICKS
var magma_grow_percent: int = GameConfig.MAGMA_GROW_PERCENT
var magma_fast_ticks: int = GameConfig.MAGMA_FAST_TICKS
var magma_fast_percent: int = GameConfig.MAGMA_FAST_PERCENT
var magma_max_cells: int = GameConfig.MAGMA_MAX_CELLS
var hunter_move_ticks: int = GameConfig.HUNTER_MOVE_TICKS
var mole_move_ticks: int = GameConfig.MOLE_MOVE_TICKS
var magic_wall_ticks: int = GameConfig.MAGIC_WALL_TICKS
# Mode de jeu (phase 8) : voir GameMode.create. quota : butin visé (Course, Expédition, Aventure ; 0 = valeur
# par défaut du mode) ; lives : vies par mineur (0 = illimitées) ; bonus : butin des 3 étoiles (Aventure).
var mode_id := "rush"
var quota: int = 0
var lives: int = 0
var bonus: int = 0
var exit_open := false      ## Aventure : la sortie s'est ouverte (quota atteint)
## Murs magiques (tous ensemble) : 0 = en sommeil, > 0 = actifs jusqu'à ce tick, -1 = éteints (murs standard).
var magic_wall_end := 0


## players : [{id, name}], dans l'ordre des places P1..P4 ; il faut un départ par joueur.
## options : surcharge des réglages ci-dessus ({"fall_grace_ticks": 2, "mode_id": "survival", ...}).
## p_mode : règles du mode ; sinon celui de mode_id (Ruée vers les cristaux par défaut).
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
	mode = p_mode if p_mode != null else GameMode.create(mode_id)
	mode.setup(self)


## Avance d'un tick. inputs : {id du mineur: MinerInput} ; un mineur absent ne fait rien.
func step(inputs: Dictionary) -> void:
	events.clear()
	events.append_array(_early_events)
	_early_events.clear()
	if finished:
		return
	tick += 1
	MovementSystem.step(self, inputs)
	GadgetSystem.step(self)
	GravitySystem.step(self)
	CreatureSystem.step(self)
	MagmaSystem.step(self)
	MagicWallSystem.step(self)
	SpawnSystem.step(self)
	mode.step(self)


## Un joueur quitte la partie (en ligne) : son butin retombe, il disparaît et ne réapparaît plus.
## Appelé au même tick sur le serveur et sur chaque téléphone (voir NetFrame), avant step().
func leave(id: int) -> void:
	var m := miner(id)
	if m == null or m.left:
		return
	m.left = true
	var lost := m.carried
	var before := events.size()
	if m.alive:
		m.alive = false
		LootSystem.drop(self, m, m.cell)
	_early_events.append_array(events.slice(before))
	events.resize(before)
	_early_events.append({"type": "leave", "miner": m.id, "cell": m.cell, "lost": lost})


# --- Instantanés (resynchronisation en ligne) --------------------------------------

## État complet de la partie (sans le niveau d'origine ni les réglages, identiques partout).
func export_state() -> Dictionary:
	var d := {
		"tick": tick, "finished": finished, "rng": rng.state, "exit_open": exit_open,
		"magic_wall_end": magic_wall_end,
		# Copies : les tableaux « Packed » sont partagés entre variables, pas recopiés à l'affectation.
		"terrain": world.terrain.duplicate(), "obj": world.obj.duplicate(), "state": world.state.duplicate(),
		"timer": world.timer.duplicate(), "structure": world.structure.duplicate(),
		"moved_tick": world.moved_tick.duplicate(),
		"miners": miners.map(func(o: Miner) -> Dictionary: return _props(o, Miner.SAVED)),
		"creatures": creatures.map(func(o: Creature) -> Dictionary: return _props(o, Creature.SAVED)),
		"charges": charges.map(func(o: Charge) -> Dictionary: return _props(o, Charge.SAVED)),
	}
	return d


## Remplace l'état par un instantané du serveur (les objets Miner sont gardés : le rendu les suit).
func import_state(d: Dictionary) -> void:
	tick = int(d.tick)
	finished = bool(d.finished)
	rng.state = int(d.rng)
	exit_open = bool(d.get("exit_open", false))
	magic_wall_end = int(d.get("magic_wall_end", 0))
	world.terrain = d.terrain
	world.obj = d.obj
	world.state = d.state
	world.timer = d.timer
	world.structure = d.structure
	world.moved_tick = d.moved_tick
	var ms: Array = d.miners
	for i in mini(ms.size(), miners.size()):
		_apply(miners[i], ms[i])
	creatures.clear()
	for c: Dictionary in d.creatures:
		var cr := Creature.new(int(c.kind), c.cell)
		_apply(cr, c)
		creatures.append(cr)
	charges.clear()
	for c: Dictionary in d.charges:
		var ch := Charge.new(c.cell, int(c.timer), int(c.owner), int(c.placed_tick))
		charges.append(ch)
	events.clear()


static func _props(o: Object, keys: Array) -> Dictionary:
	var d := {}
	for k: String in keys:
		d[k] = o.get(k)
	return d


static func _apply(o: Object, d: Dictionary) -> void:
	for k: String in d:
		o.set(k, d[k])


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


## Les murs magiques laissent passer les objets (en sommeil ou actifs, pas une fois éteints).
func magic_wall_open() -> bool:
	return magic_wall_end >= 0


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
	head.put_32(int(exit_open))
	head.put_32(magic_wall_end)
	ctx.update(head.data_array)
	ctx.update(world.encode_state())
	for m in miners:
		ctx.update(m.encode_state())
	for cr in creatures:
		ctx.update(cr.encode_state())
	for ch in charges:
		ctx.update(ch.encode_state())
	return ctx.finish().hex_encode()
