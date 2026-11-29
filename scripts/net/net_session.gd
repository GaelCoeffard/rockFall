class_name NetSession
extends GameSession
## Partie en ligne côté téléphone. Remplace la boucle hors ligne de GameSession :
## - envoie la commande brute du joueur au serveur 20 fois par seconde (LocalController -> Net.send_input) ;
## - rejoue sur la copie locale de GameSimulation les ticks reçus du serveur, avec une petite réserve
##   de 2 ticks pour absorber les irrégularités du réseau, et rattrape si elle grossit ;
## - compare l'empreinte jointe une fois par seconde et, en cas d'écart, demande un instantané complet.
## L'affichage reste le même : il lit sim et alpha comme hors ligne.

const BUFFER_MIN := 1         ## ticks d'avance attendus avant de repartir après une attente
const BUFFER_MAX := 4         ## au-delà, on joue plus vite pour rattraper
const MAX_STEPS_ONLINE := 8   ## ticks joués au plus par image
const RESEND_DELAY := 0.25    ## s entre deux demandes de renvoi
const SNAPSHOT_DELAY := 2.0   ## s entre deux demandes d'instantané

var local_id := 0
var local: Object             ## LocalController (take_raw_input), ou un bot pour les tests (get_input)
var desyncs := 0              ## écarts détectés (et corrigés par instantané)
var snapshots := 0
var _send_acc := 0.0
var _waiting := true
var _resend_t := 0.0
var _snapshot_t := 0.0


func setup_online(p_sim: GameSimulation, p_local_id: int, p_local: Object) -> void:
	sim = p_sim
	local_id = p_local_id
	local = p_local
	if not Net.snapshot_received.is_connected(_on_snapshot):
		Net.snapshot_received.connect(_on_snapshot)


func _process(delta: float) -> void:
	if sim == null:
		return
	_send_inputs(delta)
	_snapshot_t -= delta
	_acc += delta
	var steps := 0
	while steps < MAX_STEPS_ONLINE and Net.has_frame(sim.tick + 1):
		var ahead := Net.latest_tick - sim.tick
		if _waiting and ahead < BUFFER_MIN:
			break
		_waiting = false
		if _acc >= GameConfig.TICK_DT:
			_acc -= GameConfig.TICK_DT
		elif ahead <= BUFFER_MAX:
			break
		_apply(Net.take_frame(sim.tick + 1))
		steps += 1
	if not Net.has_frame(sim.tick + 1):
		_acc = minf(_acc, GameConfig.TICK_DT)
		_waiting = true
		_resend_t -= delta
		if Net.latest_tick > sim.tick + 1 and _resend_t <= 0.0:
			_resend_t = RESEND_DELAY
			Net.request_frames(sim.tick + 1)
	alpha = clampf(_acc / GameConfig.TICK_DT, 0.0, 1.0)


func _send_inputs(delta: float) -> void:
	var me := sim.miner(local_id)
	if local == null or me == null or sim.finished:
		return
	_send_acc += delta
	var n := 0
	while _send_acc >= GameConfig.TICK_DT and n < 4:
		_send_acc -= GameConfig.TICK_DT
		n += 1
		if local.has_method("take_raw_input"):
			Net.send_input(local.take_raw_input())
		else:
			Net.send_input(local.get_input(sim, me))
	if n == 4:
		_send_acc = 0.0


func _apply(data: PackedByteArray) -> void:
	var f := NetFrame.decode(sim, data)
	if f.is_empty():
		push_warning("tick %d illisible" % (sim.tick + 1))
		f = {"inputs": {}, "leaves": [], "hash": -1}
	for id in f.leaves:
		sim.leave(id)
	sim.step(f.inputs)
	if int(f.hash) >= 0 and int(f.hash) != NetFrame.short_hash(sim):
		desyncs += 1
		if _snapshot_t <= 0.0:
			_snapshot_t = SNAPSHOT_DELAY
			push_warning("écart avec le serveur au tick %d : instantané demandé" % sim.tick)
			Net.request_snapshot()
	if not sim.events.is_empty():
		stepped.emit(sim.events.duplicate())


func _on_snapshot(d: Dictionary) -> void:
	if sim == null or int(d.get("tick", -1)) < sim.tick - 600:
		return
	var was_finished := sim.finished
	sim.import_state(d)
	Net.skip_to(sim.tick)
	snapshots += 1
	_snapshot_t = 0.0
	if sim.finished and not was_finished:
		sim.emit("game_over", {})
		stepped.emit(sim.events.duplicate())


## Ticks reçus d'avance (affichage de test).
func lag() -> int:
	return Net.latest_tick - sim.tick
