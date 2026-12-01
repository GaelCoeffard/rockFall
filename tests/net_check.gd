extends SceneTree
## Test de bout en bout du jeu en ligne, sur ce PC : un serveur et trois « téléphones ».
## Les joueurs sont pilotés par des bots côté téléphone (leurs commandes passent par le réseau comme
## celles d'un humain), plus un bot Difficile ajouté au salon et joué par le serveur.
## - host : crée le salon, ajoute le bot, règle 1 min, lance la partie ;
## - guest : rejoint ; au tick 300 il fausse volontairement sa copie de la partie : l'empreinte doit
##   détecter l'écart et un instantané doit le corriger ;
## - leaver : rejoint puis quitte la partie au tick 200 (son butin retombe, il disparaît).
##
##   godot --headless --path . -- --server --port=7790
##   godot --headless --path . --script res://tests/net_check.gd -- <rôle> 127.0.0.1:7790 <fichier code> [perte]
## Variables d'environnement facultatives (côté host) : RF_LEVEL (grotte), RF_MODE (mode de jeu, phase 8).
##
## host et guest écrivent l'état final (empreinte, classement) dans <fichier code>.<rôle>.log :
## les deux fichiers doivent être identiques. [perte] : part des paquets de ticks jetés (0.1 = 10 %).

var main: Node
var net: Node
var role := ""
var address := ""
var code_file := ""
var state := "connect"
var t := 0.0
var started := false
var corrupted := false
var events := 0
var leaves := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	address = args[1]
	code_file = args[2]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	net = root.get_node("Net")
	if args.size() > 3:
		net.debug_drop = float(args[3])


## Nom de classe de l'écran affiché (les classes qui utilisent l'autoload Net ne peuvent pas être
## nommées dans un script lancé avec --script : il est compilé avant l'autoload).
func _is(class_title: String) -> bool:
	return main.current != null and main.current.get_script().get_global_name() == class_title


func _process(delta: float) -> bool:
	if not started:
		started = true
		net.error_received.connect(func(e: String) -> void: print(role, " erreur : ", e))
		Prefs.set_value("server", address)
	t += delta
	if t > 150.0:
		print(role, " DÉLAI DÉPASSÉ dans l'état ", state)
		quit(1)
		return true
	match state:
		"connect":
			if not _is("MainMenu"):
				return false
			main.current.name_edit.text = role.capitalize()   # les 3 processus partagent user://prefs.cfg
			if role == "host":
				main.current.create_requested.emit()
				state = "wait_room"
			elif FileAccess.file_exists(code_file):
				var code := FileAccess.get_file_as_string(code_file).strip_edges()
				if code.length() == 4:
					main.current.join_requested.emit(code)
					state = "wait_room"
		"wait_room":
			if not net.room_code.is_empty():
				print(role, " dans le salon ", net.room_code)
				if role == "host":
					var f := FileAccess.open(code_file, FileAccess.WRITE)
					f.store_string(net.room_code)
					f.close()
				state = "lobby"
		"lobby":
			if role == "host" and net.room_players.size() == 3:
				net.add_bot(2)
				var settings := {"duration_min": 1}
				if OS.get_environment("RF_LEVEL") != "":   # grotte imposée, par exemple un niveau avec du magma
					settings["level"] = OS.get_environment("RF_LEVEL")
				if OS.get_environment("RF_MODE") != "":    # mode imposé (phase 8), par exemple survival
					settings["mode"] = OS.get_environment("RF_MODE")
				net.set_settings(settings)
				state = "starting"
			elif role != "host" and _is("GameScreen"):
				_hook()
		"starting":
			if net.room_players.size() == 4 and int(net.room_settings.get("duration_min", 0)) == 1:
				net.start_match()
				state = "wait_game"
		"wait_game":
			if _is("GameScreen"):
				_hook()
		"playing":
			var gs = main.current
			if not _is("GameScreen"):
				print(role, " ÉCHEC : plus d'écran de jeu")
				quit(1)
				return true
			var ns = gs.session
			if role == "leaver" and ns.confirmed.tick >= 200:
				print(role, " quitte la partie au tick ", ns.confirmed.tick)
				gs.quit_requested.emit()
				quit(0)
				return true
			if role == "guest" and ns.confirmed.tick >= 300 and not corrupted:
				corrupted = true
				ns.confirmed.miners[0].secured += 7   # écart volontaire
				print(role, " copie faussée au tick ", ns.confirmed.tick)
			if ns.confirmed.finished:
				_write_log(ns)
				state = "results"
				t = 0.0
		"results":
			# Le serveur ferme la partie 5 s après la fin : le salon redevient disponible.
			if not net.room_playing and t > 1.0:
				main.current.lobby_requested.emit()
				state = "back"
		"back":
			if _is("LobbyMenu"):
				print(role, " revenu au salon ", net.room_code, " OK")
				quit(0)
				return true
	return false


func _hook() -> void:
	var gs = main.current
	var ns = gs.session
	var level: int = {"host": 2, "guest": 1, "leaver": 0}[role]
	ns.local = BotController.new(level, {"host": 77, "guest": 99, "leaver": 55}[role])
	ns.stepped.connect(func(ev: Array[Dictionary]) -> void:
		for e in ev:
			if e.type == "leave":
				leaves += 1
				print(role, " départ du mineur %d au tick %d" % [e.miner, ns.confirmed.tick])
		events += ev.size())
	print(role, " partie lancée, je suis P", ns.confirmed.miner(ns.local_id).slot + 1, " sur ", ns.confirmed.miners.size())
	state = "playing"


func _write_log(ns) -> void:
	var sim: GameSimulation = ns.confirmed
	var lines := PackedStringArray()
	lines.append("tick %d empreinte %s" % [sim.tick, sim.state_hash()])
	for m in sim.mode.ranking(sim):
		lines.append("%s sécurisé %d cristaux %d morts %d parti %s" % [m.name, m.secured, m.crystals_collected, m.deaths, m.left])
	var f := FileAccess.open(code_file + "." + role + ".log", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print(role, " fin de partie : ", " | ".join(lines))
	print(role, " écarts détectés %d, instantanés %d, départs vus %d" % [ns.desyncs, ns.snapshots, leaves])
