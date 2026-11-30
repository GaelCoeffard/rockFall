extends SceneTree
## Profilage (phase 7) : une partie à 4 bots Difficile sur la plus grande grotte générée, avec rendu et éclairage,
## pendant quelques secondes ; mesure les images/s, les images lentes et le coût du script par image.
## godot --path . --script res://tests/perf_check.gd -- [secondes, 20 par défaut] [img/s : 60 ou 30] [lumières : 1 ou 0]
## (avec fenêtre : il faut le rendu GPU). Sur téléphone, le réglage « Compteur » donne les mêmes mesures en jeu.

var _main: Node
var _frame := 0
var _seconds := 20.0
var _target_fps := 60
var _start_us := 0
var _last_us := 0
var _deltas: Array[float] = []
var _cpu_ms := 0.0
var _gpu_ms := 0.0
var _lights := true
var _saved_fps: Variant
var _saved_lights: Variant


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_seconds = float(args[0])
	if args.size() > 1:
		_target_fps = int(args[1])
	if args.size() > 2:
		_lights = args[2] != "0"
	_saved_fps = Settings.get_value("fps")
	_saved_lights = Settings.get_value("lights")
	Prefs.set_value("set_fps", _target_fps)
	Prefs.set_value("set_lights", _lights)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		var players := []
		for i in 4:
			players.append({"id": -(i + 1), "name": "Bot %d" % i, "bot": 2})
		_main.start_game({"level": "gen:large", "duration_ticks": 6000, "seed": 11, "players": players})
		return false
	if _frame < 30:   # chargement et premières images ignorés
		return false
	var now := Time.get_ticks_usec()
	if _start_us == 0:
		_start_us = now
		_last_us = now
		return false
	_deltas.append((now - _last_us) / 1000.0)
	_last_us = now
	_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) 		+ RenderingServer.get_frame_setup_time_cpu()
	_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	if (now - _start_us) / 1e6 >= _seconds:
		_report()
		return true
	return false


func _report() -> void:
	Prefs.set_value("set_fps", _saved_fps)
	Prefs.set_value("set_lights", _saved_lights)
	var n := _deltas.size()
	var total := 0.0
	for d in _deltas:
		total += d
	var sorted := _deltas.duplicate()
	sorted.sort()
	var budget := 1000.0 / _target_fps
	var slow := _deltas.filter(func(d: float) -> bool: return d > budget * 1.5).size()
	var sim: GameSimulation = _main.current.session.sim
	print("grotte %d × %d, 4 bots Difficile, éclairage %s, cible %d img/s" % [sim.world.width, sim.world.height,
		"oui" if _main.current.lights != null else "non", _target_fps])
	print("%d images en %.1f s : %.1f img/s en moyenne" % [n, total / 1000.0, n / (total / 1000.0)])
	print("image médiane %.2f ms, 95e centile %.2f ms, pire %.2f ms ; images lentes (> %.0f ms) : %d (%.1f %%)" % [
		sorted[n / 2], sorted[int(n * 0.95)], sorted[n - 1], budget * 1.5, slow, 100.0 * slow / n])
	print("rendu : %.2f ms CPU, %.2f ms GPU par image en moyenne ; %d dessins ; mémoire %d Mo" % [_cpu_ms / n, _gpu_ms / n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
	var ok := n / (total / 1000.0) >= _target_fps * 0.9
	print("RESULT %s" % ("OK" if ok else "LENT"))
	quit(0 if ok else 1)
