class_name NetSession
extends GameSession
## Partie en ligne côté téléphone. Remplace la boucle hors ligne de GameSession :
## - envoie la commande brute du joueur au serveur dès qu'elle change, et au moins 20 fois par seconde
##   (LocalController -> Net.send_input) : un appui ou un relâchement part à l'image même ;
## - rejoue sur la copie « confirmée » de GameSimulation (confirmed) les ticks reçus du serveur, au plus
##   près du dernier reçu (réserve visée : 1 tick) ;
## - compare l'empreinte jointe une fois par seconde et, en cas d'écart, demande un instantané complet ;
## - PRÉDICTION : l'écran montre sim, une copie de confirmed avancée de quelques ticks jusqu'au tick où
##   le serveur appliquera la commande envoyée maintenant (≈ ping + réserve). Le mineur du joueur y obéit
##   donc tout de suite ; les autres mineurs gardent leur dernière direction connue. sim est recalculée
##   depuis confirmed à chaque tick reçu et à chaque nouvelle commande : une erreur de prédiction se
##   corrige seule, sans jamais toucher à confirmed (seule copie comparée au serveur).
## - HORLOGE D'AFFICHAGE : le temps affiché avance régulièrement avec l'horloge du téléphone, et non au
##   rythme irrégulier d'arrivée des paquets ; il est seulement ralenti ou accéléré de quelques % pour rester
##   calé sur le tick visé. sim est avancée jusqu'au tick entier de cette horloge, et alpha en est la
##   fraction : l'animation est aussi fluide que hors ligne.
## L'affichage lit sim et alpha comme hors ligne.

const MAX_STEPS_ONLINE := 40  ## ticks confirmés joués au plus par image
const CLOCK_GAIN := 0.15      ## correction de vitesse de l'horloge par tick d'écart (lissé)
const CLOCK_MAX_RATE := 0.12  ## vitesse de l'horloge : ±12 % au plus
const CLOCK_SNAP := 6.0       ## écart (ticks) au-delà duquel l'horloge saute directement
const MAX_PREDICT := 12       ## ticks prédits au plus (600 ms)
const RESEND_DELAY := 0.25    ## s entre deux demandes de renvoi
const SNAPSHOT_DELAY := 2.0   ## s entre deux demandes d'instantané

var confirmed: GameSimulation ## copie rejouée à l'identique du serveur
var local_id := 0
var local: Object             ## LocalController (take_raw_input), ou un bot pour les tests (get_input)
var prediction := true
var desyncs := 0              ## écarts détectés (et corrigés par instantané)
var snapshots := 0
var predicted_ticks := 0      ## avance de la prédiction au dernier calcul
var _send_acc := 0.0
var _last_sent_dir: int = Cell.Dir.NONE
var clock := -1.0            ## temps affiché, en ticks (fractionnaire)
var _clock_err := 0.0         ## écart lissé entre l'horloge et le tick visé
var _built := -1              ## tick d'horloge pour lequel sim a été calculée
var _resend_t := 0.0
var _snapshot_t := 0.0
var _sent: Array = []         ## [tick visé, MinerInput] des commandes brutes pas encore confirmées
var _last_inputs := {}        ## id -> dernière commande confirmée (prédiction des autres mineurs)
var _confirmed_events: Array[Dictionary] = []   ## événements de confirmed pas encore affichés
var _emitted_tick := 0        ## dernier tick prédit dont les événements ont été transmis à l'affichage
var _emitted_sigs := {}       ## tick -> {signature: true} des événements prédits déjà affichés
var _dirty := false
var _resolver: RemoteController
## Calage de la prédiction : on note le tick visé par chaque nouvel appui, puis le tick où le serveur
## l'a réellement appliqué ; l'écart moyen corrige le tick visé suivant (ping irrégulier, arrondis).
var _press_targets: Array = []  ## [tick visé, direction] des appuis envoyés, pas encore confirmés
var _offsets: Array[int] = []
var bias := 0


## p_sim : la copie confirmée ; p_view : une autre GameSimulation identique (même niveau, mêmes joueurs),
## affichée et prédite.
func setup_online(p_sim: GameSimulation, p_view: GameSimulation, p_local_id: int, p_local: Object) -> void:
	confirmed = p_sim
	sim = p_view
	local_id = p_local_id
	local = p_local
	_resolver = RemoteController.new()
	add_child(_resolver)
	if not Net.snapshot_received.is_connected(_on_snapshot):
		Net.snapshot_received.connect(_on_snapshot)


func _process(delta: float) -> void:
	if confirmed == null:
		return
	_send_inputs(delta)
	_snapshot_t -= delta
	# Copie confirmée : tous les ticks reçus, dans l'ordre, sans attendre (l'affichage ne dépend plus d'elle).
	var steps := 0
	while steps < MAX_STEPS_ONLINE and Net.has_frame(confirmed.tick + 1):
		_apply(Net.take_frame(confirmed.tick + 1))
		steps += 1
	if not Net.has_frame(confirmed.tick + 1):
		_resend_t -= delta
		if Net.latest_tick > confirmed.tick + 1 and _resend_t <= 0.0:
			_resend_t = RESEND_DELAY
			Net.request_frames(confirmed.tick + 1)
	_advance_clock(delta)
	var want := int(floor(clock))
	if want != _built or _dirty:
		_dirty = false
		_rebuild(want)
	alpha = clampf(clock - float(sim.tick), 0.0, 1.0) if not confirmed.finished else 1.0


## Horloge d'affichage : avance au rythme réel, légèrement corrigée vers le tick visé.
func _advance_clock(delta: float) -> void:
	if confirmed.finished:
		clock = float(confirmed.tick)
		return
	var ideal := float(_target_tick()) if prediction else float(confirmed.tick)
	if clock < 0.0 or absf(ideal - clock) > CLOCK_SNAP:
		clock = ideal
		_clock_err = 0.0
		return
	_clock_err = lerpf(_clock_err, ideal - clock, clampf(delta * 2.0, 0.0, 1.0))
	var rate := 1.0 + clampf(_clock_err * CLOCK_GAIN, -CLOCK_MAX_RATE, CLOCK_MAX_RATE)
	clock += delta * GameConfig.TICK_RATE * rate
	# Jamais en arrière de la copie confirmée, ni trop loin devant.
	clock = clampf(clock, float(confirmed.tick), float(confirmed.tick + MAX_PREDICT) + 0.999)


## Tick du serveur où arrivera une commande envoyée maintenant.
func _target_tick() -> int:
	return Net.latest_tick + int(ceil(Net.rtt_ms() / (GameConfig.TICK_DT * 1000.0))) + 1 + bias


func _send_inputs(delta: float) -> void:
	var me := confirmed.miner(local_id)
	if local == null or me == null or confirmed.finished:
		return
	_send_acc += delta
	if local is LocalController:
		# Envoi immédiat de tout changement ; sinon une commande par tick pour garder le rythme.
		var lc := local as LocalController
		var news := lc.has_news(_last_sent_dir)
		if news or _send_acc >= GameConfig.TICK_DT:
			_send_acc = 0.0
			var inp := lc.take_raw_input()
			_last_sent_dir = inp.dir if not inp.press else lc.held_dir()
			Net.send_input(inp)
			_sent.append([_target_tick(), inp])
			if inp.press:
				_press_targets.append([_target_tick(), inp.dir])
			if news:
				_dirty = true
		return
	var n := 0
	while _send_acc >= GameConfig.TICK_DT and n < 4:
		_send_acc -= GameConfig.TICK_DT
		n += 1
		var inp: MinerInput = local.get_input(confirmed, me)
		Net.send_input(inp)
		_sent.append([_target_tick(), inp])
	if n == 4:
		_send_acc = 0.0


func _apply(data: PackedByteArray) -> void:
	var f := NetFrame.decode(confirmed, data)
	if f.is_empty():
		push_warning("tick %d illisible" % (confirmed.tick + 1))
		f = {"inputs": {}, "leaves": [], "hash": -1}
	for id in f.leaves:
		confirmed.leave(id)
	var before: MinerInput = _last_inputs.get(local_id)
	confirmed.step(f.inputs)
	_last_inputs = f.inputs
	_calibrate(before, f.inputs.get(local_id))
	if int(f.hash) >= 0 and int(f.hash) != NetFrame.short_hash(confirmed):
		desyncs += 1
		if _snapshot_t <= 0.0:
			_snapshot_t = SNAPSHOT_DELAY
			push_warning("écart avec le serveur au tick %d : instantané demandé" % confirmed.tick)
			Net.request_snapshot()
	# Événements confirmés : on n'affiche que ceux que la prédiction n'a pas déjà montrés
	# (départ d'un joueur, action d'un autre mineur, erreur de prédiction…).
	var shown: Dictionary = _emitted_sigs.get(confirmed.tick, {})
	for e in confirmed.events:
		if not shown.has(_sig(e, confirmed.tick)):
			_confirmed_events.append(e)
	for t in _emitted_sigs.keys():
		if t <= confirmed.tick:
			_emitted_sigs.erase(t)
	_dirty = true


static func _sig(e: Dictionary, tick: int) -> String:
	return "%s|%s|%s|%s|%d" % [e.type, e.get("cell", ""), e.get("to", ""), e.get("miner", ""), tick]


## Un appui vient d'être appliqué par le serveur (direction NONE -> d) : écart avec le tick visé.
func _calibrate(before: MinerInput, now: MinerInput) -> void:
	while not _press_targets.is_empty() and int(_press_targets[0][0]) < confirmed.tick - 20:
		_press_targets.pop_front()   # appui perdu de vue (fusionné, mineur mort…)
	if now == null or before == null or before.dir != Cell.Dir.NONE or now.dir == Cell.Dir.NONE:
		return
	for i in _press_targets.size():
		if int(_press_targets[i][1]) == now.dir:
			_offsets.append(confirmed.tick - int(_press_targets[i][0]))
			_press_targets = _press_targets.slice(i + 1)
			if _offsets.size() > 8:
				_offsets.pop_front()
			var sum := 0
			for o in _offsets:
				sum += o
			bias = clampi(bias + roundi(float(sum) / _offsets.size()), -4, 6) if absi(sum) * 2 >= _offsets.size() else bias
			if absi(sum) * 2 >= _offsets.size():
				_offsets.clear()
			return


## Recalcule sim : copie de confirmed, puis ticks prédits jusqu'au tick want de l'horloge d'affichage.
func _rebuild(want: int) -> void:
	_built = want
	var out: Array[Dictionary] = []
	var game_over := false
	for e in _confirmed_events:
		if e.type == "game_over":
			game_over = true
		out.append(e)
	_confirmed_events.clear()
	_emitted_tick = maxi(_emitted_tick, confirmed.tick)
	sim.import_state(confirmed.export_state())
	while not _sent.is_empty() and int(_sent[0][0]) <= confirmed.tick:
		_sent.pop_front()
	var me := sim.miner(local_id)
	var k := 0
	if prediction and me != null and not confirmed.finished:
		k = clampi(want - confirmed.tick, 0, MAX_PREDICT)
		var mine: MinerInput = _last_inputs.get(local_id, MinerInput.new())
		_resolver.reset(mine.dir)
		var next := 0
		for j in k:
			var t := confirmed.tick + 1 + j
			while next < _sent.size() and int(_sent[next][0]) <= t:
				_resolver.feed(_sent[next][1])
				next += 1
			var inputs := {}
			for id in _last_inputs:
				inputs[id] = MinerInput.new((_last_inputs[id] as MinerInput).dir)
			inputs[local_id] = _resolver.get_input(sim, me)
			sim.step(inputs)
			if sim.tick > _emitted_tick:
				var sigs := {}
				for e in sim.events:
					if e.type != "game_over":
						out.append(e)
						sigs[_sig(e, sim.tick)] = true
				_emitted_sigs[sim.tick] = sigs
				_emitted_tick = sim.tick
			if sim.finished:
				break
	predicted_ticks = sim.tick - confirmed.tick
	if game_over:
		out.append({"type": "game_over"})
	if not out.is_empty():
		stepped.emit(out)


func _on_snapshot(d: Dictionary) -> void:
	if confirmed == null or int(d.get("tick", -1)) < confirmed.tick - 600:
		return
	var was_finished := confirmed.finished
	confirmed.import_state(d)
	Net.skip_to(confirmed.tick)
	snapshots += 1
	_snapshot_t = 0.0
	if confirmed.finished and not was_finished:
		_confirmed_events.append({"type": "game_over"})
	_dirty = true


## Ticks reçus d'avance (affichage de test).
func lag() -> int:
	return Net.latest_tick - confirmed.tick
