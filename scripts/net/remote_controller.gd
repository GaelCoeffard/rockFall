class_name RemoteController
extends MinerController
## Serveur : mineur d'un joueur distant, piloté par les commandes brutes reçues de son téléphone
## (LocalController.take_raw_input). Le téléphone envoie sa commande dès qu'elle change, et au moins une
## fois par tick ; chaque paquet répète les dernières : un paquet perdu ne fait pas perdre d'appui.
##
## Chaque commande porte le tick où la prédiction du téléphone l'applique ; le serveur l'applique à ce
## tick-là (ou au suivant si elle arrive en retard). À chaque tick, il applique TOUTES les commandes dont le
## tick est venu : seule la plus récente compte pour la direction tenue, mais aucun appui ni aucune action
## n'est perdu. Si rien n'est arrivé, la direction tenue est gardée.
##
## La pression courte est résolue ici, comme LocalController le fait hors ligne : un nouvel appui
## garantit exactement un pas, même si la touche est relâchée avant que le mineur ait pu bouger.

const MAX_PENDING := 64
const MAX_HOLD := 10          ## une commande n'attend jamais plus de 10 ticks (500 ms) son tick prévu

var _queue: Array = []        ## [tick d'application, MinerInput, numéro]
var _last_seq := -1
var _held: int = Cell.Dir.NONE
var _pending_dir: int = Cell.Dir.NONE
var _pending_attempts := 0
var _action: int = MinerInput.Action.NONE
var applied_seq := -1         ## numéro de la dernière commande appliquée (accusé de réception)
var recv_seq := -1            ## numéro de la dernière commande reçue…
var recv_tick := -1           ## … et premier tick où elle aurait pu être appliquée (mesure du trajet)


## Commandes data (1 octet chacune, la plus récente en dernier), la dernière portant le numéro seq.
## targets donne pour chacune le tick visé par le téléphone (celui où sa prédiction l'applique) ; now est le
## prochain tick du serveur. Une commande arrivée en avance attend son tick, une commande en retard part au
## prochain : le serveur applique ainsi les commandes au tick même où le téléphone les a affichées.
func push(seq: int, data: PackedByteArray, targets := PackedInt32Array(), now := 0) -> void:
	var count := data.size()
	for i in count:
		var s := seq - count + 1 + i
		if s > _last_seq:
			var at := now
			if targets.size() == count:
				at = clampi(targets[i], now, now + MAX_HOLD)
			_queue.append([at, MinerInput.decode(data[i]), s])
			_last_seq = s
	if seq > recv_seq and seq == _last_seq:
		recv_seq = seq
		recv_tick = now
	if _queue.size() > MAX_PENDING:
		_queue = _queue.slice(_queue.size() - MAX_PENDING)


## Téléphone (prédiction) : repart d'une direction tenue connue, sans appui en attente.
func reset(held: int) -> void:
	_queue.clear()
	_held = held
	_pending_dir = Cell.Dir.NONE
	_action = MinerInput.Action.NONE


## Téléphone (prédiction) : ajoute une commande brute, appliquée au prochain get_input.
func feed(inp: MinerInput) -> void:
	_queue.append([0, inp, -1])


func get_input(sim: GameSimulation, m: Miner) -> MinerInput:
	# Toutes les commandes dont le tick est venu (dans l'ordre : une commande en avance retient les suivantes).
	var tick := sim.tick + 1
	var n := 0
	while n < _queue.size() and int(_queue[n][0]) <= tick:
		n += 1
	for e in _queue.slice(0, n):
		var inp: MinerInput = e[1]
		_held = inp.dir
		if inp.press:
			_pending_dir = inp.dir
			_pending_attempts = m.attempts
		if inp.action != MinerInput.Action.NONE and _action == MinerInput.Action.NONE:
			_action = inp.action
	if n > 0:
		applied_seq = maxi(applied_seq, int(_queue[n - 1][2]))
	_queue = _queue.slice(n)
	var action := _action
	_action = MinerInput.Action.NONE
	var dir := _held
	if _pending_dir != Cell.Dir.NONE:
		if m.attempts != _pending_attempts or not m.alive:
			_pending_dir = Cell.Dir.NONE
		elif dir == Cell.Dir.NONE:
			dir = _pending_dir
	return MinerInput.new(dir, action)
