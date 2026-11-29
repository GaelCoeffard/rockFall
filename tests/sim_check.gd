extends SceneTree
## Vérifications sans affichage (comme tests/sim_check.gd de VoltRiders).
## godot --headless --path . --script res://tests/sim_check.gd
## Phase 0 : cohérence des réglages. Les tests de la simulation s'ajoutent ici à partir de la phase 1.

var _failures := 0


func _init() -> void:
	_check_config()
	print("RESULT ", "OK" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("ÉCHEC : ", message)


func _check_config() -> void:
	_expect(GameConfig.TICK_RATE % GameConfig.MOVE_TICKS == 0, "le mineur doit faire un nombre entier de cases par seconde")
	_expect(GameConfig.TICK_RATE / GameConfig.MOVE_TICKS == 5, "vitesse initiale du mineur : 5 cases/s (CdC §6)")
	_expect(GameConfig.RUSH_DURATION_TICKS == 6000, "Ruée : 5 minutes à 20 ticks/s")
	_expect(GameConfig.PLAYER_COLORS.size() == GameConfig.MAX_PLAYERS, "une couleur par joueur")
	_expect(GameConfig.CRYSTAL_VALUES.values() == [1, 3, 5, 10, 25], "valeurs des cristaux (CdC §8)")
	_expect(GameConfig.DEFAULT_PORT == 7780, "port réservé à RockFall sur le VPS")
	print("config : OK")
