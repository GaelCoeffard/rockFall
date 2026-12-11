class_name LevelCheck
extends RefCounted
## Contrôles d'une grotte dessinée à la main, partagés par tools/build_adventure.gd, tests/adventure_check.gd
## et l'éditeur de niveaux. Voir docs/LEVEL_FORMAT.md.


## Valeur des cristaux posés + papillons (qui se changent en cristaux).
static func value(world: GridWorld) -> int:
	var total := 0
	for o in world.obj:
		total += Cell.crystal_value(o)
	for c in world.creature_starts:
		if c[0] == Cell.Creature.BUTTERFLY:
			total += butterfly_value()
	return total


static func butterfly_value() -> int:
	var drop := 0
	for o in GameConfig.BUTTERFLY_DROP:
		drop += Cell.crystal_value(o)
	return drop


## Niveau de l'Aventure : liste des défauts (vide : niveau valable). Un départ, au moins une sortie, pourtour
## fermé, quota atteignable et accessible en creusant, grotte stable 5 s sans commande.
static func adventure(rows: PackedStringArray, quota: int, rules: Dictionary) -> Array:
	var errors := []
	for y in rows.size():
		if rows[y].length() != rows[0].length():
			errors.append(Lang.t("ligne %d : %d caractères au lieu de %d") % [y, rows[y].length(), rows[0].length()])
	if not errors.is_empty():
		return errors
	var world := GridWorld.from_rows(rows)
	if world == null:
		return [Lang.t("grille illisible")]
	errors.append_array(border(world))
	if world.spawns.size() != 1:
		errors.append(Lang.t("%d départs au lieu de 1") % world.spawns.size())
		return errors
	var exits := cells_with(world, Cell.Terrain.EXIT)
	if exits.is_empty():
		errors.append(Lang.t("pas de sortie"))
	if value(world) < quota:
		errors.append(Lang.t("quota %d supérieur au butin %d") % [quota, value(world)])
	var reach := reachable(world, world.spawns[0])
	for e in exits:
		if not reach.cells.has(e):
			errors.append(Lang.t("sortie %s inaccessible") % e)
	if int(reach.value) + butterflies(world) * butterfly_value() < quota:
		errors.append(Lang.t("cristaux accessibles %d < quota %d") % [int(reach.value) + butterflies(world) * butterfly_value(), quota])
	var unstable := stability(world, rules)
	if unstable != "":
		errors.append(Lang.t("instable %s") % unstable)
	return errors


## Cases du pourtour qui ne sont pas des murs (une erreur par case, 4 au plus).
static func border(world: GridWorld) -> Array:
	var out := []
	var open := 0
	for y in world.height:
		for x in world.width:
			if (x == 0 or y == 0 or x == world.width - 1 or y == world.height - 1) \
					and world.terrain_at(Vector2i(x, y)) != Cell.Terrain.WALL:
				open += 1
				if out.size() < 4:
					out.append(Lang.t("pourtour ouvert en %s") % Vector2i(x, y))
	if open > 4:
		out.append(Lang.t("… et %d autres cases du pourtour") % (open - 4))
	return out


static func cells_with(world: GridWorld, terrain: int) -> Array:
	var out := []
	for i in world.terrain.size():
		if world.terrain[i] == terrain:
			out.append(world.cell_of(i))
	return out


static func butterflies(world: GridWorld) -> int:
	var n := 0
	for c in world.creature_starts:
		if c[0] == Cell.Creature.BUTTERFLY:
			n += 1
	return n


## Cases atteignables depuis start en creusant (rochers et murs fissurés franchissables, pas les murs, le magma
## ni au-delà d'une sortie). -> {cells: {Vector2i: true}, value: cristaux atteignables}
static func reachable(world: GridWorld, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var total := 0
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		total += Cell.crystal_value(world.obj_at(c))
		for d in range(1, 5):
			var n: Vector2i = c + Cell.DIR_VECTORS[d]
			if seen.has(n) or not world.in_bounds(n):
				continue
			var t := world.terrain_at(n)
			if Cell.is_hard_wall(t) or t == Cell.Terrain.MAGMA:
				continue
			seen[n] = true
			if t != Cell.Terrain.EXIT:
				queue.append(n)
	return {"cells": seen, "value": total}


## Stabilité : 5 s sans commande, rien ne bouge (créatures à part) et personne ne meurt. "" si tout va bien.
static func stability(world: GridWorld, rules: Dictionary) -> String:
	var opts: Dictionary = rules.duplicate()
	opts["duration_ticks"] = 10000
	opts["magma_check_ticks"] = 0
	var players := []
	for i in world.spawns.size():
		players.append({"id": i + 1, "name": "test"})
	var sim := GameSimulation.new(world, players, 1, opts)
	for m in sim.miners:
		m.invulnerable = 0
	for cr in sim.creatures:
		cr.cooldown = 1 << 20   # créatures immobiles : on ne contrôle que les objets
	for t in 100:
		sim.step({})
		for e in sim.events:
			if e.type in ["obj_move", "death", "creature_death"]:
				var what: String = {"obj_move": Lang.t("un objet bouge"), "death": Lang.t("un mineur meurt"),
					"creature_death": Lang.t("une créature meurt")}[e.type]
				return Lang.t("au bout de %.1f s : %s en %s") % [t / float(GameConfig.TICK_RATE), what,
					e.get("from", e.get("cell"))]
	return ""


## Contrôles de l'éditeur : {errors, warnings, value}. Une erreur empêche de tester le niveau (pas de départ,
## grille illisible) ou le rend impossible à finir ; un avertissement signale un défaut probable.
static func editor(rows: PackedStringArray, quota: int, rules: Dictionary) -> Dictionary:
	var errors := []
	var warnings := []
	var world := GridWorld.from_rows(rows)
	if world == null:
		return {"errors": [Lang.t("Grille illisible.")], "warnings": [], "value": 0}
	var total := value(world)
	if world.spawns.is_empty():
		errors.append(Lang.t("Place le départ 1."))
		return {"errors": errors, "warnings": warnings, "value": total}
	var all := "".join(rows)
	for k in range(world.spawns.size() + 1, 5):
		if all.contains(str(k)):
			warnings.append(Lang.t("Le départ %d est ignoré sans le départ %d.") % [k, world.spawns.size() + 1])
			break
	for e in border(world):
		warnings.append(Lang.t("Pourtour : %s.") % str(e))
	var exits := cells_with(world, Cell.Terrain.EXIT)
	var extractions := cells_with(world, Cell.Terrain.EXTRACTION)
	if not exits.is_empty():
		if world.spawns.size() > 1:
			warnings.append(Lang.t("Aventure : seul le départ 1 sert, les autres sont ignorés."))
		var reach := reachable(world, world.spawns[0])
		for e in exits:
			if not reach.cells.has(e):
				errors.append(Lang.t("Sortie %s inaccessible depuis le départ.") % e)
		var need := quota if quota > 0 else total
		if total == 0:
			warnings.append(Lang.t("Aucun cristal : la sortie s'ouvre tout de suite."))
		elif quota > total:
			errors.append(Lang.t("Quota %d supérieur au butin %d.") % [quota, total])
		elif int(reach.value) + butterflies(world) * butterfly_value() < need:
			errors.append(Lang.t("Cristaux accessibles %d, il en faut %d.") % [int(reach.value) + butterflies(world) * butterfly_value(),
				need])
	else:
		if extractions.is_empty():
			errors.append(Lang.t("Ajoute une sortie X (Aventure) ou une extraction E (multijoueur)."))
		if total == 0:
			warnings.append(Lang.t("Aucun cristal à ramasser."))
	var unstable := stability(world, rules)
	if unstable != "":
		warnings.append(Lang.t("Grotte instable %s.") % unstable)
	return {"errors": errors, "warnings": warnings, "value": total}
