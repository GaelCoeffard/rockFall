class_name GravitySystem
extends RefCounted
## Chute et roulement des objets par règles discrètes (CdC §7), sans moteur physique.
##
## Balayage de bas en haut puis de gauche à droite ; un objet ne bouge qu'une fois par tick
## (GridWorld.moved_tick). Cycle d'un objet :
##   IDLE --(plus de soutien)--> PENDING_FALL --(délai de grâce)--> FALLING
##   IDLE --(posé sur un objet arrondi ou un mur, côté libre)--> PENDING_ROLL_* --(délai)--> roule puis FALLING
##   FALLING --(obstacle)--> roule aussitôt si possible, sinon IDLE
## Un mineur sous un objet immobile le retient ; un rocher ou un cristal en chute qui l'atteint le tue.
## Un support retient l'objet posé au-dessus (sa case n'est jamais libre pour un objet).
## Un objet en chute écrase aussi les créatures (cristal compris).
## Un objet en chute qui arrive sur un mur magique le traverse (MagicWallSystem.pass_through).


static func step(sim: GameSimulation) -> void:
	var w := sim.world
	for y in range(w.height - 1, -1, -1):
		for x in w.width:
			var i := y * w.width + x
			var o := w.obj[i]
			if o == Cell.Obj.NONE or w.moved_tick[i] == sim.tick or not Cell.falls(o):
				continue
			_update(sim, Vector2i(x, y))


static func _update(sim: GameSimulation, c: Vector2i) -> void:
	var w := sim.world
	var i := w.idx(c)
	match w.state[i]:
		Cell.State.IDLE:
			if sim.is_free(c + Vector2i.DOWN):
				_wait(w, i, Cell.State.PENDING_FALL, sim.fall_grace_ticks)
			else:
				var roll := _roll_dir(sim, c)
				if roll != Cell.Dir.NONE:
					_wait(w, i, Cell.State.PENDING_ROLL_LEFT if roll == Cell.Dir.LEFT else Cell.State.PENDING_ROLL_RIGHT, sim.fall_grace_ticks)
		Cell.State.PENDING_FALL:
			if not sim.is_free(c + Vector2i.DOWN):
				w.state[i] = Cell.State.IDLE   # soutien revenu (mineur, objet) : on réévalue au prochain tick
			elif _countdown(w, i):
				_fall(sim, c)
		Cell.State.PENDING_ROLL_LEFT, Cell.State.PENDING_ROLL_RIGHT:
			var wanted := Cell.Dir.LEFT if w.state[i] == Cell.State.PENDING_ROLL_LEFT else Cell.Dir.RIGHT
			if _roll_dir(sim, c) != wanted:
				w.state[i] = Cell.State.IDLE
			elif _countdown(w, i):
				_roll(sim, c, wanted)
		Cell.State.FALLING:
			if not _countdown(w, i):
				return
			var below := c + Vector2i.DOWN
			if w.is_open_for_object(below):
				_fall(sim, c)   # gère aussi le mineur atteint
			elif w.terrain_at(below) == Cell.Terrain.MAGIC_WALL and sim.magic_wall_open():
				MagicWallSystem.pass_through(sim, c)
			else:
				var roll := _roll_dir(sim, c)
				if roll != Cell.Dir.NONE:
					_roll(sim, c, roll)
				else:
					w.state[i] = Cell.State.IDLE
					w.timer[i] = 0
					sim.emit("land", {"cell": c, "obj": w.obj[i]})


static func _wait(w: GridWorld, i: int, st: int, ticks: int) -> void:
	if ticks <= 0:
		ticks = 1
	w.state[i] = st
	w.timer[i] = ticks
	# Le délai démarre à ce tick : il est décompté dès maintenant.
	_countdown(w, i)


## Décrémente le minuteur ; true quand il atteint 0.
static func _countdown(w: GridWorld, i: int) -> bool:
	if w.timer[i] > 0:
		w.timer[i] -= 1
	return w.timer[i] == 0


## Descend d'une case. Un rocher ou un cristal qui atteint un mineur le tue (sauf invulnérable :
## l'objet s'arrête sur lui).
static func _fall(sim: GameSimulation, c: Vector2i) -> void:
	var w := sim.world
	var below := c + Vector2i.DOWN
	var o := w.obj_at(c)
	var victim := sim.miner_at(below)
	if victim != null:
		if victim.invulnerable > 0:
			if victim.shield > 0:
				sim.emit("shield_block", {"miner": victim.id, "cell": victim.cell, "cause": "rock"})
			w.state[w.idx(c)] = Cell.State.IDLE
			w.timer[w.idx(c)] = 0
			return
	var creature := sim.creature_at(below)
	# L'objet prend la case d'abord : le butin et les cristaux du papillon tombent autour.
	w.move_object(c, below, sim.tick)
	var j := w.idx(below)
	w.state[j] = Cell.State.FALLING
	w.timer[j] = sim.fall_ticks
	sim.emit("obj_move", {"from": c, "to": below, "obj": o, "ticks": sim.fall_ticks})
	if victim != null:
		SpawnSystem.kill(sim, victim, "rock" if o == Cell.Obj.ROCK else "crystal")
	if creature != null:
		CreatureSystem.destroy(sim, creature, "crushed")


static func _roll(sim: GameSimulation, c: Vector2i, dir: int) -> void:
	var w := sim.world
	var side := c + Cell.DIR_VECTORS[dir]
	var o := w.obj_at(c)
	w.move_object(c, side, sim.tick)
	var j := w.idx(side)
	w.state[j] = Cell.State.FALLING
	w.timer[j] = sim.fall_ticks
	sim.emit("obj_move", {"from": c, "to": side, "obj": o, "ticks": sim.fall_ticks, "roll": true})


## Direction de roulement possible depuis c : objet arrondi immobile ou mur (normal ou fissuré) dessous,
## case latérale et diagonale inférieure libres. La gauche est prioritaire (règle déterministe, CdC §7).
static func _roll_dir(sim: GameSimulation, c: Vector2i) -> int:
	var w := sim.world
	var below := c + Vector2i.DOWN
	var on_object := Cell.is_rounded(w.obj_at(below)) and w.state_at(below) != Cell.State.FALLING
	if not on_object and not Cell.is_rounded_terrain(w.terrain_at(below)):
		return Cell.Dir.NONE
	for dir in [Cell.Dir.LEFT, Cell.Dir.RIGHT]:
		var side := c + Cell.DIR_VECTORS[dir]
		if sim.is_free(side) and sim.is_free(side + Vector2i.DOWN):
			return dir
	return Cell.Dir.NONE
