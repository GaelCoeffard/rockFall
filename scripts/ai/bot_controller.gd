class_name BotController
extends MinerController
## Bot : mêmes commandes qu'un humain (MinerInput), aucune modification directe du monde (CdC §14).
## Lit l'état de la simulation, choisit une cible (cristal, caisse ou extraction) avec une recherche de
## chemin pondérée, puis suit le chemin case par case. Recalcul à intervalle régulier, à l'arrivée ou
## en cas de blocage, jamais à chaque image. Déterministe : son hasard vient de son propre DetRng.
##
## Facile : vise surtout le cristal le plus proche, sécurise tard, ignore les dangers.
## Normal : évalue les dangers (rochers, créatures, dynamite), sécurise régulièrement.
## Difficile : optimise valeur / distance, anticipe les éboulements, sécurise selon le temps restant.

enum Level { EASY, NORMAL, HARD }
const LEVEL_NAMES := ["Facile", "Normal", "Difficile"]   ## traduits à l'affichage (Lang.t, Lang.player)

## Paramètres par niveau. under : coût d'une case sous un objet ; falling : colonnes de chute interdites ;
## creature : coût près d'une créature ; secure : butin à partir duquel on va sécuriser ; replan : ticks ;
## eager : choisit une nouvelle cible dès l'arrivée (le bot Facile attend le prochain recalcul) ;
## hesitate : chance (sur 100) de marquer une pause à chaque tick, comme un débutant.
const LEVELS := [
	{"dig": 0, "under": 0, "falling": false, "creature": 0, "charges": false, "secure": 30, "replan": 30, "value_weight": 1, "safety": false, "time_aware": false, "eager": false, "hesitate": 25},
	{"dig": 1, "under": 6, "falling": true, "creature": 30, "charges": true, "secure": 18, "replan": 15, "value_weight": 3, "safety": true, "time_aware": false, "eager": true, "hesitate": 0},
	{"dig": 1, "under": 6, "falling": true, "creature": 60, "charges": true, "secure": 25, "replan": 8, "value_weight": 6, "safety": true, "time_aware": true, "eager": true, "hesitate": 0},
]

var level: int = Level.NORMAL
var params: Dictionary
var rng: DetRng
var path: Array[Vector2i] = []
var goal := Vector2i(-1, -1)
var _next_replan := 0
var _last_cell := Vector2i(-1, -1)
var _still_ticks := 0
var _pf := Pathfinder.new()
var _costs := PackedInt32Array()


func _init(p_level: int = Level.NORMAL, seed_value: int = 1) -> void:
	level = clampi(p_level, 0, LEVELS.size() - 1)
	params = LEVELS[level]
	rng = DetRng.new(seed_value)


func get_input(sim: GameSimulation, m: Miner) -> MinerInput:
	if not m.alive or sim.finished:
		path.clear()
		_next_replan = 0
		return MinerInput.new()
	if m.cell != _last_cell:
		_last_cell = m.cell
		_still_ticks = 0
	else:
		_still_ticks += 1
	while not path.is_empty() and path[0] == m.cell:
		path.pop_front()
	var stuck := _still_ticks > sim.move_ticks * 2 + 2 and not path.is_empty()
	if (path.is_empty() and params.eager) or sim.tick >= _next_replan or stuck:
		_replan(sim, m)
	# Réflexe de survie (Normal, Difficile) : un objet tombe ou va tomber sur moi -> s'écarter.
	if params.safety:
		var flee := _flee_dir(sim, m)
		if flee != Cell.Dir.NONE:
			path.clear()
			_next_replan = sim.tick + 2
			return MinerInput.new(flee)
	var special := _special_action(sim, m)
	if path.is_empty():
		return MinerInput.new(Cell.Dir.NONE, special)
	if int(params.hesitate) > 0 and rng.range_int(100) < int(params.hesitate):
		return MinerInput.new()
	var next := path[0]
	if params.safety and _threatened(sim, next):
		return MinerInput.new(Cell.Dir.NONE, special)   # on attend que le rocher soit passé
	return MinerInput.new(_dir_to(m.cell, next), special)


## Gadget spécial (phase 8, bots Normal et Difficile) : bouclier face à un danger, aimant près de cristaux,
## téléporteur pour sécuriser un gros butin loin d'une extraction, foreuse quand le bot est bloqué.
func _special_action(sim: GameSimulation, m: Miner) -> int:
	if m.special == Cell.Gadget.NONE or not params.safety:
		return MinerInput.Action.NONE
	var use := false
	match m.special:
		Cell.Gadget.SHIELD:
			use = m.invulnerable == 0 and (_threatened(sim, m.cell) or sim.creatures.any(func(cr: Creature) -> bool:
				return cr.kind != Cell.Creature.MOLE and absi(cr.cell.x - m.cell.x) + absi(cr.cell.y - m.cell.y) <= 2))
		Cell.Gadget.MAGNET:
			var value := 0
			var r := GameConfig.MAGNET_RADIUS
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					value += Cell.crystal_value(sim.world.obj_at(m.cell + Vector2i(dx, dy)))
			use = value >= 6
		Cell.Gadget.TELEPORT:
			use = m.carried >= int(params.secure) and sim.world.terrain.has(Cell.Terrain.EXTRACTION) \
					and sim.world.terrain_at(m.cell) != Cell.Terrain.EXTRACTION and goal != Vector2i(-1, -1) \
					and absi(goal.x - m.cell.x) + absi(goal.y - m.cell.y) > 8
		Cell.Gadget.DRILL:
			use = _still_ticks > sim.move_ticks * 4
	return MinerInput.Action.SPECIAL if use else MinerInput.Action.NONE


# --- Choix de la cible ------------------------------------------------------------

func _replan(sim: GameSimulation, m: Miner) -> void:
	_next_replan = sim.tick + int(params.replan) + (m.slot * 3) % int(params.replan)
	_build_costs(sim, m)
	_pf.run(_costs, sim.world.width, m.cell)
	var w := sim.world
	var best_score := -1
	var best := Vector2i(-1, -1)
	var remaining := sim.mode.remaining_ticks(sim)
	# Extraction la plus proche (pour sécuriser et pour mesurer l'urgence).
	var ext := Vector2i(-1, -1)
	var ext_dist := Pathfinder.INF
	for i in w.terrain.size():
		if w.terrain[i] == Cell.Terrain.EXTRACTION:
			var c := w.cell_of(i)
			if _pf.reachable(c) and _pf.distance(c) < ext_dist:
				ext_dist = _pf.distance(c)
				ext = c
	var must_secure := false
	if m.carried > 0 and ext.x >= 0:
		if m.carried >= int(params.secure):
			must_secure = true
		var travel := ext_dist * sim.move_ticks
		if params.time_aware and remaining >= 0 and remaining < travel + 10 * GameConfig.TICK_RATE:
			must_secure = true
		elif remaining >= 0 and remaining < 30 * GameConfig.TICK_RATE:
			must_secure = true
	if must_secure:
		_set_goal(ext)
		return
	# Aventure : la sortie est ouverte, on y va.
	if sim.exit_open:
		var best_exit := Vector2i(-1, -1)
		for i in w.terrain.size():
			if w.terrain[i] == Cell.Terrain.EXIT:
				var c := w.cell_of(i)
				if _pf.reachable(c) and (best_exit.x < 0 or _pf.distance(c) < _pf.distance(best_exit)):
					best_exit = c
		if best_exit.x >= 0:
			_set_goal(best_exit)
			return
	for i in w.obj.size():
		var o := w.obj[i]
		if not (Cell.is_crystal(o) or Cell.is_item(o)):
			continue
		var c := w.cell_of(i)
		if not _pf.reachable(c) or w.state[i] == Cell.State.FALLING:
			continue
		var value := Cell.crystal_value(o) if Cell.is_crystal(o) else (4 if o == Cell.Obj.GADGET_ITEM or Cell.fixed_gadget(o) != Cell.Gadget.NONE else 2)
		var d := _pf.distance(c)
		@warning_ignore("integer_division")
		var score := (100 + value * 100 * int(params.value_weight)) * 100 / (d + 4)
		if score > best_score:
			best_score = score
			best = c
	# Sécuriser un butin moyen si l'extraction est plus intéressante que le prochain cristal.
	if ext.x >= 0 and m.carried > 0:
		@warning_ignore("integer_division")
		var ext_score := (m.carried * 100 * int(params.value_weight)) * 100 / (ext_dist + 4)
		if ext_score > best_score * 2:
			best = ext
	if best.x < 0:
		best = _wander_target(sim, m)
	_set_goal(best)


func _set_goal(c: Vector2i) -> void:
	goal = c
	path = _pf.path_to(c) if c.x >= 0 else ([] as Array[Vector2i])


## Rien à prendre : creuser vers une case au hasard, assez loin.
func _wander_target(sim: GameSimulation, m: Miner) -> Vector2i:
	for attempt in 20:
		var c := Vector2i(1 + rng.range_int(sim.world.width - 2), 1 + rng.range_int(sim.world.height - 2))
		if _pf.reachable(c) and c.distance_squared_to(m.cell) > 25:
			return c
	return Vector2i(-1, -1)


# --- Coûts --------------------------------------------------------------------------

func _build_costs(sim: GameSimulation, m: Miner) -> void:
	var w := sim.world
	var n := w.width * w.height
	_costs.resize(n)
	for i in n:
		var ter := w.terrain[i]
		var o := w.obj[i]
		if Cell.is_hard_wall(ter) or ter == Cell.Terrain.CRACKED_WALL or ter == Cell.Terrain.MAGMA or o == Cell.Obj.ROCK \
				or (ter == Cell.Terrain.EXIT and not sim.exit_open):
			_costs[i] = -1
			continue
		var cost := 1
		if ter == Cell.Terrain.DIRT:
			cost += int(params.dig)
		if int(params.under) > 0 and i >= w.width:
			var above := w.obj[i - w.width]
			if above == Cell.Obj.ROCK or Cell.is_crystal(above):
				cost += int(params.under)
		_costs[i] = cost
	# Créatures : leur case est interdite, les cases voisines coûtent cher.
	for cr in sim.creatures:
		_costs[w.idx(cr.cell)] = -1
		if int(params.creature) > 0:
			for d in range(1, 5):
				var c := cr.cell + Cell.DIR_VECTORS[d]
				if w.in_bounds(c) and _costs[w.idx(c)] >= 0:
					_costs[w.idx(c)] += int(params.creature)
	# Magma : ses voisines coûtent cher (il peut s'y étendre à tout moment).
	if int(params.creature) > 0:
		for i in n:
			if w.terrain[i] == Cell.Terrain.MAGMA:
				var c := w.cell_of(i)
				for d in range(1, 5):
					var nb := c + Cell.DIR_VECTORS[d]
					if w.in_bounds(nb) and _costs[w.idx(nb)] > 0:
						_costs[w.idx(nb)] += int(params.creature)
	# Dynamite : zone d'explosion interdite.
	if params.charges:
		for ch in sim.charges:
			for dy in range(-sim.dynamite_radius, sim.dynamite_radius + 1):
				for dx in range(-sim.dynamite_radius, sim.dynamite_radius + 1):
					var c := ch.cell + Vector2i(dx, dy)
					if w.in_bounds(c):
						_costs[w.idx(c)] = -1
	# Colonnes sous un objet qui tombe ou va tomber : interdites.
	if params.falling:
		for i in n:
			var st := w.state[i]
			if w.obj[i] != Cell.Obj.NONE and (st == Cell.State.FALLING or st == Cell.State.PENDING_FALL):
				var c := w.cell_of(i) + Vector2i.DOWN
				while w.is_open_for_object(c):
					_costs[w.idx(c)] = -1
					c += Vector2i.DOWN
	_costs[w.idx(m.cell)] = 0


# --- Sécurité -------------------------------------------------------------------------

## Une case est menacée si un objet en chute (ou sur le point de tomber) se trouve juste au-dessus,
## dans la même colonne, sans obstacle entre les deux.
func _threatened(sim: GameSimulation, c: Vector2i) -> bool:
	var w := sim.world
	var above := c + Vector2i.UP
	for k in 4:
		if not w.in_bounds(above):
			return false
		var o := w.obj_at(above)
		if o != Cell.Obj.NONE:
			var st := w.state_at(above)
			return Cell.falls(o) and (st == Cell.State.FALLING or st == Cell.State.PENDING_FALL)
		if w.terrain_at(above) != Cell.Terrain.EMPTY or w.structure_at(above) != Cell.Struct.NONE:
			return false
		above += Vector2i.UP
	return false


func _flee_dir(sim: GameSimulation, m: Miner) -> int:
	if not _threatened(sim, m.cell) or m.invulnerable > 0:
		return Cell.Dir.NONE
	var w := sim.world
	for d in [Cell.Dir.LEFT, Cell.Dir.RIGHT] if rng.range_int(2) == 0 else [Cell.Dir.RIGHT, Cell.Dir.LEFT]:
		var c: Vector2i = m.cell + Cell.DIR_VECTORS[d]
		var ter := w.terrain_at(c)
		if (ter == Cell.Terrain.EMPTY or ter == Cell.Terrain.DIRT or ter == Cell.Terrain.EXTRACTION) \
				and w.obj_at(c) != Cell.Obj.ROCK and sim.creature_at(c) == null and not _threatened(sim, c):
			return d
	return Cell.Dir.DOWN if not Cell.is_hard_wall(w.terrain_at(m.cell + Vector2i.DOWN)) and w.obj_at(m.cell + Vector2i.DOWN) != Cell.Obj.ROCK else Cell.Dir.NONE


static func _dir_to(from: Vector2i, to: Vector2i) -> int:
	var d := to - from
	if d.x > 0:
		return Cell.Dir.RIGHT
	if d.x < 0:
		return Cell.Dir.LEFT
	if d.y > 0:
		return Cell.Dir.DOWN
	return Cell.Dir.UP if d.y < 0 else Cell.Dir.NONE


## Textes des constantes, pour l'outil d'extraction (tools/i18n_extract.gd).
static func _i18n() -> void:
	Lang.mark("Facile")
	Lang.mark("Normal")
	Lang.mark("Difficile")
