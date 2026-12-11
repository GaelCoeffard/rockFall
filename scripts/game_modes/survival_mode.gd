class_name SurvivalMode
extends GameMode
## Survie (CdC §10) : la grotte devient instable, le dernier mineur debout gagne.
##
## - Chaque mineur a sim.lives vies (3 par défaut) ; sans vie, il est éliminé (SpawnSystem).
## - Toutes les QUAKE_TICKS, une secousse change des cases de terre tirées au sort en rochers, de plus en plus
##   nombreuses : la grotte s'effondre peu à peu. Les rochers suivent les règles habituelles (délai de grâce).
## - Fin : un seul mineur encore en jeu (ou aucun), ou fin du chronomètre. Classement : les survivants (par
##   score sécurisé), puis les éliminés, du dernier au premier. Seul, il faut tenir jusqu'à la fin du temps.


func setup(sim: GameSimulation) -> void:
	if sim.lives <= 0:
		sim.lives = GameConfig.SURVIVAL_LIVES


func step(sim: GameSimulation) -> void:
	if sim.tick > 0 and sim.tick % GameConfig.QUAKE_TICKS == 0:
		quake(sim)
	var standing := 0
	for m in sim.miners:
		if not m.out and not m.left:
			standing += 1
	if standing == 0 or (standing == 1 and sim.miners.size() > 1) or sim.tick >= sim.duration_ticks:
		finish(sim)


## Nombre de rochers créés par la secousse de ce tick.
static func quake_rocks(tick: int) -> int:
	@warning_ignore("integer_division")
	return GameConfig.QUAKE_ROCKS + GameConfig.QUAKE_ROCKS_PER_MINUTE * tick / (60 * GameConfig.TICK_RATE)


## Secousse : des cases de terre (sans mineur, créature ni structure) deviennent des rochers, tirées au sort
## avec le générateur de la partie (même résultat partout).
static func quake(sim: GameSimulation) -> void:
	var w := sim.world
	var candidates := PackedInt32Array()
	for i in w.terrain.size():
		if w.terrain[i] == Cell.Terrain.DIRT and w.obj[i] == Cell.Obj.NONE and w.structure[i] == Cell.Struct.NONE:
			candidates.append(i)
	var cells: Array[Vector2i] = []
	var count := mini(quake_rocks(sim.tick), candidates.size())
	for k in count:
		var pick := sim.rng.range_int(candidates.size())
		var i := candidates[pick]
		candidates.remove_at(pick)
		var c := w.cell_of(i)
		if sim.miner_at(c) != null or sim.creature_at(c) != null:
			continue
		w.terrain[i] = Cell.Terrain.EMPTY
		w.obj[i] = Cell.Obj.ROCK
		w.state[i] = Cell.State.IDLE
		w.timer[i] = 0
		cells.append(c)
	sim.emit("quake", {"cells": cells})


func ranking(sim: GameSimulation) -> Array[Miner]:
	var list := sim.miners.duplicate()
	list.sort_custom(func(a: Miner, b: Miner) -> bool:
		var oa := a.out or a.left
		var ob := b.out or b.left
		if oa != ob:
			return ob
		if oa and a.out_tick != b.out_tick:
			return a.out_tick > b.out_tick
		return GameMode.by_secured(a, b))
	return list


func objective_text(sim: GameSimulation, focus: Miner) -> String:
	var standing := sim.miners.filter(func(m: Miner) -> bool: return not m.out and not m.left).size()
	if focus.out:
		return Lang.tn("Survie : éliminé  ·  %d mineur encore debout", "Survie : éliminé  ·  %d mineurs encore debout",
			standing) % standing
	var left := maxi(0, sim.lives - focus.deaths)
	return (Lang.tn("Survie : %d vie", "Survie : %d vies", left) % left + "  ·  "
		+ Lang.tn("%d mineur debout", "%d mineurs debout", standing) % standing)


func result(sim: GameSimulation, focus: Miner) -> Dictionary:
	var first: Miner = ranking(sim)[0]
	var win := first == focus and not focus.out
	var sub := ""
	if sim.miners.size() == 1:
		sub = Lang.t("Tu as tenu jusqu'au bout !") if win else Lang.t("La grotte a eu raison de toi.")
	else:
		var standing := sim.miners.filter(func(m: Miner) -> bool: return not m.out and not m.left).size()
		if standing > 1:
			sub = Lang.t("Temps écoulé : %d mineurs ont tenu, %s a le meilleur score.") % [standing, GameMode.winner_name(first)]
		elif standing == 1:
			sub = Lang.t("%s est le dernier debout.") % GameMode.winner_name(first)
		else:
			sub = Lang.t("Personne n'a survécu.")
	return {"title": Lang.t("Survivant !") if win else Lang.t("Fin de la Survie"), "subtitle": sub, "win": win, "stars": 0}
