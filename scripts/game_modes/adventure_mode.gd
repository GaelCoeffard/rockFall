class_name AdventureMode
extends GameMode
## Aventure solo (CdC §10) : niveaux dessinés à la main, quota de cristaux puis sortie.
##
## - Butin compté : transporté + sécurisé (un niveau d'aventure n'a pas besoin de point d'extraction).
## - Quota atteint : la sortie (X) s'ouvre (sim.exit_open) ; y entrer termine le niveau.
## - sim.lives vies (3 par défaut) : à la mort, le butin retombe comme d'habitude et le mineur repart de son
##   départ ; sans vie, ou à la fin du chronomètre, le niveau est perdu.
## - Étoiles : 1 pour la sortie, +1 sans mourir, +1 avec au moins sim.bonus de butin (par défaut : tous les
##   cristaux du niveau).


func setup(sim: GameSimulation) -> void:
	if sim.lives <= 0:
		sim.lives = GameConfig.ADVENTURE_LIVES
	if sim.bonus <= 0:
		sim.bonus = GameMode.crystal_total(sim)
	if sim.quota <= 0:
		sim.quota = sim.bonus


static func collected(m: Miner) -> int:
	return m.carried + m.secured


func step(sim: GameSimulation) -> void:
	if not sim.exit_open:
		for m in sim.miners:
			if collected(m) >= sim.quota:
				sim.exit_open = true
				sim.emit("exit_open", {"miner": m.id})
				break
	if escaped(sim) != null or sim.miners.all(func(m: Miner) -> bool: return m.out or m.left) \
			or sim.tick >= sim.duration_ticks:
		finish(sim)


## Mineur arrivé sur la sortie ouverte, ou null.
static func escaped(sim: GameSimulation) -> Miner:
	if not sim.exit_open:
		return null
	for m in sim.miners:
		if m.alive and sim.world.terrain_at(m.cell) == Cell.Terrain.EXIT:
			return m
	return null


func ranking(sim: GameSimulation) -> Array[Miner]:
	var list := sim.miners.duplicate()
	list.sort_custom(func(a: Miner, b: Miner) -> bool:
		if collected(a) != collected(b):
			return collected(a) > collected(b)
		return a.slot < b.slot)
	return list


func objective_text(sim: GameSimulation, focus: Miner) -> String:
	var left := maxi(0, sim.lives - focus.deaths)
	var lives := "  ·  " + Lang.tn("%d vie", "%d vies", left) % left
	if sim.exit_open:
		if _show_bonus(sim):
			# porte ouverte : le prochain objectif est le butin des 3 étoiles (étoiles dessinées par HudBar)
			var got := collected(focus)
			if got >= sim.bonus:
				return Lang.t("%d / %d  ·  Sortie ouverte !") % [got, sim.bonus] + lives
			return Lang.t("%d / %d  ·  Sortie ouverte") % [got, sim.bonus] + lives
		return Lang.t("Sortie ouverte : rejoins-la !") + lives
	return Lang.t("Cristaux : %d / %d") % [collected(focus), sim.quota] + lives


## Le seuil des 3 étoiles s'affiche une fois la porte ouverte s'il dépasse le quota.
static func _show_bonus(sim: GameSimulation) -> bool:
	return sim.bonus > sim.quota


## Porte ouverte : étoiles encore possibles avec le seuil de butin (3, ou 2 après une mort), pleines une fois
## le seuil atteint.
func objective_stars(sim: GameSimulation, focus: Miner) -> Array:
	if not sim.exit_open or not _show_bonus(sim):
		return []
	var reachable := 2 + int(focus.deaths == 0)
	return [reachable if collected(focus) >= sim.bonus else 0, reachable]


## Étoiles gagnées (0 si le niveau est perdu).
static func stars(sim: GameSimulation, m: Miner) -> int:
	if escaped(sim) != m:
		return 0
	return 1 + int(m.deaths == 0) + int(collected(m) >= sim.bonus)


func result(sim: GameSimulation, focus: Miner) -> Dictionary:
	var n := stars(sim, focus)
	if n > 0:
		return {"title": Lang.t("Niveau réussi !"), "subtitle": Lang.tn("%d cristaux, %d mort", "%d cristaux, %d morts",
			focus.deaths) % [collected(focus), focus.deaths], "win": true, "stars": n}
	var why := Lang.t("Plus de vie.") if focus.out else Lang.t("Le temps est écoulé.")
	return {"title": Lang.t("Niveau perdu"), "subtitle": why, "win": false, "stars": 0}
