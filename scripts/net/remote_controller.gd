class_name RemoteController
extends MinerController
## Serveur : mineur d'un joueur distant, piloté par les commandes brutes reçues de son téléphone
## (LocalController.take_raw_input). Le téléphone envoie sa commande dès qu'elle change, et au moins une
## fois par tick ; chaque paquet répète les dernières : un paquet perdu ne fait pas perdre d'appui.
##
## À chaque tick, le serveur applique TOUTES les commandes arrivées depuis le tick précédent : seule la
## plus récente compte pour la direction tenue (aucune file d'attente, donc aucun retard ajouté), mais
## aucun appui ni aucune action n'est perdu. Si rien n'est arrivé, la direction tenue est gardée.
##
## La pression courte est résolue ici, comme LocalController le fait hors ligne : un nouvel appui
## garantit exactement un pas, même si la touche est relâchée avant que le mineur ait pu bouger.

const MAX_PENDING := 32

var _queue: Array[MinerInput] = []
var _last_seq := -1
var _held: int = Cell.Dir.NONE
var _pending_dir: int = Cell.Dir.NONE
var _pending_attempts := 0
var _action: int = MinerInput.Action.NONE


## Commandes data (1 octet chacune, la plus récente en dernier), la dernière portant le numéro seq.
func push(seq: int, data: PackedByteArray) -> void:
	var count := data.size()
	for i in count:
		var s := seq - count + 1 + i
		if s > _last_seq:
			_queue.append(MinerInput.decode(data[i]))
			_last_seq = s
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
	_queue.append(inp)


func get_input(_sim: GameSimulation, m: Miner) -> MinerInput:
	for inp in _queue:
		_held = inp.dir
		if inp.press:
			_pending_dir = inp.dir
			_pending_attempts = m.attempts
		if inp.action != MinerInput.Action.NONE and _action == MinerInput.Action.NONE:
			_action = inp.action
	_queue.clear()
	var action := _action
	_action = MinerInput.Action.NONE
	var dir := _held
	if _pending_dir != Cell.Dir.NONE:
		if m.attempts != _pending_attempts or not m.alive:
			_pending_dir = Cell.Dir.NONE
		elif dir == Cell.Dir.NONE:
			dir = _pending_dir
	return MinerInput.new(dir, action)
