extends Node
## Réseau (autoload « Net ») : le même script sert de client et de serveur, comme dans VoltRiders.
##
## Serveur dédié : lancer le projet avec « -- --server » (option --port=7780), ou un export
## « Dedicated Server ». Il gère les salons (code à 4 lettres), fait tourner la partie de chaque salon
## (GameSimulation, seul juge) et fait jouer les bots.
##
## Partie en ligne : chaque téléphone envoie sa commande brute (MinerInput, 1 octet) à chaque tick ;
## le serveur diffuse à chaque tick les commandes appliquées à tous les mineurs (NetFrame), et chaque
## téléphone rejoue la partie sur sa propre copie de GameSimulation (NetSession). Une empreinte de l'état,
## jointe une fois par seconde, détecte un écart ; le téléphone demande alors un instantané complet.
##
## Identifiants : joueurs humains = id réseau (> 0), bots = id négatifs (-1, -2…).
## Attention : rpc_id() avec un id négatif signifie « tout le monde sauf », d'où _humans().

signal connected
signal connection_failed
signal disconnected
signal room_joined(code: String)
signal room_state_changed
signal error_received(text: String)
signal match_started(config: Dictionary)
signal match_ended
signal snapshot_received(data: Dictionary)
signal server_status_changed

const CODE_CHARS := "ABCDEFGHJKMNPQRSTUVWXYZ"
const CODE_LENGTH := 4
const CHANNELS := 2               ## 0 : messages fiables, 1 : ticks de la partie et commandes
const FRAME_REDUNDANCY := 5       ## chaque paquet du serveur répète les 5 derniers ticks
const INPUT_REDUNDANCY := 8       ## chaque paquet du téléphone répète ses 8 dernières commandes
const MAX_RESEND := 120
const MIN_PLAYERS := 1
const DURATIONS := [1, 2, 3, 5, 8]   ## minutes acceptées par le serveur (1 : tests)

## Version du protocole réseau : À INCRÉMENTER à chaque modification des RPC ou des règles partagées
## (net.gd, net_frame.gd, simulation, game_config.gd…). Client et serveur doivent avoir la même.
## La vérification passe par des paquets bruts (send_bytes), indépendants des RPC.
const PROTOCOL_VERSION := 15   # 15 : la foreuse perce tous les murs sauf le bord et tue les créatures ; 14 : erreurs du serveur envoyées en gabarit + valeurs, traduites par le client ; 13 : « Creuser » ramasse le cristal regardé ; 12 : tenue avec le corps (homme/femme), look jusqu'à 65535 ; 11 : le scarabée détruit explose en 3 × 3 ; 10 : le mineur bloque le magma ; 9 : caisses à gadget imposé ; 8 : les objets roulent sur les murs ; 7 : mur magique ; 6 : phase 8 (modes, gadgets spéciaux, créatures, chapeaux)
const HANDSHAKE_PREFIX := "ROCKFALL "
const HANDSHAKE_TIMEOUT := 4.0

var is_server := false
var current_address := ""         ## client : serveur demandé lors de la dernière connexion
var server_status := Lang.mark("non connecté")   ## affiché traduit (Lang.t) par les menus
var _verified := false
var _handshake_token := 0
var _verified_peers := {}         ## serveur : peers dont la version a été vérifiée

# État côté client
var room_code := ""
var room_players: Array = []      ## [{id, name, bot}] — bot = niveau, ou -1 pour un humain
var room_host := 0
var room_settings: Dictionary = {}
var room_playing := false
# Partie en cours (client)
var match_id := -1
var latest_tick := 0              ## dernier tick reçu du serveur
var _frames := {}                 ## tick -> NetFrame reçu, pas encore joué
var _played := 0
var _input_seq := -1
var _input_hist := PackedByteArray()
var _target_hist := PackedInt32Array()
var acks := {}                    ## tick -> [appliquée, reçue, tick de réception] (numéros de mes commandes)
var debug_drop := 0.0             ## tests : part des paquets de ticks jetés à la réception
var debug_latency := 0.0          ## tests : retard ajouté dans chaque sens, en secondes (ping = 2 ×)
var debug_jitter := 0.0           ## tests : retard supplémentaire aléatoire (0 à debug_jitter s), comme un vrai réseau
var _delayed: Array = []          ## tests : [heure, Callable] en attente

# État côté serveur
var _rooms: Dictionary = {}       ## code -> room
var _peer_room: Dictionary = {}   ## peer_id -> code
var _next_match := 0


func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--server" in args or OS.has_feature("dedicated_server"):
		var port := GameConfig.DEFAULT_PORT
		for a in args:
			if a.begins_with("--port="):
				port = int(a.trim_prefix("--port="))
		_start_server(port)
		return
	set_physics_process(false)
	set_process(false)
	multiplayer.connected_to_server.connect(_on_transport_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	(multiplayer as SceneMultiplayer).peer_packet.connect(_on_packet)


# ================================================================ VÉRIFICATION DE VERSION

func _send_text(id: int, text: String) -> void:
	(multiplayer as SceneMultiplayer).send_bytes(text.to_utf8_buffer(), id)


## ENet jette d'office une partie des paquets « non fiables » dès que le ping varie (régulation de débit).
## Nos paquets font quelques octets : on la désactive, sinon des commandes et des ticks se perdent par
## rafales (le mineur continue alors sur sa lancée côté serveur).
static func _no_throttle(peer: ENetPacketPeer) -> void:
	if peer != null:
		peer.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)


func _on_transport_connected() -> void:
	_no_throttle((multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1))
	_verified = false
	_handshake_token += 1
	var token := _handshake_token
	_send_text(1, HANDSHAKE_PREFIX + str(PROTOCOL_VERSION))
	get_tree().create_timer(HANDSHAKE_TIMEOUT).timeout.connect(func() -> void:
		if token == _handshake_token and not _verified and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			_fail_handshake(Lang.t("Le serveur ne répond pas à la vérification de version : ce n'est sans doute pas "
					+ "un serveur RockFall, ou il est trop ancien.")))


func _on_packet(id: int, packet: PackedByteArray) -> void:
	var msg := packet.get_string_from_utf8()
	if is_server:
		if not msg.begins_with(HANDSHAKE_PREFIX):
			return
		var version := int(msg.trim_prefix(HANDSHAKE_PREFIX))
		if version == PROTOCOL_VERSION:
			_verified_peers[id] = true
			_send_text(id, "OK %d %s" % [PROTOCOL_VERSION, app_version()])
		else:
			_log("peer %d refusé : version %d (serveur %d)" % [id, version, PROTOCOL_VERSION])
			_send_text(id, "BAD %d %s" % [PROTOCOL_VERSION, app_version()])
			get_tree().create_timer(1.0).timeout.connect(func() -> void:
				if id in multiplayer.get_peers():
					multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	var parts := msg.split(" ")
	var server_protocol := int(parts[1]) if parts.size() > 1 else PROTOCOL_VERSION
	var server_app := parts[2] if parts.size() > 2 else "?"
	if parts[0] == "OK":
		_verified = true
		_set_server_status(Lang.t("v%s (protocole %d)") % [server_app, server_protocol])
		connected.emit()
	elif parts[0] == "BAD":
		var fix := Lang.t("Mets l'application à jour.") if server_protocol > PROTOCOL_VERSION else Lang.t("Il faut mettre le serveur à jour.")
		_fail_handshake(Lang.t("Version incompatible (application %d, serveur %d). %s") % [PROTOCOL_VERSION, server_protocol, fix])


func _fail_handshake(text: String) -> void:
	disconnect_from_server()
	_set_server_status(Lang.t("version incompatible"))
	error_received.emit(text)


func app_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "?"))


func _set_server_status(text: String) -> void:
	server_status = text
	server_status_changed.emit()


# ================================================================ CLIENT

func is_connected_to_server() -> bool:
	var peer := multiplayer.multiplayer_peer
	return _verified and peer is ENetMultiplayerPeer \
			and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Adresse « hôte » ou « hôte:port » -> [hôte, port] ; port 0 si l'adresse est invalide.
static func parse_address(address: String) -> Array:
	var host := address.strip_edges()
	var port := GameConfig.DEFAULT_PORT
	var colon := host.rfind(":")
	if colon > 0 and host.count(":") == 1:
		port = int(host.substr(colon + 1))
		host = host.substr(0, colon)
	if host.is_empty() or port <= 0 or port > 65535:
		return [host, 0]
	return [host, port]


func connect_to_server(address: String) -> Error:
	disconnect_from_server()
	var hp := parse_address(address)
	if int(hp[1]) == 0:
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(hp[0], hp[1], CHANNELS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	current_address = address.strip_edges()
	_set_server_status(Lang.t("connexion…"))
	return OK


func disconnect_from_server() -> void:
	_verified = false
	_handshake_token += 1
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear_room()


func _clear_room() -> void:
	room_code = ""
	room_players = []
	room_host = 0
	room_settings = {}
	room_playing = false
	_clear_match()


func _clear_match() -> void:
	match_id = -1
	_frames = {}
	latest_tick = 0
	_played = 0
	_input_seq = -1
	_input_hist = PackedByteArray()
	_target_hist = PackedInt32Array()
	acks = {}


func _on_connection_failed() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_set_server_status("injoignable")
	connection_failed.emit()


func _on_server_disconnected() -> void:
	_verified = false
	_set_server_status(Lang.t("déconnecté"))
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_clear_room()
	disconnected.emit()


## Ping vers le serveur, en ms (plus le retard simulé des tests).
func rtt_ms() -> float:
	var rtt := 0.0
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null and peer.get_peer(1) != null:
		rtt = peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	return rtt + debug_latency * 2000.0


func my_id() -> int:
	return multiplayer.get_unique_id()


func is_host() -> bool:
	return room_host != 0 and room_host == my_id()


## look : tenue choisie (code MinerSkins : corps * 256 + costume * 8 + couvre-chef), montrée aux autres joueurs.
func create_room(player_name: String, look := 0) -> void:
	_srv_create_room.rpc_id(1, player_name, look)


func join_room(code: String, player_name: String, look := 0) -> void:
	_srv_join_room.rpc_id(1, code, player_name, look)


func leave_room() -> void:
	if is_connected_to_server():
		_srv_leave_room.rpc_id(1)
	_clear_room()


## Réglages du salon (hôte) : {level, duration_min, mode, quota}
func set_settings(settings: Dictionary) -> void:
	_srv_set_settings.rpc_id(1, settings)


func add_bot(level: int) -> void:
	_srv_add_bot.rpc_id(1, level)


func remove_bot(bot_id: int) -> void:
	_srv_remove_bot.rpc_id(1, bot_id)


func start_match() -> void:
	_srv_start_match.rpc_id(1)


## Hôte : arrête la partie, tout le monde revient au salon.
func end_match() -> void:
	if is_connected_to_server():
		_srv_end_match.rpc_id(1)


## Commande brute du joueur (envoyée dès qu'elle change, et au moins 20 fois par seconde), à appliquer au
## tick target. Renvoie son numéro, ou -1 si elle n'est pas partie.
func send_input(inp: MinerInput, target: int) -> int:
	if not is_connected_to_server() or match_id < 0:
		return -1
	_input_seq += 1
	_input_hist.append(inp.encode())
	_target_hist.append(target)
	if _input_hist.size() > INPUT_REDUNDANCY:
		_input_hist = _input_hist.slice(_input_hist.size() - INPUT_REDUNDANCY)
		_target_hist = _target_hist.slice(_target_hist.size() - INPUT_REDUNDANCY)
	var send := _srv_input.rpc_id.bind(1, match_id, _input_seq, _input_hist.duplicate(), _target_hist.duplicate())
	if debug_latency > 0.0 or debug_jitter > 0.0:
		_delay(send)
	else:
		send.call()
	return _input_seq


## Tests : exécute action après debug_latency secondes (simule le trajet sur le réseau).
func _delay(action: Callable) -> void:
	var at := Time.get_ticks_msec() + int((debug_latency + randf() * debug_jitter) * 1000.0)
	if not _delayed.is_empty():
		at = maxi(at, int(_delayed[-1][0]))   # l'ordre d'arrivée est conservé
	_delayed.append([at, action])
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	while not _delayed.is_empty() and int(_delayed[0][0]) <= now:
		var c: Callable = _delayed.pop_front()[1]
		c.call()


func has_frame(tick: int) -> bool:
	return _frames.has(tick)


func take_frame(tick: int) -> PackedByteArray:
	var f: PackedByteArray = _frames.get(tick, PackedByteArray())
	if not f.is_empty():
		_frames.erase(tick)
		_played = tick
	return f


## Des ticks manquent (paquets perdus au-delà de la redondance) : le serveur les renvoie.
func request_frames(from_tick: int) -> void:
	if is_connected_to_server() and match_id >= 0:
		_srv_frames.rpc_id(1, match_id, from_tick)


## La copie locale s'est écartée du serveur : demande l'état complet.
func request_snapshot() -> void:
	if is_connected_to_server() and match_id >= 0:
		_srv_snapshot.rpc_id(1, match_id)


## Après un instantané : les ticks déjà inclus dedans sont oubliés.
func skip_to(tick: int) -> void:
	_played = maxi(_played, tick)
	for t in _frames.keys():
		if t <= tick:
			_frames.erase(t)


@rpc("authority", "call_remote", "reliable")
func _cl_room_joined(code: String) -> void:
	room_code = code
	room_joined.emit(code)


@rpc("authority", "call_remote", "reliable")
func _cl_room_state(players: Array, host: int, settings: Dictionary, playing: bool) -> void:
	room_players = players
	room_host = host
	room_settings = settings
	room_playing = playing
	room_state_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _cl_error(text: String, values: Array) -> void:
	var msg := Lang.t(text)
	error_received.emit(msg % values if not values.is_empty() else msg)


@rpc("authority", "call_remote", "reliable")
func _cl_match_started(id: int, settings: Dictionary, players: Array) -> void:
	_clear_match()
	match_id = id
	room_playing = true
	match_started.emit({
		"online": true, "level": settings.level, "duration_ticks": settings.duration_ticks,
		"seed": settings.seed, "players": players, "local_id": my_id(),
		"mode": settings.get("mode", "rush"), "quota": settings.get("quota", 0),
	})


@rpc("authority", "call_remote", "reliable")
func _cl_match_ended(id: int) -> void:
	if id != match_id:
		return
	_clear_match()
	room_playing = false
	match_ended.emit()


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _cl_frames(packet: PackedByteArray) -> void:
	if debug_drop > 0.0 and randf() < debug_drop:
		return
	if debug_latency > 0.0 or debug_jitter > 0.0:
		_delay(_store_frames.bind(packet))
	else:
		_store_frames(packet)


@rpc("authority", "call_remote", "reliable")
func _cl_frames_resent(packet: PackedByteArray) -> void:
	_store_frames(packet)


@rpc("authority", "call_remote", "reliable")
func _cl_snapshot(id: int, data: PackedByteArray) -> void:
	if id != match_id:
		return
	var d = bytes_to_var(data)
	if d is Dictionary:
		snapshot_received.emit(d)


func _store_frames(packet: PackedByteArray) -> void:
	if packet.size() < 6:
		return
	var buf := StreamPeerBuffer.new()
	buf.data_array = packet
	if buf.get_u8() != match_id:
		return
	var last := buf.get_u32()
	var count := buf.get_u8()
	for i in count:
		if buf.get_available_bytes() < 1:
			return
		var n := buf.get_u8()
		var t := last - count + 1 + i
		var data := buf.get_data(n)
		if data[0] != OK:
			return
		if t > _played and not _frames.has(t):
			_frames[t] = data[1]
	if buf.get_available_bytes() >= 12:
		var a := [buf.get_u32(), buf.get_u32(), buf.get_u32()]
		if a[0] != 0xFFFFFFFF and a[1] != 0xFFFFFFFF and last > _played:
			acks[last] = a
	latest_tick = maxi(latest_tick, last)


# ================================================================ SERVEUR

func _start_server(port: int) -> void:
	is_server = true
	Engine.max_fps = GameConfig.TICK_RATE * 2   # sinon le serveur headless tourne à 100 % d'un cœur
	Engine.physics_ticks_per_second = GameConfig.TICK_RATE
	Engine.max_physics_steps_per_frame = 8
	(multiplayer as SceneMultiplayer).server_relay = false
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 128, CHANNELS)
	if err != OK:
		push_error("Impossible d'ouvrir le port %d (erreur %d)" % [port, err])
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_no_throttle(peer.get_peer(id))
		_log("connexion %d" % id))
	multiplayer.peer_disconnected.connect(_on_peer_left)
	(multiplayer as SceneMultiplayer).peer_packet.connect(_on_packet)
	_log("Serveur RockFall démarré sur le port UDP %d (protocole %d)" % [port, PROTOCOL_VERSION])


func _log(text: String) -> void:
	print("[%s] %s" % [Time.get_datetime_string_from_system(), text])


func _on_peer_left(id: int) -> void:
	_log("déconnexion %d" % id)
	_verified_peers.erase(id)
	_leave_room(id)


## Un tick de toutes les parties en cours (20 par seconde).
func _physics_process(_delta: float) -> void:
	if not is_server:
		return
	for code in _rooms.keys():
		var room: Dictionary = _rooms[code]
		var m: RoomMatch = room.match
		if m == null:
			continue
		if m.finished_tick < 0:
			m.step()
		elif m.linger():
			_end_match(room)
			continue
		var last := m.finished_tick if m.finished_tick >= 0 else m.sim.tick
		for p in _humans(room):
			_cl_frames.rpc_id(p, m.packet(last - FRAME_REDUNDANCY + 1, last, p))
		if _humans(room).filter(func(p: int) -> bool: return m.sim.miner(p) != null).is_empty():
			_end_match(room)


func _new_code() -> String:
	while true:
		var code := ""
		for i in CODE_LENGTH:
			code += CODE_CHARS[randi() % CODE_CHARS.length()]
		if not _rooms.has(code):
			return code
	return ""


func _clean_name(raw: String, room: Dictionary) -> String:
	var n := raw.strip_edges().substr(0, 16)
	if n.is_empty():
		n = "Mineur"
	if room.is_empty():
		return n
	var names: Dictionary = room.names
	var base := n
	var k := 2
	while n in names.values():
		n = "%s %d" % [base, k]
		k += 1
	return n


func _room_of(id: int) -> Dictionary:
	var code: String = _peer_room.get(id, "")
	return _rooms.get(code, {})


## Joueurs humains encore connectés (jamais d'id négatif : voir l'en-tête).
func _humans(room: Dictionary) -> Array:
	var peers := multiplayer.get_peers()
	return room.players.filter(func(p: int) -> bool: return p > 0 and p in peers)


func _players_info(room: Dictionary) -> Array:
	var info := []
	for p in room.players:
		info.append({"id": p, "name": room.names[p], "bot": room.bots.get(p, -1), "look": room.looks.get(p, 0)})
	return info


func _broadcast_state(room: Dictionary) -> void:
	var info := _players_info(room)
	for p in _humans(room):
		_cl_room_state.rpc_id(p, info, room.host, room.settings, room.match != null)


func _host_room(id: int) -> Dictionary:
	var room := _room_of(id)
	if room.is_empty() or room.host != id or room.match != null:
		return {}
	return room


## Grottes proposées : les grottes générées d'abord, puis les fichiers de data/levels ; ceux dont le nom
## commence par « _ » servent aux tests (cachés des menus).
func level_paths(include_hidden := false) -> Array:
	var out := []
	var dir := DirAccess.open("res://data/levels")
	if dir != null:
		for f in dir.get_files():
			var file := f.trim_suffix(".remap")
			if file.ends_with(".json") and (include_hidden or not file.begins_with("_")):
				out.append("res://data/levels/" + file)
	out.sort()
	return LevelData.generated_levels() + out + LevelData.series_files()


@rpc("any_peer", "call_remote", "reliable")
func _srv_create_room(player_name: String, look: int) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _verified_peers.has(id):
		return
	_leave_room(id)
	var code := _new_code()
	var levels := level_paths()
	var room := {
		"code": code,
		"host": id,
		"players": [id],     # ordre des places P1..P4
		"names": {id: _clean_name(player_name, {})},
		"looks": {id: clampi(look, 0, 65535)},
		"bots": {},          # bot_id -> niveau
		"next_bot": -1,
		"settings": {"level": levels[0] if not levels.is_empty() else "", "duration_min": 5, "mode": "rush",
			"quota": GameConfig.RACE_QUOTA},
		"match": null,       # RoomMatch pendant une partie
	}
	_rooms[code] = room
	_peer_room[id] = code
	_log("salon %s créé par %s" % [code, room.names[id]])
	_cl_room_joined.rpc_id(id, code)
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "reliable")
func _srv_join_room(code: String, player_name: String, look: int) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _verified_peers.has(id):
		return
	code = code.strip_edges().to_upper()
	if not _rooms.has(code):
		_cl_error.rpc_id(id, "Salon %s introuvable.", [code])
		return
	var room: Dictionary = _rooms[code]
	if room.match != null:
		_cl_error.rpc_id(id, "Une partie est en cours dans ce salon. Réessaie quand elle sera finie.", [])
		return
	if room.players.size() >= GameConfig.MAX_PLAYERS:
		_cl_error.rpc_id(id, "Salon complet.", [])
		return
	_leave_room(id)
	room.names[id] = _clean_name(player_name, room)
	room.looks[id] = clampi(look, 0, 65535)
	room.players.append(id)
	_peer_room[id] = code
	_cl_room_joined.rpc_id(id, code)
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "reliable")
func _srv_leave_room() -> void:
	if is_server:
		_leave_room(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _srv_set_settings(settings: Dictionary) -> void:
	if not is_server:
		return
	var room := _host_room(multiplayer.get_remote_sender_id())
	if room.is_empty():
		return
	var level := str(settings.get("level", room.settings.level))
	var minutes := int(settings.get("duration_min", room.settings.duration_min))
	if level in level_paths(true):
		room.settings.level = level
	if minutes in DURATIONS:
		room.settings.duration_min = minutes
	var mode := str(settings.get("mode", room.settings.mode))
	if mode in GameConfig.MODES:
		room.settings.mode = mode
	var quota := int(settings.get("quota", room.settings.quota))
	if quota in GameConfig.RACE_QUOTAS:
		room.settings.quota = quota
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "reliable")
func _srv_add_bot(level: int) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	var room := _host_room(id)
	if room.is_empty():
		return
	if room.players.size() >= GameConfig.MAX_PLAYERS:
		_cl_error.rpc_id(id, "Salon complet.", [])
		return
	var bid: int = room.next_bot
	room.next_bot = bid - 1
	level = clampi(level, 0, BotController.LEVEL_NAMES.size() - 1)
	room.bots[bid] = level
	room.names[bid] = _clean_name("Bot " + BotController.LEVEL_NAMES[level], room)
	room.players.append(bid)
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "reliable")
func _srv_remove_bot(bot_id: int) -> void:
	if not is_server:
		return
	var room := _host_room(multiplayer.get_remote_sender_id())
	if room.is_empty() or not room.bots.has(bot_id):
		return
	room.bots.erase(bot_id)
	room.names.erase(bot_id)
	room.players.erase(bot_id)
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "reliable")
func _srv_start_match() -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	var room := _host_room(id)
	if room.is_empty():
		return
	if room.players.size() < MIN_PLAYERS or str(room.settings.level).is_empty():
		_cl_error.rpc_id(id, "Impossible de lancer la partie.", [])
		return
	var players := []
	for i in room.players.size():
		var p: int = room.players[i]
		players.append({"id": p, "name": room.names[p], "bot": room.bots.get(p, -1), "slot": i,
			"look": room.looks.get(p, 0)})
	var settings := {
		"level": room.settings.level,
		"duration_ticks": int(room.settings.duration_min) * 60 * GameConfig.TICK_RATE,
		"mode": room.settings.mode,
		# Course : quota choisi ; autres modes : valeur par défaut du mode (0).
		"quota": int(room.settings.quota) if room.settings.mode == "race" else 0,
		"seed": randi() & 0x7FFFFFFF,
	}
	_next_match = (_next_match + 1) % 256
	var m := RoomMatch.new(_next_match, settings, players)
	if m.sim == null or m.sim.world.spawns.size() < players.size():
		m.free_controllers()
		_cl_error.rpc_id(id, "Grotte illisible, ou pas assez de départs pour %d joueurs.", [players.size()])
		return
	room.match = m
	_log("salon %s : partie lancée (%d mineurs dont %d bots)" % [room.code, players.size(), room.bots.size()])
	for p in _humans(room):
		_cl_match_started.rpc_id(p, _next_match, settings, players)
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "reliable")
func _srv_end_match() -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	var room := _room_of(id)
	if not room.is_empty() and room.host == id and room.match != null:
		_end_match(room)


func _end_match(room: Dictionary) -> void:
	var m: RoomMatch = room.match
	if m == null:
		return
	room.match = null
	m.free_controllers()
	_log("salon %s : fin de partie au tick %d" % [room.code, m.sim.tick])
	for p in _humans(room):
		_cl_match_ended.rpc_id(p, m.id)
	_broadcast_state(room)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _srv_input(id: int, seq: int, data: PackedByteArray, targets: PackedInt32Array) -> void:
	if not is_server or data.size() > INPUT_REDUNDANCY or targets.size() != data.size():
		return
	var peer := multiplayer.get_remote_sender_id()
	var room := _room_of(peer)
	if room.is_empty() or room.match == null or (room.match as RoomMatch).id != id:
		return
	(room.match as RoomMatch).push_input(peer, seq, data, targets)


@rpc("any_peer", "call_remote", "reliable")
func _srv_frames(id: int, from_tick: int) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	var room := _room_of(peer)
	var m: RoomMatch = room.get("match")
	if m == null or m.id != id:
		return
	_cl_frames_resent.rpc_id(peer, m.packet(from_tick, from_tick + MAX_RESEND - 1, peer))


@rpc("any_peer", "call_remote", "reliable")
func _srv_snapshot(id: int) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	var room := _room_of(peer)
	var m: RoomMatch = room.get("match")
	if m == null or m.id != id:
		return
	_log("salon %s : instantané envoyé à %d (tick %d)" % [room.code, peer, m.sim.tick])
	_cl_snapshot.rpc_id(peer, m.id, m.snapshot())


func _leave_room(id: int) -> void:
	var room := _room_of(id)
	if room.is_empty():
		return
	if room.match != null:
		(room.match as RoomMatch).leave(id)
	room.players.erase(id)
	_peer_room.erase(id)
	var humans: Array = room.players.filter(func(p: int) -> bool: return p > 0)
	if humans.is_empty():
		if room.match != null:
			(room.match as RoomMatch).free_controllers()
			room.match = null
		_rooms.erase(room.code)
		_log("salon %s fermé" % room.code)
		return
	if room.host == id:
		room.host = humans[0]
	_broadcast_state(room)


## Erreurs envoyées par le serveur (_cl_error) : gabarit français + valeurs, traduits par le client.
## Pour l'outil d'extraction (tools/i18n_extract.gd).
static func _i18n() -> void:
	Lang.mark("Salon %s introuvable.")
	Lang.mark("Une partie est en cours dans ce salon. Réessaie quand elle sera finie.")
	Lang.mark("Salon complet.")
	Lang.mark("Impossible de lancer la partie.")
	Lang.mark("Grotte illisible, ou pas assez de départs pour %d joueurs.")
