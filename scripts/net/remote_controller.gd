class_name RemoteController
extends MinerController
## Serveur : mineur d'un joueur distant, piloté par les commandes brutes reçues de son téléphone
## (LocalController.take_raw_input). Le téléphone envoie une commande par tick, numérotée, et répète
## les dernières dans chaque paquet : un paquet perdu ne fait pas perdre d'appui. Le serveur en
## consomme une par tick ; si elles s'accumulent (rafale), les plus anciennes sont fusionnées sans
## perdre d'appui ni d'action. S'il n'en reste aucune (paquet en retard), la direction tenue est gardée.
##
## La pression courte est résolue ici, comme LocalController le fait hors ligne : un nouvel appui
## garantit exactement un pas, même si la touche est relâchée avant que le mineur ait pu bouger.

const MAX_QUEUE := 3

var _queue: Array[MinerInput] = []
var _last_seq := -1
var _held: int = Cell.Dir.NONE
var _pending_dir: int = Cell.Dir.NONE
var _pending_attempts := 0


## Commandes data (1 octet chacune, la plus récente en dernier), la dernière portant le numéro seq.
func push(seq: int, data: PackedByteArray) -> void:
	var count := data.size()
	for i in count:
		var s := seq - count + 1 + i
		if s > _last_seq:
			_queue.append(MinerInput.decode(data[i]))
			_last_seq = s
	while _queue.size() > MAX_QUEUE:
		var a: MinerInput = _queue.pop_front()
		var b: MinerInput = _queue[0]
		if a.action != MinerInput.Action.NONE and b.action == MinerInput.Action.NONE:
			b.action = a.action
		if a.press and not b.press:
			b.press = true
			b.dir = a.dir if b.dir == Cell.Dir.NONE else b.dir


func get_input(_sim: GameSimulation, m: Miner) -> MinerInput:
	var action: int = MinerInput.Action.NONE
	if not _queue.is_empty():
		var inp: MinerInput = _queue.pop_front()
		action = inp.action
		_held = inp.dir
		if inp.press:
			_pending_dir = inp.dir
			_pending_attempts = m.attempts
	var dir := _held
	if _pending_dir != Cell.Dir.NONE:
		if m.attempts != _pending_attempts or not m.alive:
			_pending_dir = Cell.Dir.NONE
		elif dir == Cell.Dir.NONE:
			dir = _pending_dir
	return MinerInput.new(dir, action)
