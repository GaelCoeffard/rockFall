class_name LevelValidator
extends RefCounted
## Contrôle d'une grotte (générée ou manuelle) selon les contraintes du CdC §13 :
## départs sûrs et comparables, extraction accessible depuis chaque départ par au moins deux chemins,
## ressources réparties équitablement, zones riches plus risquées, créatures loin des départs, et aucune
## chute ni aucun roulement au départ de la partie (tests/gen_check.gd le confirme avec la vraie simulation).
##
## Les chemins sont ceux d'un mineur qui creuse : terre, vide, cristaux, caisses et extractions sont
## franchissables ; murs, magma et rochers ne le sont pas (pousser un rocher n'est pas toujours possible).

const FAIR_EXIT_SLACK := 5          ## écart toléré (cases) entre les distances départ → extraction…
const FAIR_EXIT_RATIO := 35         ## … ou 35 % de la plus courte
const FAIR_LOOT_MIN := 60           ## le départ le moins bien doté a au moins 60 % du butin du mieux doté
const HANDMADE_REACHABLE_LOOT := 50 ## (grotte dessinée à la main)
const REACHABLE_LOOT := 70          ## au moins 70 % de la valeur des cristaux accessible sans pousser de rocher
const CREATURE_DISTANCE := 8        ## cases au moins entre une créature et un départ
const MAGMA_DISTANCE := 7           ## cases au moins entre le magma et un départ
const INF := 1 << 30

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## -> {ok, errors: Array[String], stats: Dictionary}. options : {extractions (attendu, 0 = 1 à 4),
## full (true : tous les contrôles même après une erreur ; sinon arrêt au premier groupe en échec)}.
static func validate(rows: PackedStringArray, options: Dictionary = {}) -> Dictionary:
	var full := bool(options.get("full", false))
	# Grotte dessinée à la main : les murs fissurés comptent comme franchissables (dynamite), la moitié du
	# butin peut demander de pousser des rochers, et l'exposition des cristaux précieux est un choix du niveau.
	var handmade := bool(options.get("handmade", false))
	var errors: Array[String] = []
	var stats := {}
	var world := GridWorld.from_rows(rows)
	if world == null:
		return {"ok": false, "errors": ["lignes invalides"], "stats": stats}
	var w := world.width
	var h := world.height
	# Pourtour fermé.
	for y in h:
		for x in w:
			if (x == 0 or y == 0 or x == w - 1 or y == h - 1) and world.terrain_at(Vector2i(x, y)) != Cell.Terrain.WALL:
				errors.append("pourtour ouvert en %s" % Vector2i(x, y))
				return {"ok": false, "errors": errors, "stats": stats}
	var starts := world.spawns
	if starts.is_empty():
		errors.append("aucun départ")
		return {"ok": false, "errors": errors, "stats": stats}
	var exits: Array[Vector2i] = []
	for y in h:
		for x in w:
			if world.terrain_at(Vector2i(x, y)) == Cell.Terrain.EXTRACTION:
				exits.append(Vector2i(x, y))
	var want := int(options.get("extractions", 0))
	if exits.is_empty() or (want > 0 and exits.size() != want):
		errors.append("%d extractions au lieu de %s" % [exits.size(), str(want) if want > 0 else "1 à 4"])
	stats.extractions = exits.size()

	# Départs sûrs : case libre, rien de dangereux autour ni juste au-dessus.
	for i in starts.size():
		var s := starts[i]
		if world.terrain_at(s) != Cell.Terrain.EMPTY or world.obj_at(s) != Cell.Obj.NONE:
			errors.append("départ P%d occupé" % (i + 1))
		if Cell.falls(world.obj_at(s + Vector2i.UP)):
			errors.append("objet au-dessus du départ P%d" % (i + 1))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var c := s + Vector2i(dx, dy)
				if world.obj_at(c) == Cell.Obj.ROCK:
					errors.append("rocher contre le départ P%d" % (i + 1))
	for y in h:
		for x in w:
			if world.terrain_at(Vector2i(x, y)) == Cell.Terrain.MAGMA:
				for i in starts.size():
					if absi(x - starts[i].x) + absi(y - starts[i].y) < MAGMA_DISTANCE:
						errors.append("magma trop près du départ P%d" % (i + 1))
	for cr in world.creature_starts:
		for i in starts.size():
			if absi(cr[1].x - starts[i].x) + absi(cr[1].y - starts[i].y) < CREATURE_DISTANCE:
				errors.append("créature trop près du départ P%d" % (i + 1))
	# Une créature ne doit pas pouvoir rejoindre un départ par les galeries ouvertes (elle y attendrait
	# chaque mineur qui réapparaît).
	for cr in world.creature_starts:
		var open := _open_flood(world, cr[1])
		for i in starts.size():
			for d in DIRS + [Vector2i.ZERO]:
				var c: Vector2i = starts[i] + d
				if world.in_bounds(c) and open[world.idx(c)] != 0:
					errors.append("une créature peut atteindre le départ P%d par les galeries" % (i + 1))
					break

	# Stabilité : aucun objet ne doit tomber ni rouler au départ (règles de GravitySystem, en plus strict :
	# un départ ou une créature ne compte pas comme un appui, puisqu'ils peuvent s'en aller).
	var unstable := 0
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if not Cell.falls(world.obj_at(c)):
				continue
			if _open(world, c + Vector2i.DOWN):
				unstable += 1
			elif Cell.is_rounded(world.obj_at(c + Vector2i.DOWN)) \
					or Cell.is_rounded_terrain(world.terrain_at(c + Vector2i.DOWN)):
				for d in [Vector2i.LEFT, Vector2i.RIGHT]:
					if _open(world, c + d) and _open(world, c + d + Vector2i.DOWN):
						unstable += 1
						break
	if unstable > 0:
		errors.append("%d objets tomberaient ou rouleraient au départ" % unstable)
	if not errors.is_empty() and not full:
		return {"ok": false, "errors": errors, "stats": stats}

	# Extractions accessibles, à distances comparables, par au moins deux chemins.
	var dists: Array = []   # une carte de distances par départ
	var to_exit: Array[int] = []
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	for i in starts.size():
		var d := _bfs(world, starts[i], blocked, handmade)
		dists.append(d)
		var best := INF
		var best_exit := Vector2i(-1, -1)
		for e in exits:
			if d[world.idx(e)] < best:
				best = d[world.idx(e)]
				best_exit = e
		to_exit.append(best)
		if best >= INF:
			errors.append("aucune extraction accessible depuis P%d" % (i + 1))
			continue
		# Second chemin : on bouche le premier (sauf ses deux bouts) et on cherche encore.
		var path := _path(world, d, starts[i], best_exit)
		var block := PackedByteArray()
		block.resize(w * h)
		for k in range(2, path.size() - 2):
			block[world.idx(path[k])] = 1
		var d2 := _bfs(world, starts[i], block, handmade)
		var alt := INF
		for e in exits:
			alt = mini(alt, d2[world.idx(e)])
		if alt > (best * 3 + 20 if handmade else best * 2 + 12):
			errors.append("un seul chemin vers une extraction depuis P%d" % (i + 1))
	stats.exit_distances = to_exit
	var reach := to_exit.filter(func(v: int) -> bool: return v < INF)
	if reach.size() == to_exit.size() and to_exit.size() > 1:
		var lo: int = reach.min()
		var hi: int = reach.max()
		@warning_ignore("integer_division")
		var slack := maxi(FAIR_EXIT_SLACK, lo * FAIR_EXIT_RATIO / 100)
		if hi - lo > slack:
			errors.append("extractions inéquitables : distances %s" % str(to_exit))

	if not errors.is_empty() and not full:
		return {"ok": false, "errors": errors, "stats": stats}

	# Butin : chaque cristal compte pour le départ le plus proche ; parts comparables, et l'essentiel
	# accessible. Zones riches : les cristaux précieux sont plus exposés aux rochers que les autres.
	var shares: Array[int] = []
	shares.resize(starts.size())
	shares.fill(0)
	var total := 0
	var reachable := 0
	var danger_hi := 0
	var n_hi := 0
	var danger_lo := 0
	var n_lo := 0
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var o := world.obj_at(c)
			if not Cell.is_crystal(o):
				continue
			var v := Cell.crystal_value(o)
			total += v
			var best := INF
			var owner := -1
			for i in starts.size():
				var dd: int = dists[i][world.idx(c)]
				if dd < best:
					best = dd
					owner = i
				elif dd == best:
					owner = -1   # à égalité : ne compte pour personne
			if best < INF:
				reachable += v
				if owner >= 0:
					shares[owner] += v
			var danger := _danger(world, c)
			if v >= 10:
				danger_hi += danger
				n_hi += 1
			elif v <= 3:
				danger_lo += danger
				n_lo += 1
	stats.loot_total = total
	stats.loot_shares = shares
	if total == 0:
		errors.append("aucun cristal")
	elif reachable * 100 < total * (HANDMADE_REACHABLE_LOOT if handmade else REACHABLE_LOOT):
		errors.append("trop de cristaux inaccessibles (%d sur %d)" % [total - reachable, total])
	if starts.size() > 1 and total > 0:
		var lo: int = shares.min()
		var hi: int = shares.max()
		if lo * 100 < hi * FAIR_LOOT_MIN:
			errors.append("butin mal réparti : %s" % str(shares))
	if n_hi > 0 and n_lo > 0 and not handmade:
		stats.danger = [snappedf(float(danger_hi) / n_hi, 0.01), snappedf(float(danger_lo) / n_lo, 0.01)]
		if danger_hi * n_lo <= danger_lo * n_hi:
			errors.append("cristaux précieux pas plus exposés que les autres")

	return {"ok": errors.is_empty(), "errors": errors, "stats": stats}


static func _open(world: GridWorld, c: Vector2i) -> bool:
	return world.is_open_for_object(c)


## Rochers autour d'un cristal (rayon 2), et deux de plus si un rocher est juste au-dessus.
static func _danger(world: GridWorld, c: Vector2i) -> int:
	var n := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if world.obj_at(c + Vector2i(dx, dy)) == Cell.Obj.ROCK:
				n += 1
	if world.obj_at(c + Vector2i.UP) == Cell.Obj.ROCK:
		n += 2
	return n


## Distances (en cases) depuis start pour un mineur qui creuse ; blocked : cases interdites en plus.
static func _bfs(world: GridWorld, start: Vector2i, blocked: PackedByteArray, cracked_ok := false) -> PackedInt32Array:
	var w := world.width
	var n := w * world.height
	var pass_map := _pass_map(world, cracked_ok)
	var d := PackedInt32Array()
	d.resize(n)
	d.fill(INF)
	var s := world.idx(start)
	d[s] = 0
	var queue := PackedInt32Array()
	queue.resize(n)
	queue[0] = s
	var tail := 1
	var head := 0
	var offsets := [-w, 1, w, -1]
	while head < tail:
		var c := queue[head]
		head += 1
		var nd := d[c] + 1
		for o: int in offsets:
			var k := c + o
			if pass_map[k] != 0 and blocked[k] == 0 and d[k] == INF:
				d[k] = nd
				queue[tail] = k
				tail += 1
	return d


## 1 pour chaque case franchissable (le pourtour est toujours un mur : pas de débordement d'index).
static func _pass_map(world: GridWorld, cracked_ok := false) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(world.width * world.height)
	for k in m.size():
		var t := world.terrain[k]
		m[k] = 1 if not Cell.is_hard_wall(t) and (cracked_ok or t != Cell.Terrain.CRACKED_WALL) and t != Cell.Terrain.MAGMA \
			and world.obj[k] != Cell.Obj.ROCK else 0
	return m


## Chemin le plus court de start à goal d'après une carte de distances (ordre de voisins fixe).
static func _path(world: GridWorld, d: PackedInt32Array, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [goal]
	var c := goal
	while c != start:
		var moved := false
		for dir in DIRS:
			var n := c + dir
			if world.in_bounds(n) and d[world.idx(n)] == d[world.idx(c)] - 1:
				c = n
				moved = true
				break
		if not moved:
			break
		path.push_front(c)
	return path


## Cases vides reliées à start par des cases vides (là où une créature peut aller).
static func _open_flood(world: GridWorld, start: Vector2i) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(world.width * world.height)
	seen[world.idx(start)] = 1
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for dir in DIRS:
			var n := c + dir
			if world.in_bounds(n) and seen[world.idx(n)] == 0 and world.is_open_for_object(n):
				seen[world.idx(n)] = 1
				queue.append(n)
	return seen
