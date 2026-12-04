extends SceneTree
## Effets sonores : lance une partie hors ligne dans une grotte à magma et vérifie que les événements du joueur
## local déclenchent le bon son, que l'ambiance magma suit la distance à la coulée, et que la victoire baisse la
## musique. godot --headless --path . --script res://tests/sfx_check.gd

const LEVEL := "res://data/levels/series/coulee_1.json"

var _main: Node
var _frame := 0
var _fails := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_main.start_game({"level": LEVEL, "duration_ticks": 6000, "seed": 3,
			"players": [{"id": 1, "name": "Gaël", "bot": -1}]})
	elif _frame == 10:
		_check_events()
	elif _frame == 20:
		_check_magma()
	elif _frame == 200:
		var sfx: SfxPlayer = SfxPlayer.instance
		_expect(sfx._magma.volume_db > -30.0, "ambiance magma audible près de la coulée (%.1f dB)" % sfx._magma.volume_db)
		var screen = _main.current
		screen.focus.cell = Vector2i(1, 1)
		var w: GridWorld = screen.session.sim.world
		for i in w.terrain.size():
			if w.terrain[i] == Cell.Terrain.MAGMA and w.cell_of(i).distance_to(Vector2(1, 1)) < 9:
				_fail("magma trop près du coin pour le test")
	elif _frame == 400:
		var sfx: SfxPlayer = SfxPlayer.instance
		_expect(not sfx._magma.playing, "ambiance magma coupée loin de la coulée")
		var screen = _main.current
		screen.session.sim.duration_ticks = screen.session.sim.tick + 1
	elif _frame == 430:
		_expect(SfxPlayer.instance._ui != null, "lecteur UI prêt")
		_expect(_last_played(SfxPlayer.instance) == "level_win", "victoire -> level_win (obtenu %s)" % _last_played(SfxPlayer.instance))
		_expect(MusicPlayer.instance._player.volume_db < -5.0, "musique baissée pendant le jingle")
	elif _frame == 440:
		print("sfx_check : %s" % ("OK" if _fails == 0 else "%d échec(s)" % _fails))
		quit(_fails)
	return false


func _check_events() -> void:
	var screen = _main.current
	var me: Miner = screen.controller.miner
	var sfx: SfxPlayer = SfxPlayer.instance
	_expect(sfx != null, "SfxPlayer créé par main.gd")
	var cases := [
		[{"type": "collect", "miner": me.id, "cell": me.cell, "obj": Cell.Obj.SAPPHIRE, "value": 1}, "collect_crystal"],
		[{"type": "collect", "miner": me.id, "cell": me.cell, "obj": Cell.Obj.SUN_CRYSTAL, "value": 5}, "collect_big"],
		[{"type": "death", "miner": me.id, "cell": me.cell, "cause": "rock", "killer": 0, "lost": 0}, "player_dead"],
		[{"type": "exit_open", "miner": me.id}, "door_opens"],
		[{"type": "secure", "miner": me.id, "cell": me.cell, "amount": 3}, "secure"],
		[{"type": "dig", "miner": me.id, "cell": me.cell}, "dig"],
		[{"type": "explosion", "cell": me.cell + Vector2i(3, 0), "radius": 1, "owner": me.id}, "explosion"],
		[{"type": "land", "cell": me.cell + Vector2i(0, -2), "obj": Cell.Obj.ROCK}, "rock_land"],
		[{"type": "pickup", "miner": me.id, "cell": me.cell, "obj": Cell.Obj.DYNAMITE_ITEM, "gadget": 0}, "crate_open"],
		[{"type": "teleport", "miner": me.id, "from": me.cell, "cell": me.cell}, "teleport"],
		[{"type": "magic_wall_on", "cell": me.cell, "cells": [], "end": 0}, "magic_wall_on"],
	]
	for c: Array in cases:
		var events: Array[Dictionary] = [c[0]]
		screen._on_stepped(events)
		_expect(_last_played(sfx) == c[1] or _last_played(sfx).begins_with(str(c[1]) + "_"), "%s -> %s (obtenu %s)" % [c[0].type, c[1], _last_played(sfx)])
	# Un rocher qui tombe à l'autre bout de la grotte : pas de son.
	var far_before := _playing(sfx)
	var far: Array[Dictionary] = [{"type": "land", "cell": me.cell + Vector2i(40, 40), "obj": Cell.Obj.ROCK}]
	screen._on_stepped(far)
	_expect(_playing(sfx) == far_before, "rocher lointain silencieux")
	# Un autre mineur qui ramasse : pas de son.
	var before := _playing(sfx)
	var other: Array[Dictionary] = [{"type": "collect", "miner": me.id + 50, "cell": me.cell, "obj": Cell.Obj.RUBY, "value": 1}]
	screen._on_stepped(other)
	_expect(_playing(sfx) == before, "ramassage d'un autre mineur silencieux")
	# Rafale de ramassages : au plus MAX_SAME voix pour le même son.
	for i in 10:
		var burst: Array[Dictionary] = [{"type": "collect", "miner": me.id, "cell": me.cell, "obj": Cell.Obj.SAPPHIRE, "value": 1}]
		screen._on_stepped(burst)
	var same := 0
	for p in sfx._voices:
		if p.playing and p.stream.resource_path.ends_with("collect_crystal.ogg"):
			same += 1
	_expect(same <= SfxPlayer.MAX_SAME, "rafale limitée à %d voix (obtenu %d)" % [SfxPlayer.MAX_SAME, same])


func _check_magma() -> void:
	var screen = _main.current
	var w: GridWorld = screen.session.sim.world
	for i in w.terrain.size():
		if w.terrain[i] == Cell.Terrain.MAGMA:
			screen.focus.cell = w.cell_of(i) + Vector2i(0, -1)
			return
	_fail("pas de magma dans " + LEVEL)


func _last_played(sfx: SfxPlayer) -> String:
	var best: AudioStreamPlayer = null
	for p in sfx._voices:
		if p.playing and (best == null or p.get_playback_position() <= best.get_playback_position()):
			best = p
	return "" if best == null else best.stream.resource_path.get_file().get_basename()


func _playing(sfx: SfxPlayer) -> int:
	var n := 0
	for p in sfx._voices:
		if p.playing:
			n += 1
	return n


func _expect(ok: bool, what: String) -> void:
	if ok:
		print("  ok  ", what)
	else:
		_fail(what)


func _fail(what: String) -> void:
	_fails += 1
	print("  ÉCHEC  ", what)
