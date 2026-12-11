class_name GameMode
extends RefCounted
## Règles propres à un mode de jeu (CdC §10) : la simulation de base ne change pas d'un mode à l'autre.
## Un mode ne garde aucun état à lui : tout ce qu'il décide se lit dans la simulation (mineurs, tick,
## exit_open…). Le hash, les instantanés et le rejeu en ligne restent donc valables pour tous les modes.


## Mode d'après son identifiant (GameConfig.MODE_NAMES) ; Ruée vers les cristaux par défaut.
static func create(id: String) -> GameMode:
	match id:
		"race":
			return ExtractionRaceMode.new()
		"survival":
			return SurvivalMode.new()
		"expedition":
			return ExpeditionMode.new()
		"adventure":
			return AdventureMode.new()
	return CrystalRushMode.new()


## Appelé une fois à la fin de la création de la simulation (réglages par défaut du mode).
func setup(_sim: GameSimulation) -> void:
	pass


func step(_sim: GameSimulation) -> void:
	pass


## Temps restant en ticks (-1 si le mode n'a pas de chronomètre).
func remaining_ticks(sim: GameSimulation) -> int:
	return maxi(0, sim.duration_ticks - sim.tick)


## Classement : mineurs du premier au dernier.
func ranking(sim: GameSimulation) -> Array[Miner]:
	return sim.miners.duplicate()


## Objectif affiché sous le bandeau ("" : rien).
func objective_text(_sim: GameSimulation, _focus: Miner) -> String:
	return ""


## Étoiles dessinées devant l'objectif : [pleines, total] ([] : aucune). Aventure : seuil des 3 étoiles.
func objective_stars(_sim: GameSimulation, _focus: Miner) -> Array:
	return []


## Fin de partie, du point de vue du joueur suivi : {title, subtitle, win (bool), stars (0-3, Aventure)}.
func result(_sim: GameSimulation, _focus: Miner) -> Dictionary:
	return {"title": Lang.t("Fin de la partie"), "subtitle": "", "win": true, "stars": 0}


## Termine la partie (au même tick partout) avec le classement du mode.
func finish(sim: GameSimulation) -> void:
	if sim.finished:
		return
	sim.finished = true
	var order: Array = []
	for m in ranking(sim):
		order.append(m.id)
	sim.emit("game_over", {"ranking": order})


## Classement de la Ruée : score sécurisé, puis celui qui l'a atteint le plus tôt, puis la place.
static func by_secured(a: Miner, b: Miner) -> bool:
	if a.secured != b.secured:
		return a.secured > b.secured
	if a.secured_tick != b.secured_tick:
		return a.secured_tick < b.secured_tick
	return a.slot < b.slot


## Valeur totale des cristaux posés dans la grotte.
static func crystal_total(sim: GameSimulation) -> int:
	var total := 0
	for o in sim.world.obj:
		if Cell.is_crystal(o):
			total += Cell.crystal_value(o)
	return total


## Nom de la place d'un mineur (le pseudo d'un humain, « P2 » pour un bot).
static func winner_name(m: Miner) -> String:
	return "P%d" % (m.slot + 1) if m.name.begins_with("Bot") else m.name
