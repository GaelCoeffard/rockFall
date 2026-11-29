class_name RoomMatch
extends RefCounted
## Serveur : partie en cours dans un salon. Fait tourner GameSimulation à 20 ticks par seconde avec
## les commandes des joueurs (RemoteController) et des bots (BotController, joués par le serveur),
## garde l'historique des ticks (NetFrame) pour les renvoyer à un téléphone qui en a manqué.

const HISTORY := 600           ## ticks gardés (30 s)
const LINGER_TICKS := 100      ## après la fin : 5 s pour que les téléphones reçoivent les derniers ticks

var id := 0                    ## numéro de partie (0..255), pour ignorer les paquets d'une partie précédente
var settings: Dictionary       ## {level, duration_ticks, seed}
var sim: GameSimulation
var players: Array             ## [{id, name, bot, slot}] dans l'ordre des places
var ctrls := {}                ## id -> MinerController
var history := {}              ## tick -> NetFrame
var finished_tick := -1
var _leaves: Array = []
var _linger := 0


func _init(p_id: int, p_settings: Dictionary, p_players: Array) -> void:
	id = p_id
	settings = p_settings
	players = p_players
	var world := LevelData.load_world(str(settings.level))
	if world == null:
		return   # sim reste null : Net refuse de lancer la partie
	sim = GameSimulation.new(world, players, int(settings.seed), {"duration_ticks": int(settings.duration_ticks)})
	for i in players.size():
		var p: Dictionary = players[i]
		if int(p.bot) < 0:
			ctrls[p.id] = RemoteController.new()
		else:
			ctrls[p.id] = BotController.new(int(p.bot), int(settings.seed) * 31 + i)


func push_input(peer_id: int, seq: int, data: PackedByteArray) -> void:
	var c = ctrls.get(peer_id)
	if c is RemoteController:
		(c as RemoteController).push(seq, data)


## Le joueur quitte la partie : appliqué au prochain tick, sur le serveur comme sur les téléphones.
func leave(peer_id: int) -> void:
	if sim.miner(peer_id) != null and not peer_id in _leaves:
		_leaves.append(peer_id)


## Avance d'un tick et renvoie le tick à diffuser.
func step() -> PackedByteArray:
	var leaves := _leaves
	_leaves = []
	for pid in leaves:
		sim.leave(pid)
	var inputs := {}
	for m in sim.miners:
		if not m.left:
			inputs[m.id] = (ctrls[m.id] as MinerController).get_input(sim, m)
	sim.step(inputs)
	if sim.finished and finished_tick < 0:
		finished_tick = sim.tick
	var frame := NetFrame.encode(sim, inputs, leaves, sim.tick % NetFrame.HASH_EVERY == 0 or sim.finished)
	history[sim.tick] = frame
	history.erase(sim.tick - HISTORY)
	return frame


## Après la fin, la partie reste ouverte LINGER_TICKS (renvoi des derniers ticks), puis se ferme.
func linger() -> bool:
	_linger += 1
	return _linger >= LINGER_TICKS


## Paquet des ticks [from, to] : [partie u8][dernier tick u32][nombre u8] puis [taille u8][tick]…
func packet(from: int, to: int) -> PackedByteArray:
	var last := finished_tick if finished_tick >= 0 else sim.tick
	from = maxi(from, last - HISTORY + 1)
	to = mini(to, last)
	var frames: Array[PackedByteArray] = []
	for t in range(maxi(from, 1), to + 1):
		if history.has(t):
			frames.append(history[t])
	var buf := StreamPeerBuffer.new()
	buf.put_u8(id)
	buf.put_u32(to)
	buf.put_u8(frames.size())
	for f in frames:
		buf.put_u8(f.size())
		buf.put_data(f)
	return buf.data_array


## Instantané complet pour resynchroniser un téléphone.
func snapshot() -> PackedByteArray:
	return var_to_bytes(sim.export_state())


func free_controllers() -> void:
	for c in ctrls.values():
		(c as Node).free()
	ctrls.clear()
