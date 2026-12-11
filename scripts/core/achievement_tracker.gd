class_name AchievementTracker
extends RefCounted
## Suivi des succès pendant une partie (07/12) : lit les événements de la simulation, du point de vue du joueur
## local, et met à jour Achievements. Ne touche jamais à la simulation (rien ne change en ligne : la partie
## reste identique sur le serveur et sur chaque téléphone).
##
## Hors ligne : GameScreen lui passe les événements de chaque tick. En ligne : ceux de la copie confirmée
## (NetSession.confirmed_stepped), jamais ceux de la prédiction, qui peuvent être corrigés.
##
## Attribution : une explosion porte son poseur (owner), un rocher non. Une créature écrasée par un rocher
## ne compte donc pour le joueur que s'il est seul dans la grotte (Aventure, Tutoriel, éditeur).

var me_id := 0
var online := false
var editor := false            ## partie de test de l'éditeur : pas de succès de résultat de niveau
var _sim: GameSimulation
var _creature_kills := 0       ## créatures tuées par le joueur pendant la partie (Pacifiste)
var _rock_above := false       ## un rocher est tombé juste au-dessus du joueur (Funambule)
var _had_creatures := false
var _rock_kills := {}          ## case d'un objet en chute -> créatures déjà écrasées par lui (Coup double)
var _done := false


func _init(sim: GameSimulation, p_me_id: int, p_online := false, p_editor := false) -> void:
	_sim = sim
	me_id = p_me_id
	online = p_online
	editor = p_editor
	_had_creatures = not sim.creatures.is_empty()
	Achievements.note_day()


func _me() -> Miner:
	return _sim.miner(me_id) if _sim != null else null


func _solo() -> bool:
	return _sim.miners.size() == 1


## Événements d'un tick (déjà appliqués à la simulation).
func on_events(events: Array) -> void:
	var me := _me()
	if me == null or _done:
		return
	var explosions: Array[Dictionary] = []
	var pushed := {}           ## cases où un rocher vient d'être poussé (case de départ)
	for e: Dictionary in events:
		var mine := int(e.get("miner", 0)) == me_id
		match e.type:
			"game_over":
				finish()
				return
			"collect":
				if mine:
					Achievements.add("crystals")
			"move":
				if mine:
					Achievements.add("moves")
					if pushed.has(e.to):
						Achievements.add("pushes")
					_check_close_call(e.from, e.to)
			"obj_move":
				if e.get("push", false):
					pushed[e.from] = true
				else:
					_follow_rock(e)
			"land":
				_rock_kills.erase(e.cell)
				_check_saved_by_prop(e.cell, int(e.obj))
			"death":
				if mine and (e.cause == "rock" or e.cause == "crystal"):
					Achievements.add("crushed")
				if int(e.get("killer", 0)) == me_id and not mine and e.cause == "explosion":
					Achievements.unlock("low_blow")
			"support_placed":
				if mine:
					Achievements.add("supports")
			"creature_death":
				_on_creature_death(e, explosions)
			"magma_cool":
				Achievements.unlock("firefighter")
				if me.alive:
					for c: Vector2i in e.cells:
						if (c - me.cell).length_squared() == 1:
							Achievements.unlock("living_wall")
							break
			"magma_harden":
				Achievements.unlock("too_late")
			"magic_pass":
				if int(e.obj) == Cell.Obj.ROCK and not e.get("destroyed", false):
					Achievements.add("magic")
			"explosion":
				explosions.append(e)
				if int(e.owner) == me_id and e.get("source", "dynamite") == "dynamite":
					Achievements.add("tnt")
			"shield_block":
				if mine:
					Achievements.unlock("protected")
			"drill":
				if mine:
					Achievements.add("drill_cells", (e.cells as Array).size())
					Achievements.add_to_set("gadgets_used", "drill")
			"magnet":
				if mine:
					Achievements.add("magnet_crystals", int(e.count))
					Achievements.add_to_set("gadgets_used", "magnet")
			"shield":
				if mine:
					Achievements.add_to_set("gadgets_used", "shield")
			"teleport":
				if mine:
					Achievements.add("teleports")
					Achievements.add_to_set("gadgets_used", "teleport")
			"pickup":
				if mine and int(e.obj) == Cell.Obj.GADGET_ITEM:
					Achievements.add("crates")
	_check_chain(explosions)
	_check_falls(me)


## Ça passe de justesse : le joueur s'écarte sur le côté alors qu'un objet tombe déjà juste au-dessus de lui
## (fuir vers le bas devant le rocher ne compte pas).
func _check_close_call(from: Vector2i, to: Vector2i) -> void:
	if to.y != from.y:
		return
	var w := _sim.world
	var above := from + Vector2i.UP
	if w.in_bounds(above) and w.state_at(above) == Cell.State.FALLING and Cell.falls(w.obj_at(above)):
		Achievements.unlock("close_call")


## Sauvé par l'étai : un objet qui tombait s'arrête sur un étai, et le joueur est dessous (dans l'étai ou
## juste sous lui).
func _check_saved_by_prop(cell: Vector2i, obj: int) -> void:
	var me := _me()
	if not me.alive or not (obj == Cell.Obj.ROCK or Cell.is_crystal(obj)):
		return
	var prop := cell + Vector2i.DOWN
	if _sim.world.structure_at(prop) == Cell.Struct.SUPPORT and (me.cell == prop or me.cell == prop + Vector2i.DOWN):
		Achievements.unlock("saved_by_prop")


## Suit un objet en chute de case en case (Coup double : deux créatures écrasées par le même rocher).
func _follow_rock(e: Dictionary) -> void:
	if _rock_kills.has(e.from):
		_rock_kills[e.to] = _rock_kills[e.from]
		_rock_kills.erase(e.from)


func _on_creature_death(e: Dictionary, explosions: Array[Dictionary]) -> void:
	var cause: String = e.cause
	var by_me := false
	if cause == "explosion":
		for x in explosions:
			var d: Vector2i = (e.cell as Vector2i) - (x.cell as Vector2i)
			if int(x.owner) == me_id and maxi(absi(d.x), absi(d.y)) <= int(x.radius):
				by_me = true
	elif cause == "crushed":
		by_me = _solo()
	elif cause == "drill":
		by_me = int(e.get("owner", 0)) == me_id
	if not by_me:
		return
	_creature_kills += 1
	Achievements.add("creatures")
	if int(e.kind) == Cell.Creature.BUTTERFLY:
		Achievements.add("butterflies")
	if cause == "crushed":
		if int(e.kind) == Cell.Creature.BEETLE:
			Achievements.unlock("beetle_crusher")
		var n := int(_rock_kills.get(e.cell, 0)) + 1
		_rock_kills[e.cell] = n
		if n >= 2:
			Achievements.unlock("double")


## Réaction en chaîne : deux explosions au même tick, l'une dans le rayon de l'autre, dont une à moi.
func _check_chain(explosions: Array[Dictionary]) -> void:
	if explosions.size() < 2:
		return
	var mine := explosions.any(func(x: Dictionary) -> bool: return int(x.owner) == me_id)
	if not mine:
		return
	for i in explosions.size():
		for j in range(i + 1, explosions.size()):
			var d: Vector2i = (explosions[i].cell as Vector2i) - (explosions[j].cell as Vector2i)
			if maxi(absi(d.x), absi(d.y)) <= int(explosions[i].radius):
				Achievements.unlock("chain")
				return


## Rochers en chute : avalanche (combien en même temps) et Funambule (un rocher juste au-dessus du joueur).
func _check_falls(me: Miner) -> void:
	var w := _sim.world
	if me.alive:
		var above := me.cell + Vector2i.UP
		if w.in_bounds(above) and w.state_at(above) == Cell.State.FALLING and Cell.falls(w.obj_at(above)):
			_rock_above = true
	var n := 0
	for i in w.obj.size():
		if w.obj[i] == Cell.Obj.ROCK and w.state[i] == Cell.State.FALLING:
			n += 1
	if n >= 2:
		Achievements.best("best_avalanche", n)


## Fin de la partie (événement game_over) : succès de résultat, puis enregistrement. Sans effet la 2e fois.
func finish() -> void:
	if _done:
		return
	_done = true
	var me := _me()
	if me == null or not _sim.finished:
		Achievements.save()
		return
	var outcome := _sim.mode.result(_sim, me)
	if online:
		_finish_online(outcome, me)
	elif _sim.mode_id == "adventure":
		_finish_level(outcome, me)
	Achievements.save()


func _finish_level(outcome: Dictionary, me: Miner) -> void:
	var win := bool(outcome.get("win", false)) and int(outcome.get("stars", 0)) > 0
	if editor:
		if win:
			Achievements.unlock("tested")
		return
	Achievements.streak(int(outcome.get("stars", 0)) >= 3)
	if not win:
		return
	var got := AdventureMode.collected(me)
	if GameMode.crystal_total(_sim) == 0:
		Achievements.unlock("sweep")
	if _sim.quota > 0 and got * 2 >= _sim.quota * 3:
		Achievements.unlock("greedy")
	if got == _sim.quota:
		Achievements.unlock("exact")
	if not _rock_above:
		Achievements.unlock("tightrope")
	if _had_creatures and _creature_kills == 0:
		Achievements.unlock("pacifist")
	var left := _sim.duration_ticks - _sim.tick
	if _sim.tick < 30 * GameConfig.TICK_RATE:
		Achievements.unlock("lightning")
	if left * 4 > _sim.duration_ticks * 3:
		Achievements.unlock("on_time")
	if left < 3 * GameConfig.TICK_RATE:
		Achievements.unlock("cold_sweat")
	if me.deaths == 0:
		Achievements.add("deathless_wins")


func _finish_online(outcome: Dictionary, _me_miner: Miner) -> void:
	Achievements.add("online_games")
	if bool(outcome.get("win", false)) and _sim.miners.size() >= 2:
		Achievements.add("online_wins")
	var humans := _sim.miners.filter(func(m: Miner) -> bool: return not m.name.begins_with("Bot"))
	if humans.size() >= 4:
		Achievements.unlock("teammate")
	if _sim.miners.size() >= 2 and _sim.miners.all(func(m: Miner) -> bool: return m.deaths == 0):
		Achievements.unlock("sharing")
