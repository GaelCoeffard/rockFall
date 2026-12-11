extends SceneTree
## Vérifications sans affichage (comme tests/sim_check.gd de VoltRiders).
## godot --headless --path . --script res://tests/sim_check.gd
##
## Les scénarios décrivent une petite grille en texte (caractères : docs/LEVEL_FORMAT.md),
## appliquent des commandes et comparent le résultat. Codes de sortie : 0 = OK, 1 = échec.

const U := Cell.Dir.UP
const R := Cell.Dir.RIGHT
const D := Cell.Dir.DOWN
const L := Cell.Dir.LEFT

var _failures := 0
var _checks := 0


func _init() -> void:
	_check_config()
	_check_input_codec()
	_check_rng()
	_check_dig_and_collect()
	_check_walls_block()
	_check_roll_on_walls()
	_check_push()
	_check_fall_after_grace()
	_check_miner_holds_rock()
	_check_falling_rock_kills()
	_check_invulnerable_stops_rock()
	_check_roll()
	_check_column_falls_together()
	_check_crystal_falls_into_miner()
	_check_miners_pass_through()
	_check_rotating_priority()
	_check_extraction()
	_check_respawn_cell()
	_check_speed()
	_check_determinism()
	_check_demo_level()
	# Phase 2
	_check_loot_redistribution()
	_check_value_conservation()
	_check_support_atomic()
	_check_support_pass_under_and_remove()
	_check_interact_dig()
	_check_dynamite()
	_check_dynamite_chain_and_landslide()
	_check_pickups()
	_check_beetle()
	_check_butterfly_crushed()
	_check_beetle_explodes()
	_check_creature_kills()
	_check_game_over_and_ranking()
	# Corrections de Gaël (29/11)
	_check_pushed_rock_falls()
	_check_escape_falling_rock()
	# Phase 3 : bots
	_check_pathfinder()
	_check_bot_determinism()
	_check_bot_levels()
	# Magma
	_check_magma()
	_check_magic_wall()
	# Phase 8 : modes, gadgets spéciaux, créatures
	_check_adventure_exit()
	_check_race_mode()
	_check_survival_mode()
	_check_expedition_mode()
	_check_gadget_crate()
	_check_fixed_gadget_crates()
	_check_shield()
	_check_drill()
	_check_magnet()
	_check_teleport()
	_check_hunter()
	_check_mole()
	_check_phase8_determinism()
	print("RESULT ", "OK" if _failures == 0 else "FAIL (%d)" % _failures, " — %d vérifications" % _checks)
	quit(0 if _failures == 0 else 1)


# --- Outils ---------------------------------------------------------------------

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("ÉCHEC : ", message)


func _sim(rows: Array, players: int = 1, options: Dictionary = {}) -> GameSimulation:
	var world := GridWorld.from_rows(PackedStringArray(rows))
	var list := []
	for i in players:
		list.append({"id": i + 1, "name": "P%d" % (i + 1)})
	var opts := {"fall_grace_ticks": 2, "fall_ticks": 1, "move_ticks": 1, "respawn_ticks": 3, "invulnerable_ticks": 2}
	opts.merge(options, true)
	return GameSimulation.new(world, list, 1, opts)


## Fait avancer de n ticks avec, pour chaque joueur id, une direction maintenue.
func _run(sim: GameSimulation, n: int, dirs: Dictionary = {}) -> void:
	for t in n:
		var inputs := {}
		for id: int in dirs:
			inputs[id] = MinerInput.new(dirs[id])
		sim.step(inputs)


## Un tick avec une action (et éventuellement une direction).
func _act(sim: GameSimulation, id: int, action: int, dir: int = Cell.Dir.NONE) -> void:
	sim.step({id: MinerInput.new(dir, action)})


## Valeur totale en jeu : cristaux posés + butin transporté + score sécurisé.
func _total_value(sim: GameSimulation) -> int:
	var total := 0
	for o in sim.world.obj:
		total += Cell.crystal_value(o) if Cell.is_crystal(o) else 0
	for m in sim.miners:
		total += m.carried + m.secured
	return total


## Un seul pas : une commande pendant un tick puis rien jusqu'à la fin du déplacement.
func _move(sim: GameSimulation, id: int, dir: int) -> void:
	_run(sim, 1, {id: dir})
	_run(sim, sim.move_ticks - 1)


func _obj(sim: GameSimulation, x: int, y: int) -> int:
	return sim.world.obj_at(Vector2i(x, y))


func _has_event(sim: GameSimulation, type: String) -> bool:
	return sim.events.any(func(e: Dictionary) -> bool: return e.type == type)


# --- Vérifications ---------------------------------------------------------------

func _check_config() -> void:
	_expect(GameConfig.TICK_RATE % GameConfig.MOVE_TICKS == 0, "le mineur doit faire un nombre entier de cases par seconde")
	_expect(GameConfig.TICK_RATE / GameConfig.MOVE_TICKS == 5, "vitesse initiale du mineur : 5 cases/s (CdC §6)")
	_expect(GameConfig.RUSH_DURATION_TICKS == 6000, "Ruée : 5 minutes à 20 ticks/s")
	_expect(GameConfig.PLAYER_COLORS.size() == GameConfig.MAX_PLAYERS, "une couleur par joueur")
	_expect(GameConfig.CRYSTAL_VALUES.values() == [1, 3, 5, 10, 25], "valeurs des cristaux (CdC §8)")
	_expect(GameConfig.DEFAULT_PORT == 7780, "port réservé à RockFall sur le VPS")


func _check_input_codec() -> void:
	for dir in 5:
		for action in 5:
			var back := MinerInput.decode(MinerInput.new(dir, action).encode())
			_expect(back.dir == dir and back.action == action, "codage de MinerInput %d/%d" % [dir, action])
	var pressed := MinerInput.new(Cell.Dir.LEFT, MinerInput.Action.SPECIAL)
	pressed.press = true
	var back2 := MinerInput.decode(pressed.encode())
	_expect(back2.press and back2.action == MinerInput.Action.SPECIAL and pressed.encode() < 128,
		"codage : action Gadget avec le bit « nouvel appui », sur un octet")


func _check_rng() -> void:
	var a := DetRng.new(42)
	var b := DetRng.new(42)
	var same := true
	for i in 1000:
		same = same and a.next_u32() == b.next_u32()
	_expect(same, "DetRng : même graine, même suite")
	_expect(DetRng.new(0).next_u32() != 0, "DetRng : la graine 0 ne bloque pas le générateur")


func _check_dig_and_collect() -> void:
	var sim := _sim([
		"#####",
		"#1:e#",
		"#####"])
	_move(sim, 1, R)
	_expect(sim.world.terrain_at(Vector2i(2, 1)) == Cell.Terrain.EMPTY, "creuser : la terre disparaît")
	_expect(sim.miners[0].cell == Vector2i(2, 1), "creuser : le mineur avance dans la terre")
	_move(sim, 1, R)
	_expect(_obj(sim, 3, 1) == Cell.Obj.NONE and sim.miners[0].carried == 3, "collecte d'une émeraude (3)")


func _check_walls_block() -> void:
	var sim := _sim([
		"###",
		"#1%",
		"###"])
	_move(sim, 1, R)
	_move(sim, 1, U)
	_expect(sim.miners[0].cell == Vector2i(1, 1), "murs (normal et fissuré) bloquants")
	_expect(sim.miners[0].facing == U, "le mineur se tourne même bloqué")


## Un objet roule sur un mur (normal ou fissuré) comme sur un rocher, pas sur la terre ni le mur magique.
func _check_roll_on_walls() -> void:
	for ground in ["#", "%"]:
		var sim := _sim(["#####", "#.O.#", "#." + ground + ".#", "#...#", "#..1#", "#####"])
		_run(sim, 10)
		_expect(_obj(sim, 2, 1) == Cell.Obj.NONE and _obj(sim, 1, 4) == Cell.Obj.ROCK,
			"roulement : un rocher sur un mur %s roule à gauche" % ("normal" if ground == "#" else "fissuré"))
	var sim := _sim(["#####", "#Os.#", "##%.#", "#...#", "#1..#", "#####"])
	_run(sim, 10)
	_expect(_obj(sim, 2, 1) == Cell.Obj.NONE and _obj(sim, 3, 4) == Cell.Obj.SAPPHIRE and _obj(sim, 1, 1) == Cell.Obj.ROCK,
		"roulement : un cristal sur un mur roule à droite si la gauche est prise")
	for ground in [":", "M"]:
		sim = _sim(["#####", "#.O.#", "#." + ground + ".#", "#...#", "#1..#", "#####"])
		_run(sim, 10)
		_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "roulement : pas sur %s" % ("la terre" if ground == ":" else "un mur magique"))


func _check_push() -> void:
	var sim := _sim([
		"#######",
		"#1O...#",
		"#######"])
	_move(sim, 1, R)
	_expect(_obj(sim, 3, 1) == Cell.Obj.ROCK and sim.miners[0].cell == Vector2i(2, 1), "poussée horizontale d'un rocher")
	sim = _sim([
		"######",
		"#1OO.#",
		"######"])
	_move(sim, 1, R)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK and sim.miners[0].cell == Vector2i(1, 1), "jamais deux rochers à la fois")
	sim = _sim([
		"#####",
		"#1O:#",
		"#####"])
	_move(sim, 1, R)
	_expect(sim.miners[0].cell == Vector2i(1, 1), "pas de poussée vers de la terre")
	sim = _sim([
		"###",
		"#.#",
		"#O#",
		"#1#",
		"###"])
	_move(sim, 1, U)
	_expect(_obj(sim, 1, 2) == Cell.Obj.ROCK and sim.miners[0].cell == Vector2i(1, 3), "jamais de poussée verticale")
	sim = _sim([
		"#####",
		"#1O2#",
		"#####"], 2)
	_run(sim, 1, {1: R, 2: L})
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "deux mineurs qui poussent face à face : le rocher ne bouge pas")


func _check_fall_after_grace() -> void:
	var sim := _sim([
		"###",
		"#O#",
		"#.#",
		"#.#",
		"#:#",
		"###"], 0, {"fall_grace_ticks": 3, "fall_ticks": 2})
	_run(sim, 2)
	_expect(_obj(sim, 1, 1) == Cell.Obj.ROCK and sim.world.state_at(Vector2i(1, 1)) == Cell.State.PENDING_FALL,
		"le rocher attend le délai de grâce avant de tomber")
	_run(sim, 1)
	_expect(_obj(sim, 1, 2) == Cell.Obj.ROCK, "chute après le délai de grâce (3 ticks)")
	_run(sim, 1)
	_expect(_obj(sim, 1, 2) == Cell.Obj.ROCK, "un rocher en chute descend d'une case tous les fall_ticks")
	_run(sim, 1)
	_expect(_obj(sim, 1, 3) == Cell.Obj.ROCK, "deuxième case de chute")
	_run(sim, 2)
	_expect(_obj(sim, 1, 3) == Cell.Obj.ROCK and sim.world.state_at(Vector2i(1, 3)) == Cell.State.IDLE,
		"le rocher s'arrête sur la terre et redevient immobile")


func _check_miner_holds_rock() -> void:
	var sim := _sim([
		"#####",
		"#.O.#",
		"#.:.#",
		"#.1.#",
		"#####"])
	_move(sim, 1, U)   # creuse sous le rocher : le mineur est maintenant juste dessous
	_run(sim, 10)
	_expect(sim.miners[0].alive and _obj(sim, 2, 1) == Cell.Obj.ROCK, "un rocher immobile au-dessus d'un mineur ne le tue pas")
	_move(sim, 1, L)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "le rocher attend encore le délai de grâce quand le mineur s'écarte")
	_run(sim, 4)
	_expect(_obj(sim, 2, 3) == Cell.Obj.ROCK and sim.miners[0].alive, "puis il tombe dans la galerie vide")


func _check_falling_rock_kills() -> void:
	var sim := _sim([
		"###",
		"#O#",
		"#.#",
		"#.#",
		"#1#",
		"###"])
	_run(sim, 4)
	var died := sim.miners[0].deaths == 1
	_expect(died and not sim.miners[0].alive, "un rocher en chute tue le mineur qu'il atteint")
	_expect(_obj(sim, 1, 4) == Cell.Obj.ROCK, "le rocher prend la place du mineur")
	_run(sim, 3)
	_expect(sim.miners[0].alive and sim.miners[0].invulnerable > 0, "réapparition après le délai, invulnérable")
	_expect(sim.miners[0].cell != Vector2i(1, 4), "réapparition sur une case praticable")


func _check_invulnerable_stops_rock() -> void:
	var sim := _sim([
		"###",
		"#O#",
		"#.#",
		"#1#",
		"###"], 1, {"invulnerable_ticks": 100})
	sim.miners[0].invulnerable = 100
	_run(sim, 6)
	_expect(sim.miners[0].alive and _obj(sim, 1, 2) == Cell.Obj.ROCK, "un mineur invulnérable arrête le rocher")


func _check_roll() -> void:
	var sim := _sim([
		"#####",
		"#.O.#",
		"#.O.#",
		"#:::#",
		"#####"], 0)
	_run(sim, 6)
	_expect(_obj(sim, 1, 2) == Cell.Obj.ROCK and _obj(sim, 2, 1) == Cell.Obj.NONE, "roulement à gauche prioritaire")
	sim = _sim([
		"#####",
		"#:O.#",
		"#:O.#",
		"#:::#",
		"#####"], 0)
	_run(sim, 6)
	_expect(_obj(sim, 3, 2) == Cell.Obj.ROCK, "roulement à droite si la gauche est bloquée")
	sim = _sim([
		"#####",
		"#.O.#",
		"#:O:#",
		"#:::#",
		"#####"], 0)
	_run(sim, 6)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "pas de roulement si la diagonale inférieure est occupée")
	sim = _sim([
		"#####",
		"#.O.#",
		"#:::#",
		"#####"], 0)
	_run(sim, 6)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "pas de roulement sur de la terre")


func _check_column_falls_together() -> void:
	var sim := _sim([
		"###",
		"#O#",
		"#O#",
		"#.#",
		"#.#",
		"#.#",
		"###"], 0, {"fall_grace_ticks": 1})
	var moves := 0
	for t in 12:
		_run(sim, 1)
		for e in sim.events:
			if e.type == "obj_move":
				moves += 1
		var count := 0
		for y in 7:
			count += 1 if _obj(sim, 1, y) == Cell.Obj.ROCK else 0
		_expect(count == 2, "les rochers ne se dupliquent ni ne disparaissent (tick %d)" % sim.tick)
	_expect(_obj(sim, 1, 5) == Cell.Obj.ROCK and _obj(sim, 1, 4) == Cell.Obj.ROCK, "une colonne de rochers tombe et s'empile")
	_expect(moves == 6, "6 déplacements en tout (3 par rocher), jamais deux fois le même au même tick : %d" % moves)


func _check_crystal_falls_into_miner() -> void:
	var sim := _sim([
		"###",
		"#r#",
		"#.#",
		"#:#",
		"###"], 1)
	sim.miners[0].cell = Vector2i(1, 2)
	_run(sim, 5)
	_expect(sim.miners[0].alive and sim.miners[0].carried == 0, "un cristal immobile au-dessus d'un mineur reste en place")
	sim = _sim([
		"###",
		"#r#",
		"#.#",
		"#.#",
		"#.#",
		"###"], 1)
	sim.miners[0].cell = Vector2i(1, 4)
	sim.miners[0].invulnerable = 0
	_run(sim, 5)
	_expect(not sim.miners[0].alive and sim.miners[0].deaths == 1 and sim.miners[0].carried == 0,
		"un cristal qui tombe sur un mineur le tue, comme un rocher")
	_expect(_obj(sim, 1, 4) == Cell.Obj.RUBY, "le cristal prend la place du mineur")


func _check_miners_pass_through() -> void:
	var sim := _sim([
		"#####",
		"#1.2#",
		"#####"], 2)
	_run(sim, 2, {1: R, 2: L})
	_expect(sim.miners[0].cell == Vector2i(3, 1) and sim.miners[1].cell == Vector2i(1, 1),
		"deux mineurs face à face se croisent : jamais de blocage permanent")


func _check_rotating_priority() -> void:
	var winners := {}
	for start_tick in 2:
		var sim := _sim([
			"#####",
			"#1s2#",
			"#####"], 2)
		sim.tick = start_tick
		_run(sim, 1, {1: R, 2: L})
		winners[start_tick] = 1 if sim.miners[0].carried > 0 else 2
		_expect(sim.miners[0].carried + sim.miners[1].carried == 1, "le cristal n'est ramassé qu'une fois")
	_expect(winners[0] != winners[1], "la priorité tourne d'un tick à l'autre")


func _check_extraction() -> void:
	var sim := _sim([
		"######",
		"#1aE.#",
		"######"])
	_move(sim, 1, R)
	_expect(sim.miners[0].carried == 5 and sim.miners[0].secured == 0, "butin transporté avant l'extraction")
	_move(sim, 1, R)
	_expect(sim.miners[0].carried == 0 and sim.miners[0].secured == 5, "butin sécurisé au point d'extraction")
	_move(sim, 1, R)
	_expect(sim.miners[0].cell == Vector2i(4, 1), "le mineur repart explorer après l'extraction")


func _check_respawn_cell() -> void:
	var sim := _sim([
		"#####",
		"#O:.#",
		"#####"])
	var c := SpawnSystem.find_spawn_cell(sim, Vector2i(1, 1))
	_expect(c == Vector2i(3, 1), "départ occupé : réapparition sur la case libre la plus proche (%s)" % c)


func _check_speed() -> void:
	var sim := _sim([
		"############",
		"#1.........#",
		"############"], 1, {"move_ticks": GameConfig.MOVE_TICKS})
	_run(sim, GameConfig.TICK_RATE, {1: R})
	_expect(sim.miners[0].cell.x == 1 + 5, "5 cases par seconde en maintenant la direction (%d)" % (sim.miners[0].cell.x - 1))


func _check_determinism() -> void:
	var level := LevelData.load_json("res://data/levels/demo_01.json")
	var hashes: Array[PackedStringArray] = []
	for run in 2:
		var world := GridWorld.from_rows(level["rows"])
		var players := [{"id": 1}, {"id": 2}, {"id": 3}, {"id": 4}]
		var sim := GameSimulation.new(world, players.slice(0, world.spawns.size()), 7)
		var rng := DetRng.new(1234)
		var list := PackedStringArray()
		for t in 1200:
			var inputs := {}
			for m in sim.miners:
				inputs[m.id] = MinerInput.new(rng.range_int(5))
			sim.step(inputs)
			list.append(sim.state_hash())
		hashes.append(list)
	_expect(hashes[0] == hashes[1], "déterminisme : mêmes commandes, même hash à chaque tick (1 200 ticks)")


func _check_demo_level() -> void:
	var level := LevelData.load_json("res://data/levels/demo_01.json")
	_expect(not level.is_empty(), "la grotte de démonstration se charge")
	if level.is_empty():
		return
	var world := GridWorld.from_rows(level["rows"])
	_expect(world != null and world.spawns.size() >= 1, "la grotte de démonstration a au moins un départ")
	var sim := GameSimulation.new(world, [{"id": 1}], 1)
	var moved := 0
	for t in 200:
		sim.step({})
		for e in sim.events:
			if e.type == "obj_move":
				moved += 1
	_expect(moved == 0, "la grotte de démonstration est stable au départ (%d objets ont bougé)" % moved)
	print("grotte de démonstration : %d × %d, %d départs" % [world.width, world.height, world.spawns.size()])


# --- Phase 2 -----------------------------------------------------------------------

func _check_loot_redistribution() -> void:
	var sim := _sim([
		"#######",
		"#.....#",
		"#.....#",
		"#..1..#",
		"#######"])
	var m := sim.miners[0]
	m.carried = 44   # 25 + 10 + 5 + 3 + 1
	SpawnSystem.kill(sim, m, "test")
	var pieces := 0
	var value := 0
	for o in sim.world.obj:
		if Cell.is_crystal(o):
			pieces += 1
			value += Cell.crystal_value(o)
	_expect(value == 44 and pieces == 5, "mort : le butin retombe en cristaux de même valeur (%d en %d cristaux)" % [value, pieces])
	_expect(m.carried == 0 and m.secured == 0, "mort : le score sécurisé reste acquis, le transporté est perdu")


func _check_value_conservation() -> void:
	var level := LevelData.load_json("res://data/levels/demo_01.json")
	var world := GridWorld.from_rows(level["rows"])
	var players := [{"id": 1}, {"id": 2}, {"id": 3}, {"id": 4}]
	var sim := GameSimulation.new(world, players.slice(0, world.spawns.size()), 3)
	var rng := DetRng.new(99)
	var ok := true
	var start := _total_value(sim)
	var gained := 0   # cristaux créés par les papillons
	var lost := 0
	for t in 3000:
		var inputs := {}
		for m in sim.miners:
			inputs[m.id] = MinerInput.new(rng.range_int(5), rng.range_int(4) if rng.range_int(10) == 0 else 0)
		sim.step(inputs)
		for e in sim.events:
			if e.type == "creature_death" and e.kind == Cell.Creature.BUTTERFLY:
				for o in GameConfig.BUTTERFLY_DROP:
					gained += Cell.crystal_value(o)
			if e.type == "loot_dropped":
				lost += int(e.lost)
		if _total_value(sim) != start + gained - lost:
			ok = false
			printerr("tick %d : valeur %d au lieu de %d" % [sim.tick, _total_value(sim), start + gained - lost])
			break
	_expect(ok, "conservation de la valeur des cristaux pendant 3 000 ticks de jeu aléatoire à 4")


func _check_support_atomic() -> void:
	# Rocher posé sur de la terre ; on remplace cette terre par un support : le rocher ne tombe jamais.
	var sim := _sim([
		"#####",
		"#.O.#",
		"#1:.#",
		"#:..#",
		"#####"])
	sim.miners[0].facing = R
	_act(sim, 1, MinerInput.Action.SUPPORT)
	_expect(sim.world.structure_at(Vector2i(2, 2)) == Cell.Struct.SUPPORT and sim.world.terrain_at(Vector2i(2, 2)) == Cell.Terrain.EMPTY,
		"support : remplace la terre adjacente")
	_expect(sim.miners[0].supports == GameConfig.START_SUPPORTS - 1, "support : retiré de l'inventaire")
	_run(sim, 10)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK and sim.world.state_at(Vector2i(2, 1)) == Cell.State.IDLE,
		"support : remplacement atomique, le rocher ne bouge pas")
	_act(sim, 1, MinerInput.Action.SUPPORT, Cell.Dir.NONE)
	sim.miners[0].facing = U
	_act(sim, 1, MinerInput.Action.SUPPORT)
	_expect(sim.world.structure_at(Vector2i(1, 1)) == Cell.Struct.SUPPORT, "support : posé sur une case vide adjacente")
	sim.miners[0].supports = 5
	sim.miners[0].facing = R
	sim.world.terrain[sim.world.idx(Vector2i(2, 2))] = Cell.Terrain.EMPTY
	sim.world.structure[sim.world.idx(Vector2i(2, 2))] = Cell.Struct.NONE
	sim.world.obj[sim.world.idx(Vector2i(2, 2))] = Cell.Obj.ROCK
	_act(sim, 1, MinerInput.Action.SUPPORT)
	_expect(sim.world.structure_at(Vector2i(2, 2)) == Cell.Struct.NONE and sim.miners[0].supports == 5, "support : interdit sur un rocher")
	sim.miners[0].facing = L
	_act(sim, 1, MinerInput.Action.SUPPORT)
	_expect(sim.miners[0].supports == 5, "support : interdit sur un mur")


func _check_support_pass_under_and_remove() -> void:
	var sim := _sim([
		"######",
		"#.O..#",
		"#1H..#",
		"#::::#",
		"######"], 2)
	sim.miners[1].cell = Vector2i(4, 2)
	_move(sim, 1, R)
	_expect(sim.miners[0].cell == Vector2i(2, 2), "support : le mineur passe dessous")
	_move(sim, 1, R)
	_run(sim, 5)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "support : retient le rocher")
	# Un autre joueur retire le support : le rocher tombe après le délai de grâce.
	sim.miners[1].cell = Vector2i(3, 2)
	sim.miners[1].facing = L
	var before := sim.miners[1].supports
	_act(sim, 2, MinerInput.Action.INTERACT)
	_expect(sim.world.structure_at(Vector2i(2, 2)) == Cell.Struct.NONE and sim.miners[1].supports == before + 1,
		"support : tout joueur peut le retirer et le récupérer")
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK, "support retiré : délai de grâce avant la chute")
	_run(sim, 4)
	_expect(_obj(sim, 2, 2) == Cell.Obj.ROCK, "support retiré : le rocher tombe ensuite")


func _check_interact_dig() -> void:
	var sim := _sim([
		"#####",
		"#1::#",
		"#####"])
	sim.miners[0].facing = R
	_act(sim, 1, MinerInput.Action.INTERACT)
	_expect(sim.world.terrain_at(Vector2i(2, 1)) == Cell.Terrain.EMPTY and sim.miners[0].cell == Vector2i(1, 1),
		"interaction : creuse la case regardée sans avancer")
	sim = _sim([
		"#####",
		"#1e:#",
		"#####"])
	sim.miners[0].facing = R
	_act(sim, 1, MinerInput.Action.INTERACT)
	_expect(_obj(sim, 2, 1) == Cell.Obj.NONE and sim.miners[0].carried == 3 and sim.miners[0].cell == Vector2i(1, 1),
		"interaction : ramasse le cristal regardé sans avancer")


func _check_dynamite() -> void:
	var sim := _sim([
		"#########",
		"#:::%:::#",
		"#:O.1H.e#",
		"#:::E:::#",
		"#########"], 2, {"dynamite_fuse_ticks": 3})
	sim.miners[1].cell = Vector2i(5, 2)
	sim.miners[1].invulnerable = 0
	sim.world.obj[sim.world.idx(Vector2i(3, 1))] = Cell.Obj.SAPPHIRE
	_act(sim, 1, MinerInput.Action.DYNAMITE)
	_expect(sim.charges.size() == 1 and sim.miners[0].dynamite == GameConfig.START_DYNAMITE - 1, "dynamite : charge posée sur la case du mineur")
	_run(sim, 2)
	_expect(sim.charges.is_empty() and _has_event(sim, "explosion"), "dynamite : explosion après la mèche")
	var w := sim.world
	_expect(w.terrain_at(Vector2i(4, 1)) == Cell.Terrain.EMPTY, "dynamite : détruit le mur fissuré")
	_expect(w.terrain_at(Vector2i(5, 1)) == Cell.Terrain.EMPTY and w.terrain_at(Vector2i(3, 3)) == Cell.Terrain.EMPTY, "dynamite : détruit la terre")
	_expect(w.terrain_at(Vector2i(4, 3)) == Cell.Terrain.EXTRACTION, "dynamite : n'affecte pas les extractions")
	_expect(w.structure_at(Vector2i(5, 2)) == Cell.Struct.NONE, "dynamite : détruit les supports")
	_expect(not sim.miners[0].alive and not sim.miners[1].alive, "dynamite : élimine les joueurs de la zone, poseur compris")
	_expect(w.terrain_at(Vector2i(2, 1)) == Cell.Terrain.DIRT and _obj(sim, 2, 2) == Cell.Obj.ROCK, "dynamite : zone 3 × 3 seulement")
	var sapphires := 0
	for o in w.obj:
		sapphires += 1 if o == Cell.Obj.SAPPHIRE else 0
	_expect(sapphires == 1, "dynamite : les cristaux résistent")


func _check_dynamite_chain_and_landslide() -> void:
	var sim := _sim([
		"#########",
		"#.......#",
		"#.O.....#",
		"#.:.....#",
		"#.......#",
		"#########"], 0)
	sim.charges.append(Charge.new(Vector2i(2, 4), 3, 1, 0))
	sim.charges.append(Charge.new(Vector2i(3, 4), 100, 1, 0))   # dans la zone de la première
	sim.charges.append(Charge.new(Vector2i(6, 4), 100, 1, 0))   # hors zone
	var exploded := 0
	for t in 3:
		_run(sim, 1)
		for e in sim.events:
			exploded += 1 if e.type == "explosion" else 0
	_expect(exploded == 2 and sim.charges.size() == 1 and sim.charges[0].cell == Vector2i(6, 4),
		"réaction en chaîne : la charge voisine explose aussitôt, pas la lointaine")
	_expect(sim.world.terrain_at(Vector2i(2, 3)) == Cell.Terrain.EMPTY, "l'explosion détruit la terre sous le rocher")
	_run(sim, 10)
	_expect(_obj(sim, 2, 4) == Cell.Obj.ROCK and _obj(sim, 2, 2) == Cell.Obj.NONE, "éboulement secondaire : le rocher libéré tombe")


func _check_pickups() -> void:
	var sim := _sim([
		"######",
		"#1SD.#",
		"######"])
	var s0 := sim.miners[0].supports
	var d0 := sim.miners[0].dynamite
	_move(sim, 1, R)
	_move(sim, 1, R)
	_expect(sim.miners[0].supports == s0 + GameConfig.SUPPORT_PICKUP_AMOUNT and sim.miners[0].dynamite == d0 + GameConfig.DYNAMITE_PICKUP_AMOUNT,
		"gadgets ramassés dans la grotte")


func _check_beetle() -> void:
	var sim := _sim([
		"######",
		"#b...#",
		"#.##.#",
		"#....#",
		"######"], 0, {"creature_move_ticks": 1})
	var path: Array[Vector2i] = []
	for t in 12:
		_run(sim, 1)
		path.append(sim.creatures[0].cell)
	_expect(path[0] == Vector2i(1, 2) and path[1] == Vector2i(1, 3) and path[2] == Vector2i(2, 3),
		"scarabée : longe la paroi (mur à gauche) : %s" % [path.slice(0, 3)])
	_expect(path.has(Vector2i(4, 1)) and path.has(Vector2i(4, 3)) and path[11] == path[11 - 10], "scarabée : fait le tour du pilier (boucle de 10 cases)")
	var sim2 := _sim([
		"######",
		"#b...#",
		"#.##.#",
		"#....#",
		"######"], 0, {"creature_move_ticks": 1})
	var same := true
	for t in 12:
		_run(sim2, 1)
		same = same and sim2.creatures[0].cell == path[t]
	_expect(same, "scarabée : trajet prévisible (identique d'une partie à l'autre)")


func _check_butterfly_crushed() -> void:
	var sim := _sim([
		"#######",
		"#..O..#",
		"#.....#",
		"#..f..#",
		"#:::::#",
		"#######"], 0, {"creature_move_ticks": 1000})
	sim.creatures[0].cooldown = 1000
	_run(sim, 8)
	_expect(sim.creatures.is_empty(), "papillon : écrasé par un rocher")
	var value := 0
	var count := 0
	for o in sim.world.obj:
		if Cell.is_crystal(o):
			value += Cell.crystal_value(o)
			count += 1
	var expected := 0
	for o in GameConfig.BUTTERFLY_DROP:
		expected += Cell.crystal_value(o)
	_expect(count == GameConfig.BUTTERFLY_DROP.size() and value == expected, "papillon : se transforme en cristaux (%d, valeur %d)" % [count, value])
	_expect(_obj(sim, 3, 3) == Cell.Obj.ROCK, "papillon : le rocher prend sa case")


## Niveaux originaux : un scarabée détruit explose en 3 × 3 exactement comme une dynamite : murs fissurés
## détruits, murs normaux, murs magiques et extractions intacts, mineurs de la zone tués, charges déclenchées.
func _check_beetle_explodes() -> void:
	var sim := _sim([
		"#######",
		"#..O..#",
		"#.....#",
		"#..b..#",
		"#M%#%E#",
		"#######"], 0, {"creature_move_ticks": 1000})
	sim.creatures[0].cooldown = 1000
	var events: Array[Dictionary] = []
	for t in 8:
		_run(sim, 1)
		events.append_array(sim.events)
	var w := sim.world
	var blasts := events.filter(func(e: Dictionary) -> bool: return e.type == "explosion")
	_expect(sim.creatures.is_empty() and blasts.size() == 1 and blasts[0].cell == Vector2i(3, 3)
		and blasts[0].source == "creature", "scarabée écrasé : explose (%d explosion(s))" % blasts.size())
	_expect(w.terrain_at(Vector2i(2, 4)) == Cell.Terrain.EMPTY and w.terrain_at(Vector2i(4, 4)) == Cell.Terrain.EMPTY,
		"scarabée : l'explosion détruit les murs fissurés")
	_expect(w.terrain_at(Vector2i(3, 4)) == Cell.Terrain.WALL, "scarabée : les murs normaux résistent")
	_expect(w.terrain_at(Vector2i(1, 4)) == Cell.Terrain.MAGIC_WALL and w.terrain_at(Vector2i(5, 4)) == Cell.Terrain.EXTRACTION,
		"scarabée : zone 3 × 3 seulement")
	_expect(_obj(sim, 3, 3) == Cell.Obj.NONE, "scarabée : le rocher qui l'écrase est détruit")
	# Mineur et dynamite dans la zone.
	sim = _sim([
		"######",
		"#b%:1#",
		"#O.:.#",
		"######"], 1, {"creature_move_ticks": 1000})
	sim.creatures[0].cooldown = 1000
	sim.miners[0].cell = Vector2i(2, 2)
	sim.miners[0].invulnerable = 0
	sim.charges.append(Charge.new(Vector2i(2, 1), 100, 1, 0))
	CreatureSystem.destroy(sim, sim.creatures[0], "crushed")
	w = sim.world
	_expect(w.terrain_at(Vector2i(2, 1)) == Cell.Terrain.EMPTY and _obj(sim, 1, 2) == Cell.Obj.NONE,
		"scarabée : mur fissuré et rocher détruits")
	_expect(not sim.miners[0].alive, "scarabée : l'explosion tue le mineur de la zone")
	_expect(sim.charges.is_empty() and w.terrain_at(Vector2i(3, 2)) == Cell.Terrain.EMPTY,
		"scarabée : déclenche la dynamite de la zone (réaction en chaîne)")
	# Dynamite → scarabée → scarabée : la chaîne passe par les scarabées.
	sim = _sim([
		"########",
		"#..bb%%#",
		"########"], 0, {"creature_move_ticks": 1000})
	for cr in sim.creatures:
		cr.cooldown = 1000
	sim.charges.append(Charge.new(Vector2i(2, 1), 1, 1, 0))
	_run(sim, 1)
	var n := sim.events.filter(func(e: Dictionary) -> bool: return e.type == "explosion").size()
	_expect(n == 3 and sim.creatures.is_empty(), "réaction en chaîne dynamite → scarabée → scarabée (%d)" % n)
	_expect(sim.world.terrain_at(Vector2i(5, 1)) == Cell.Terrain.EMPTY and sim.world.terrain_at(Vector2i(6, 1)) == Cell.Terrain.CRACKED_WALL,
		"chaîne : mur fissuré détruit par le second scarabée, pas au-delà")


func _check_creature_kills() -> void:
	var sim := _sim([
		"#######",
		"#1..b.#",
		"#######"], 1, {"creature_move_ticks": 1})
	sim.miners[0].invulnerable = 0
	_run(sim, 3)
	_expect(not sim.miners[0].alive and sim.miners[0].deaths == 1, "scarabée : tue au contact")
	sim = _sim([
		"######",
		"#1.f.#",
		"######"], 1, {"creature_move_ticks": 1000})
	sim.creatures[0].cooldown = 1000
	_move(sim, 1, R)
	_move(sim, 1, R)
	_expect(not sim.miners[0].alive, "entrer sur la case d'une créature tue le mineur")


func _check_game_over_and_ranking() -> void:
	var sim := _sim([
		"#######",
		"#1E.E2#",
		"#######"], 2, {"duration_ticks": 50})
	sim.miners[0].carried = 10
	sim.miners[1].carried = 10
	_run(sim, 1, {2: L})          # P2 sécurise 10 au tick 1
	_run(sim, 4, {1: R})          # P1 sécurise 10 plus tard
	sim.miners[0].carried = 30    # le butin transporté ne compte pas
	_expect(sim.miners[0].secured == 10 and sim.miners[1].secured == 10, "égalité de score sécurisé")
	_run(sim, 60)
	_expect(sim.finished, "fin de partie à la fin du chronomètre")
	var ranking := sim.mode.ranking(sim)
	_expect(ranking[0].id == 2, "égalité : gagne celui qui a atteint son score le plus tôt")
	var t := sim.tick
	_run(sim, 5, {1: R})
	_expect(sim.tick == t, "plus rien ne bouge après la fin")


# --- Physique des rochers (retours de Gaël) ---------------------------------------------

func _check_pushed_rock_falls() -> void:
	var opts := {"move_ticks": GameConfig.MOVE_TICKS, "fall_ticks": GameConfig.FALL_TICKS, "fall_grace_ticks": GameConfig.FALL_GRACE_TICKS}
	var sim := _sim([
		"#######",
		"#1O...#",
		"#::.::#",
		"#::.::#",
		"#######"], 1, opts)
	_run(sim, 1, {1: R})
	_expect(_obj(sim, 3, 1) == Cell.Obj.ROCK and sim.world.state_at(Vector2i(3, 1)) == Cell.State.FALLING,
		"rocher poussé au-dessus du vide : il part en chute aussitôt")
	_run(sim, GameConfig.MOVE_TICKS, {1: R})
	_expect(_obj(sim, 4, 1) == Cell.Obj.NONE and _obj(sim, 3, 2) == Cell.Obj.ROCK,
		"rocher poussé au-dessus du vide : il tombe au lieu d'être poussé plus loin")
	_expect(sim.miners[0].cell == Vector2i(2, 1), "le mineur reste derrière le trou (%s)" % sim.miners[0].cell)
	_run(sim, GameConfig.MOVE_TICKS * 3)
	_expect(_obj(sim, 3, 3) == Cell.Obj.ROCK, "le rocher poussé tombe jusqu'au fond")
	_expect(GameConfig.FALL_TICKS == GameConfig.MOVE_TICKS, "un rocher tombe à la vitesse d'un mineur")


## Le mineur creuse sous un rocher, puis descend en creusant et s'écarte : le rocher ne le rattrape pas.
## S'il reste sur place, le rocher le tue.
func _check_escape_falling_rock() -> void:
	var rows := [
		"#####",
		"#:O:#",
		"#:::#",
		"#:1:#",
		"#:::#",
		"#:::#",
		"#:::#",
		"#:::#",
		"#####"]
	var opts := {"move_ticks": GameConfig.MOVE_TICKS, "fall_ticks": GameConfig.FALL_TICKS, "fall_grace_ticks": GameConfig.FALL_GRACE_TICKS}
	var sim := _sim(rows, 1, opts)
	sim.miners[0].invulnerable = 0
	var mt := GameConfig.MOVE_TICKS
	_run(sim, mt, {1: U})                # creuse sous le rocher : le mineur le retient
	_expect(sim.miners[0].cell == Vector2i(2, 2) and _obj(sim, 2, 1) == Cell.Obj.ROCK, "le mineur est sous le rocher")
	_run(sim, mt * 3, {1: D})            # descend en creusant
	_run(sim, mt, {1: R})                # s'écarte sur le côté
	_run(sim, mt * 8)
	_expect(sim.miners[0].alive and sim.miners[0].deaths == 0, "on échappe au rocher en descendant puis en s'écartant")
	sim = _sim(rows, 1, opts)
	sim.miners[0].invulnerable = 0
	_run(sim, mt, {1: U})
	_run(sim, mt * 2, {1: D})            # descend un peu puis s'arrête
	_run(sim, mt * 6)
	_expect(sim.miners[0].deaths == 1, "un mineur qui s'arrête sous un rocher en chute est écrasé")


# --- Phase 3 : bots ---------------------------------------------------------------

func _check_pathfinder() -> void:
	# Grille 5×3 : un mur au milieu, une case chère en haut ; le chemin évite la case chère.
	var costs := PackedInt32Array([1, 1, 50, 1, 1,
		1, -1, -1, -1, 1,
		1, 1, 1, 1, 1])
	var pf := Pathfinder.new()
	pf.run(costs, 5, Vector2i(0, 0))
	_expect(pf.distance(Vector2i(4, 0)) == 8, "chemin le moins cher : par le bas (8), pas par la case à 50")
	_expect(not pf.reachable(Vector2i(2, 1)), "un mur n'est jamais atteignable")
	var path := pf.path_to(Vector2i(4, 0))
	_expect(path.size() == 8 and path[path.size() - 1] == Vector2i(4, 0), "le chemin mène au but, case par case")


## Partie entre bots sur la grotte de démonstration ; renvoie la simulation terminée et la durée en ms.
func _bot_game(levels: Array, seed_value: int, ticks: int) -> Dictionary:
	var world := LevelData.load_world("res://data/levels/demo_01.json")
	var players := []
	var ctrl := {}
	for i in levels.size():
		players.append({"id": i + 1, "name": "Bot"})
		ctrl[i + 1] = BotController.new(levels[i], seed_value * 100 + i)
	var sim := GameSimulation.new(world, players, seed_value, {"duration_ticks": ticks})
	var t0 := Time.get_ticks_usec()
	while not sim.finished:
		var inputs := {}
		for m in sim.miners:
			inputs[m.id] = ctrl[m.id].get_input(sim, m)
		sim.step(inputs)
	var usec := Time.get_ticks_usec() - t0
	for c: BotController in ctrl.values():
		c.free()
	return {"sim": sim, "ms_per_tick": usec / 1000.0 / ticks}


func _check_bot_determinism() -> void:
	var a := _bot_game([2, 1, 0, 1], 5, 600)
	var b := _bot_game([2, 1, 0, 1], 5, 600)
	_expect(a.sim.state_hash() == b.sim.state_hash(), "bots déterministes : même graine, même partie")
	var secured := 0
	for m: Miner in a.sim.miners:
		secured += m.secured
	_expect(secured > 0, "en 30 s, les bots sécurisent des cristaux (%d)" % secured)
	_expect(a.ms_per_tick < 10.0, "4 bots : %.2f ms par tick (budget 10 ms, tick de 50 ms)" % a.ms_per_tick)


func _check_bot_levels() -> void:
	# Seul dans la grotte pendant 1 min, sur plusieurs graines : Difficile fait mieux que Facile.
	var score := [0, 0, 0]
	var deaths := [0, 0, 0]
	for level in 3:
		for seed_value in range(1, 4):
			var g := _bot_game([level], seed_value, 1200)
			score[level] += g.sim.miners[0].secured
			deaths[level] += g.sim.miners[0].deaths
	_expect(score[2] > score[0], "Difficile sécurise plus que Facile (%s)" % [score])
	_expect(score[1] >= score[0], "Normal sécurise au moins autant que Facile (%s)" % [score])
	_expect(deaths[2] <= deaths[0], "Difficile meurt moins que Facile (%s)" % [deaths])


func _check_magma() -> void:
	var sim := _sim([
		"########",
		"#1.~...#",
		"########"], 1, {"magma_grow_percent": 0})
	_move(sim, 1, R)
	_move(sim, 1, R)
	_expect(sim.miners[0].cell == Vector2i(2, 1), "magma : on ne peut pas y entrer")
	sim = _sim([
		"########",
		"#1..~..#",
		"########"], 1, {"magma_check_ticks": 1, "magma_grow_percent": 100})
	sim.miners[0].invulnerable = 0
	_run(sim, 3)
	_expect(sim.miners[0].alive and sim.miners[0].deaths == 0, "magma : ne tue pas le mineur")
	_expect(sim.world.terrain_at(Vector2i(1, 1)) == Cell.Terrain.EMPTY, "magma : le mineur le bloque")
	_expect(sim.world.terrain_at(Vector2i(6, 1)) == Cell.Terrain.MAGMA or _obj(sim, 6, 1) == Cell.Obj.EMERALD,
		"magma : envahit le vide")
	sim = _sim([
		"######",
		"#.1~##",
		"######"], 1, {"magma_check_ticks": 1, "magma_grow_percent": 100})
	_run(sim, 1)
	_expect(_obj(sim, 3, 1) == Cell.Obj.EMERALD and sim.world.terrain_at(Vector2i(3, 1)) == Cell.Terrain.EMPTY
		and sim.miners[0].alive, "magma bouché par un mineur : refroidit en émeraudes")
	sim = _sim([
		"######",
		"#1#~~#",
		"######"], 1, {"magma_check_ticks": 1})
	_run(sim, 1)
	_expect(_obj(sim, 3, 1) == Cell.Obj.EMERALD and _obj(sim, 4, 1) == Cell.Obj.EMERALD
		and sim.world.terrain_at(Vector2i(3, 1)) == Cell.Terrain.EMPTY, "magma enfermé : refroidit en émeraudes")
	sim = _sim([
		"#########",
		"#1#~::::#",
		"#########"], 1, {"magma_check_ticks": 1, "magma_grow_percent": 100, "magma_max_cells": 3})
	_run(sim, 3)
	_expect(_obj(sim, 3, 1) == Cell.Obj.ROCK and _obj(sim, 5, 1) == Cell.Obj.ROCK
		and _obj(sim, 6, 1) == Cell.Obj.NONE, "magma trop grand : durcit en rochers")
	sim = _sim([
		"#####",
		"#1#O#",
		"###~#",
		"#####"], 1, {"magma_grow_percent": 0})
	_run(sim, 10)
	_expect(_obj(sim, 3, 1) == Cell.Obj.ROCK, "magma : un rocher se pose dessus")
	sim = _sim([
		"######",
		"#1~~:#",
		"######"], 1, {"magma_grow_percent": 0, "dynamite_fuse_ticks": 2})
	_act(sim, 1, MinerInput.Action.DYNAMITE)
	_run(sim, 3)
	_expect(sim.world.terrain_at(Vector2i(2, 1)) == Cell.Terrain.EMPTY
		and sim.world.terrain_at(Vector2i(3, 1)) == Cell.Terrain.MAGMA, "dynamite : détruit le magma de la zone")
	var a := _sim(["##########", "#1..~....#", "#........#", "##########"], 1, {"magma_check_ticks": 1, "magma_grow_percent": 30})
	var b := _sim(["##########", "#1..~....#", "#........#", "##########"], 1, {"magma_check_ticks": 1, "magma_grow_percent": 30})
	_run(a, 40)
	_run(b, 40)
	_expect(a.state_hash() == b.state_hash(), "magma : propagation déterministe")


# --- Phase 8 ---------------------------------------------------------------------------------


func _check_magic_wall() -> void:
	var cave := ["#####", "#.O.#", "#...#", "#.M.#", "#1..#", "#####"]
	var sim := _sim(cave, 1, {"magic_wall_ticks": 30})
	var seen_on := false
	for t in 12:
		_run(sim, 1)
		seen_on = seen_on or _has_event(sim, "magic_wall_on")
	_expect(_obj(sim, 2, 4) == GameConfig.MAGIC_WALL_CRYSTAL and _obj(sim, 2, 1) == Cell.Obj.NONE
		and _obj(sim, 2, 2) == Cell.Obj.NONE, "mur magique : un rocher qui tombe le traverse et devient un saphir")
	_expect(seen_on and sim.magic_wall_end > sim.tick, "mur magique : s'active au premier passage")
	_expect(sim.world.terrain_at(Vector2i(2, 3)) == Cell.Terrain.MAGIC_WALL, "mur magique : reste magique pendant l'activité")
	_run(sim, 30)
	_expect(sim.world.terrain_at(Vector2i(2, 3)) == Cell.Terrain.WALL and sim.magic_wall_end == -1,
		"mur magique : devient un mur standard au bout du délai")
	sim.world.obj[sim.world.idx(Vector2i(2, 1))] = Cell.Obj.ROCK
	sim.world.set_terrain(Vector2i(1, 2), Cell.Terrain.DIRT)   # le mur éteint fait rouler : on cale le rocher
	sim.world.set_terrain(Vector2i(3, 2), Cell.Terrain.DIRT)
	_run(sim, 12)
	_expect(_obj(sim, 2, 2) == Cell.Obj.ROCK and _obj(sim, 2, 4) == GameConfig.MAGIC_WALL_CRYSTAL,
		"mur magique éteint : le rocher se pose dessus, plus de passage")
	sim = _sim(["#####", "#.e.#", "#...#", "#.M.#", "#1..#", "#####"])
	_run(sim, 12)
	_expect(_obj(sim, 2, 4) == Cell.Obj.ROCK, "mur magique : un cristal qui le traverse devient un rocher")
	sim = _sim(["#####", "#.O.#", "#...#", "#.M.#", "#1:.#", "#####"])
	_run(sim, 12)
	var left := 0
	for o in sim.world.obj:
		if o != Cell.Obj.NONE:
			left += 1
	_expect(left == 0 and sim.world.terrain_at(Vector2i(2, 4)) == Cell.Terrain.DIRT and sim.magic_wall_end > 0,
		"mur magique : case dessous occupée, l'objet est détruit (le mur s'active quand même)")
	sim = _sim(["#####", "#.O.#", "#...#", "#.M.#", "#.1.#", "#####"])
	sim.miners[0].invulnerable = 0
	_run(sim, 12)
	_expect(sim.miners[0].alive and _obj(sim, 2, 4) == Cell.Obj.NONE and _obj(sim, 2, 1) == Cell.Obj.NONE,
		"mur magique : mineur sous le mur, l'objet est détruit et le mineur épargné")
	sim = _sim(["#####", "#.O.#", "#.M.#", "#1..#", "#####"])
	_run(sim, 20)
	_expect(_obj(sim, 2, 1) == Cell.Obj.ROCK and sim.magic_wall_end == 0, "mur magique : un rocher posé dessus ne passe pas")
	sim = _sim(["######", "#1M..#", "######"], 1, {"dynamite_fuse_ticks": 2})
	_move(sim, 1, R)
	_expect(sim.miners[0].cell == Vector2i(1, 1), "mur magique : infranchissable pour le mineur")
	_act(sim, 1, MinerInput.Action.DYNAMITE)
	_run(sim, 4)
	_expect(sim.world.terrain_at(Vector2i(2, 1)) == Cell.Terrain.MAGIC_WALL, "mur magique : résiste à la dynamite")
	# Instantané réseau : l'état du mur magique suit la resynchronisation.
	var a := _sim(cave, 1, {"magic_wall_ticks": 30})
	var b := _sim(cave, 1, {"magic_wall_ticks": 30})
	_run(a, 8)
	b.import_state(a.export_state())
	_expect(b.magic_wall_end == a.magic_wall_end and b.state_hash() == a.state_hash(), "mur magique : instantané identique")
	_run(a, 40)
	_run(b, 40)
	_expect(a.state_hash() == b.state_hash() and a.magic_wall_end == -1, "mur magique : déterministe après resynchronisation")

func _check_adventure_exit() -> void:
	var sim := _sim([
		"#######",
		"#1e.X.#",
		"#######"], 1, {"mode_id": "adventure", "quota": 3})
	_expect(sim.mode is AdventureMode and sim.lives == GameConfig.ADVENTURE_LIVES and sim.bonus == 3,
		"Aventure : mode, vies et bonus par défaut")
	var blocked := _sim([
		"#######",
		"#1.X..#",
		"#######"], 1, {"mode_id": "adventure", "quota": 5})
	_move(blocked, 1, R)
	_move(blocked, 1, R)
	_expect(blocked.miners[0].cell == Vector2i(2, 1) and not blocked.exit_open, "Aventure : sortie fermée avant le quota")
	_move(sim, 1, R)
	_expect(sim.exit_open, "Aventure : le quota ouvre la sortie")
	_move(sim, 1, R)
	_move(sim, 1, R)
	_expect(sim.finished and AdventureMode.escaped(sim) == sim.miners[0], "Aventure : entrer dans la sortie termine le niveau")
	_expect(AdventureMode.stars(sim, sim.miners[0]) == 3, "Aventure : 3 étoiles (sortie, sans mourir, tout le butin)")
	var lost := _sim([
		"#######",
		"#1..O.#",
		"#...X.#",
		"#######"], 1, {"mode_id": "adventure", "quota": 1, "lives": 1, "bonus": 1})
	SpawnSystem.kill(lost, lost.miners[0], "test")
	_run(lost, 1)
	_expect(lost.miners[0].out and lost.finished and not lost.mode.result(lost, lost.miners[0]).win,
		"Aventure : sans vie, le niveau est perdu")


func _check_race_mode() -> void:
	var sim := _sim([
		"#######",
		"#1E.E2#",
		"#######"], 2, {"mode_id": "race", "quota": 20, "duration_ticks": 1000})
	sim.miners[1].carried = 25
	_run(sim, 1, {2: L})
	_expect(sim.finished and sim.mode.ranking(sim)[0].id == 2, "Course : le premier à sécuriser le quota gagne aussitôt")
	var none := _sim([
		"#######",
		"#1E.E2#",
		"#######"], 2, {"mode_id": "race", "duration_ticks": 10})
	_expect(none.quota == GameConfig.RACE_QUOTA, "Course : quota par défaut")
	_run(none, 12)
	_expect(none.finished, "Course : fin au chronomètre si personne n'atteint le quota")


func _check_survival_mode() -> void:
	var sim := _sim([
		"########",
		"#1....2#",
		"#::::::#",
		"########"], 2, {"mode_id": "survival", "lives": 2, "duration_ticks": 100000})
	SpawnSystem.kill(sim, sim.miners[0], "test")
	_run(sim, 5)
	_expect(sim.miners[0].alive and not sim.miners[0].out, "Survie : réapparition tant qu'il reste une vie")
	SpawnSystem.kill(sim, sim.miners[0], "test")
	_run(sim, 5)
	_expect(sim.miners[0].out and not sim.miners[0].alive, "Survie : éliminé après sa dernière vie")
	_expect(sim.finished and sim.mode.ranking(sim)[0].id == 2, "Survie : le dernier debout gagne")
	var q := _sim([
		"##########",
		"#1.......#",
		"#::::::::#",
		"#::::::::#",
		"##########"], 1, {"mode_id": "survival", "duration_ticks": 100000})
	_run(q, GameConfig.QUAKE_TICKS)
	var rocks := 0
	for o in q.world.obj:
		rocks += int(o == Cell.Obj.ROCK)
	_expect(rocks == SurvivalMode.quake_rocks(GameConfig.QUAKE_TICKS) and _has_event(q, "quake"),
		"Survie : la secousse change de la terre en rochers (%d)" % rocks)
	_expect(SurvivalMode.quake_rocks(5 * 60 * GameConfig.TICK_RATE) > SurvivalMode.quake_rocks(GameConfig.QUAKE_TICKS),
		"Survie : les secousses s'aggravent")


func _check_expedition_mode() -> void:
	var sim := _sim([
		"########",
		"#1E.E2.#",
		"#gg....#",
		"########"], 2, {"mode_id": "expedition", "duration_ticks": 1000})
	_expect(sim.quota > 0 and sim.quota <= 50, "Expédition : quota d'équipe calculé (%d)" % sim.quota)
	sim.miners[0].carried = sim.quota - 5
	sim.miners[1].carried = 5
	_run(sim, 1, {1: R, 2: L})
	_expect(sim.finished and sim.mode.result(sim, sim.miners[0]).win and sim.mode.result(sim, sim.miners[1]).win,
		"Expédition : l'équipe gagne ensemble")


func _check_gadget_crate() -> void:
	var sim := _sim([
		"#####",
		"#1?.#",
		"#####"])
	_move(sim, 1, R)
	_expect(sim.miners[0].special != Cell.Gadget.NONE, "caisse mystère : donne un gadget spécial")
	var counts := [0, 0, 0, 0, 0]
	var rng_sim := _sim(["###", "#1#", "###"])
	for i in 400:
		counts[GadgetSystem.draw_gadget(rng_sim)] += 1
	_expect(counts[0] == 0 and counts[1] > 0 and counts[2] > 0 and counts[3] > 0 and counts[4] > 0,
		"caisse mystère : les 4 gadgets sortent (%s)" % [counts])


func _check_shield() -> void:
	var sim := _sim([
		"#####",
		"#.O.#",
		"#...#",
		"#.1.#",
		"#####"])
	sim.miners[0].special = Cell.Gadget.SHIELD
	_act(sim, 1, MinerInput.Action.SPECIAL)
	_expect(sim.miners[0].shield > 0 and sim.miners[0].invulnerable > 0 and sim.miners[0].special == Cell.Gadget.NONE,
		"Bouclier : invulnérable, gadget consommé")
	_move(sim, 1, U)
	_run(sim, 10)
	_expect(sim.miners[0].alive, "Bouclier : un rocher ne tue pas")
	_run(sim, GameConfig.SHIELD_TICKS)
	_expect(sim.miners[0].shield == 0 and sim.miners[0].invulnerable == 0, "Bouclier : effet limité dans le temps")


func _check_drill() -> void:
	var sim := _sim([
		"##########",
		"#1#M%hO:X#",
		"##########"])
	sim.miners[0].special = Cell.Gadget.DRILL
	sim.miners[0].facing = R
	_act(sim, 1, MinerInput.Action.SPECIAL)
	var w := sim.world
	_expect(w.terrain_at(Vector2i(2, 1)) == Cell.Terrain.EMPTY and w.terrain_at(Vector2i(3, 1)) == Cell.Terrain.EMPTY
		and w.terrain_at(Vector2i(4, 1)) == Cell.Terrain.EMPTY and _obj(sim, 6, 1) == Cell.Obj.NONE,
		"Foreuse : mur, mur magique, mur fissuré et rocher percés")
	_expect(w.terrain_at(Vector2i(7, 1)) == Cell.Terrain.DIRT, "Foreuse : limitée à DRILL_LENGTH cases")
	_expect(sim.creatures.all(func(cr: Creature) -> bool: return not cr.alive), "Foreuse : tue la créature touchée")
	_expect(sim.miners[0].cell == Vector2i(1, 1) and sim.miners[0].alive, "Foreuse : le mineur ne bouge pas")
	# Bord de la grotte et sortie : jamais percés.
	sim = _sim([
		"######",
		"#1::X#",
		"#::::#",
		"######"])
	sim.miners[0].special = Cell.Gadget.DRILL
	sim.miners[0].facing = R
	_act(sim, 1, MinerInput.Action.SPECIAL)
	w = sim.world
	_expect(w.terrain_at(Vector2i(2, 1)) == Cell.Terrain.EMPTY and w.terrain_at(Vector2i(4, 1)) == Cell.Terrain.EXIT,
		"Foreuse : s'arrête sur la sortie")
	sim.miners[0].special = Cell.Gadget.DRILL
	sim.miners[0].facing = U
	_act(sim, 1, MinerInput.Action.SPECIAL)
	_expect(sim.world.terrain_at(Vector2i(1, 0)) == Cell.Terrain.WALL, "Foreuse : ne perce pas le bord de la grotte")


func _check_magnet() -> void:
	var sim := _sim([
		"#########",
		"#s:a....#",
		"#:1:....#",
		"#...:..r#",
		"#########"])
	sim.miners[0].special = Cell.Gadget.MAGNET
	_act(sim, 1, MinerInput.Action.SPECIAL)
	_expect(sim.miners[0].carried == 6 and _obj(sim, 7, 3) == Cell.Obj.RUBY, "Aimant : ramasse les cristaux proches seulement")


func _check_teleport() -> void:
	var sim := _sim([
		"##########",
		"#E......1#",
		"##########"])
	sim.miners[0].special = Cell.Gadget.TELEPORT
	sim.miners[0].carried = 12
	_act(sim, 1, MinerInput.Action.SPECIAL)
	_expect(sim.miners[0].cell == Vector2i(1, 1) and sim.miners[0].secured == 12, "Téléporteur : vers l'extraction, butin sécurisé")


func _check_hunter() -> void:
	var sim := _sim([
		"##########",
		"#h.......#",
		"#.######.#",
		"#.....1..#",
		"##########"], 1, {"hunter_move_ticks": 1})
	sim.miners[0].invulnerable = 0
	var cells: Array[Vector2i] = []
	for t in 8:
		_run(sim, 1)
		if not sim.creatures.is_empty():
			cells.append(sim.creatures[0].cell)
	_expect(cells.size() > 1 and cells[0] == Vector2i(1, 2) and cells[1] == Vector2i(1, 3), "chasseur : prend le chemin vers le mineur %s" % [cells.slice(0, 2)])
	_expect(not sim.miners[0].alive, "chasseur : tue au contact")
	var far := _sim([
		"#################",
		"#h.............1#",
		"#################"], 1, {"hunter_move_ticks": 1})
	_run(far, 1)
	_expect(far.creatures[0].cell == Vector2i(2, 1), "chasseur : avance le long des parois quand personne n'est à portée")


func _check_mole() -> void:
	var sim := _sim([
		"#######",
		"#m::::#",
		"#.1...#",
		"#######"], 1, {"mole_move_ticks": 1})
	sim.miners[0].invulnerable = 0
	sim.creatures[0].dir = R
	_run(sim, 4)
	var dug := 0
	for x in range(1, 6):
		dug += int(sim.world.terrain_at(Vector2i(x, 1)) == Cell.Terrain.EMPTY)
	_expect(dug >= 3, "taupe : creuse la terre (%d cases)" % dug)
	var harmless := _sim([
		"######",
		"#1m..#",
		"######"], 1, {"mole_move_ticks": 1000})
	harmless.miners[0].invulnerable = 0
	_move(harmless, 1, R)
	_run(harmless, 3)
	_expect(harmless.miners[0].alive, "taupe : inoffensive au contact")
	var crush := _sim([
		"#####",
		"#.O.#",
		"#...#",
		"#.m.#",
		"#####"], 0, {"mole_move_ticks": 1000})
	crush.creatures[0].cooldown = 1000
	crush.world.set_terrain(Vector2i(2, 3), Cell.Terrain.EMPTY)
	_run(crush, 6)
	_expect(crush.creatures.is_empty(), "taupe : écrasée par un rocher")


func _check_phase8_determinism() -> void:
	var rows := PackedStringArray([
		"####################",
		"#1.::::O::::::::::2#",
		"#..::?:a::h:::O:::.#",
		"#::::O:::::::::::::#",
		"#::m::::r::::O::::E#",
		"#:::::::::::::::::.#",
		"#3:::::::E::::::::4#",
		"####################"])
	var hashes := []
	for run in 2:
		var players := []
		for i in 4:
			players.append({"id": -(i + 1), "name": "Bot"})
		var sim := GameSimulation.new(GridWorld.from_rows(rows), players, 11,
			{"mode_id": "survival", "duration_ticks": 1200})
		var bots := []
		for i in 4:
			bots.append(BotController.new(i % 3, 100 + i))
		var trace := ""
		for t in 1200:
			var inputs := {}
			for i in 4:
				inputs[sim.miners[i].id] = (bots[i] as BotController).get_input(sim, sim.miners[i])
			sim.step(inputs)
			if t % 100 == 0:
				trace += sim.state_hash()
		hashes.append(trace)
		for b in bots:
			(b as Node).free()
	_expect(hashes[0] == hashes[1], "phase 8 : Survie entre bots, chasseur, taupe, caisse mystère : déterministe")


## Caisses à gadget imposé (04/12) : toujours le gadget dessiné, sans tirage (le générateur n'est pas touché).
func _check_fixed_gadget_crates() -> void:
	var expected := {"B": Cell.Gadget.SHIELD, "F": Cell.Gadget.DRILL, "A": Cell.Gadget.MAGNET, "T": Cell.Gadget.TELEPORT}
	for ch: String in expected:
		for seed_value in [1, 2, 3]:
			var world := GridWorld.from_rows(PackedStringArray(["#####", "#1%s.#" % ch, "#####"]))
			var sim := GameSimulation.new(world, [{"id": 1}], seed_value, {"move_ticks": 1})
			var rng_before := sim.rng.state
			sim.step({1: MinerInput.new(R)})
			_expect(sim.miners[0].special == expected[ch] and sim.rng.state == rng_before,
				"caisse %s : donne toujours %s, sans tirage (graine %d)" % [ch, Cell.GADGET_NAMES[expected[ch]], seed_value])
