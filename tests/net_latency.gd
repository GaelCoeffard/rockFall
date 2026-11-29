extends SceneTree
## Mesure du délai des commandes en ligne, avec un ping simulé : un serveur et un joueur dans une salle vide.
##   godot --headless --path . -- --server --port=7791
##   godot --headless --path . --script res://tests/net_latency.gd -- 127.0.0.1:7791 [retard aller en s, 0.04]
## - appuis courts : délai entre l'appui et le début du déplacement sur l'écran du joueur, et cases parcourues
##   (il en faut exactement 1) ;
## - maintiens : à l'instant où le joueur relâche, la case vers laquelle son mineur avance à l'écran est celle
##   où il doit s'arrêter ; « dépassement » = cases parcourues en plus (négatif : recul).

var TAPS := 6
const HOLDS := 8

var main: Node
var net: Node
var state := "connect"
var t := 0.0
var phase_t := 0.0
var step := 0
var mark_cell := Vector2i.ZERO
var mark_time := 0
var tap_delays: Array = []
var tap_cells: Array = []
var overshoots: Array = []
var no_prediction := false
var snaps := 0                ## sauts du mineur à l'écran (erreur de prédiction corrigée)
var last_dir: int = Cell.Dir.NONE
var prev_cell := Vector2i(-1, -1)
## Régularité de l'animation pendant les maintiens : vitesse du mineur à l'écran, image par image.
var speeds: Array[float] = []
var prev_x := -1.0
var hist: Array[String] = []
var tap_backs := 0            ## appuis courts où le mineur recule à l'écran (recalage visible)
var tap_prev_x := -1.0
var tap_backed := false
var tap_back_px: Array[int] = []  ## ampleur de chaque recul (pixels ; une case = 64)
var dumps := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	net = root.get_node("Net")
	Prefs.set_value("server", args[0])
	net.debug_latency = float(args[1]) if args.size() > 1 else 0.04
	no_prediction = "noprediction" in args
	for a in args:
		if a.begins_with("taps="):
			TAPS = int(a.trim_prefix("taps="))
	for a in args:
		if a.begins_with("jitter="):
			net.debug_jitter = float(a.trim_prefix("jitter="))


func _is(class_title: String) -> bool:
	return main.current != null and main.current.get_script().get_global_name() == class_title


func _process(delta: float) -> bool:
	t += delta
	phase_t += delta
	if t > 90.0:
		print("DÉLAI DÉPASSÉ dans l'état ", state)
		quit(1)
		return true
	match state:
		"connect":
			if _is("MainMenu"):
				main.current.create_requested.emit()
				state = "room"
		"room":
			if not net.room_code.is_empty() and not net.room_settings.is_empty():
				net.set_settings({"level": "res://data/levels/_test_open.json", "duration_min": 1})
				state = "start"
		"start":
			if str(net.room_settings.get("level", "")).ends_with("_test_open.json"):
				net.start_match()
				state = "wait"
		"wait":
			if _is("GameScreen") and main.current.session.confirmed.tick > 10:
				main.current.session.prediction = not no_prediction
				state = "taps"
				phase_t = 0.0
		"taps":
			_watch()
			_taps()
		"holds":
			_watch()
			_holds()
		"done":
			_report()
			quit(0)
			return true
	return false


func _watch() -> void:
	var c := _miner().cell
	if prev_cell.x >= 0 and c != prev_cell:
		var d := c - prev_cell
		if absi(d.x) + absi(d.y) > 1 or d != Cell.DIR_VECTORS[last_dir]:
			snaps += 1
			if OS.has_environment("LAT_DEBUG"):
				print("saut %s -> %s (dir %d, état %s, étape %d, t %.2f, biais %d)" % [prev_cell, c, last_dir, state, step, phase_t, main.current.session.bias])
	prev_cell = c


func _miner() -> Miner:
	var ns = main.current.session
	return ns.sim.miner(ns.local_id)


func _ctrl() -> LocalController:
	return main.current.controller


## Appui court vers la droite toutes les 1,2 s.
func _taps() -> void:
	var m := _miner()
	var x: float = main.current.renderer.miner_pos(m).x
	if step % 2 == 1 and tap_prev_x >= 0.0 and x < tap_prev_x - 1.0 and not tap_backed:
		tap_backed = true
		tap_backs += 1
		tap_back_px.append(roundi(tap_prev_x - x))
	if OS.has_environment("RF_DBG") and step % 2 == 1:
		var ns = main.current.session
		print("DBG x=%.1f clock=%.3f sim=%d conf=%d cell=%s mt=%d sent=%d bias=%d" % [x, ns.clock, ns.sim.tick, ns.confirmed.tick, str(m.cell), m.move_tick, ns._sent.size(), ns.bias])
	tap_prev_x = x
	if step % 2 == 0 and phase_t > 1.2:
		mark_cell = m.cell
		mark_time = Time.get_ticks_msec()
		_ctrl().set_touch_dir(Cell.Dir.RIGHT)
		last_dir = Cell.Dir.RIGHT
		tap_backed = false
		step += 1
		phase_t = 0.0
	elif step % 2 == 1:
		if phase_t > 0.03:
			_ctrl().set_touch_dir(Cell.Dir.NONE)
		if m.cell != mark_cell and tap_delays.size() < (step + 1) / 2:
			tap_delays.append(Time.get_ticks_msec() - mark_time)
		if phase_t > 1.0:
			tap_cells.append(m.cell.x - mark_cell.x)
			if OS.has_environment("LAT_DEBUG"): print("tap ", mark_cell, " -> ", m.cell, " tick ", main.current.session.sim.tick)
			step += 1
			phase_t = 0.0
			if tap_cells.size() >= TAPS:
				state = "holds"
				step = 0


## Maintien 0,7 à 1,1 s, alternativement à gauche et à droite, puis relâche.
func _holds() -> void:
	var m := _miner()
	var dir := Cell.Dir.LEFT if (step / 2) % 2 == 0 else Cell.Dir.RIGHT
	if step % 2 == 0:
		if phase_t < 0.01:
			_ctrl().set_touch_dir(dir)
			last_dir = dir
			prev_x = -1.0
		if phase_t > 0.3:
			var x: float = main.current.renderer.miner_pos(m).x
			var dt := root.get_process_delta_time()
			if prev_x >= 0.0 and dt > 0.0 and m.cell.x > 1:
				speeds.append(absf(x - prev_x) / dt)
			var ns = main.current.session
			hist.append("clock %.2f P %d C %d lat %d move_tick %d from %d cell %d x %.0f" % [ns.clock, ns.sim.tick, ns.confirmed.tick, net.latest_tick, m.move_tick, m.from_cell.x, m.cell.x, x])
			if hist.size() > 12:
				hist.pop_front()
			if OS.has_environment("LAT_DEBUG") and speeds.size() > 0 and speeds[-1] > 1000 and dumps < 3:
				dumps += 1
				print("\n".join(hist))
				print("---")
			prev_x = x
		if phase_t < 0.01:
			pass
		elif phase_t > 0.7 + 0.1 * (step / 2 % 5):
			_ctrl().set_touch_dir(Cell.Dir.NONE)
			step += 1
			phase_t = 0.0
			mark_cell = Vector2i(-99, -99)
	elif mark_cell.x == -99:
		mark_cell = m.cell   # une image après le relâchement : l'écran en a tenu compte
	elif phase_t > 1.2:
		if OS.has_environment("LAT_DEBUG"):
			print("maintien %s : relâché en %s, arrêté en %s" % [dir, mark_cell, m.cell])
		overshoots.append((m.cell.x - mark_cell.x) * (1 if dir == Cell.Dir.RIGHT else -1))
		step += 1
		phase_t = 0.0
		if overshoots.size() >= HOLDS:
			state = "done"


func _report() -> void:
	var avg := func(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0) / float(maxi(1, a.size()))
	print("ping simulé %d ms, prédiction %s (avance %d ticks)" % [int(net.debug_latency * 2000),
		"non" if no_prediction else "oui", main.current.session.predicted_ticks])
	print("appuis courts qui reculent à l'écran : %d sur %d %s" % [tap_backs, tap_cells.size(), str(tap_back_px)])
	print("appuis courts : délai %s ms (moyenne %.0f), cases %s" % [tap_delays, avg.call(tap_delays), tap_cells])
	print("maintiens : dépassement %s (moyenne %.2f case)" % [overshoots, avg.call(overshoots)])
	print("corrections de prédiction visibles : %d" % snaps)
	var expected := float(GameConfig.CELL_PIXELS * GameConfig.TICK_RATE) / GameConfig.MOVE_TICKS
	if OS.has_environment("LAT_DEBUG"):
		print("vitesses : ", speeds.slice(0, 120).map(func(v: float) -> int: return int(v)))
	var jerky := speeds.filter(func(v: float) -> bool: return v < expected * 0.5 or v > expected * 1.5).size()
	print("animation : %d images, %d saccadées (%.1f %%), vitesse attendue %d px/s" % [speeds.size(), jerky,
		100.0 * jerky / maxi(1, speeds.size()), int(expected)])
	var ok: bool = tap_cells.all(func(c): return c == 1)
	print("RESULT ", "OK" if ok else "ÉCHEC (un appui court doit faire exactement une case)")
