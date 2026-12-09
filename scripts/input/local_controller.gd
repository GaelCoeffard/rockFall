class_name LocalController
extends MinerController
## Joueur local : clavier et pavé tactile -> MinerInput (CdC §6, §15).
##
## - Maintenir une direction : déplacements successifs.
## - Pression courte : exactement une case, même si la touche est relâchée avant le tick suivant
##   (la direction est gardée jusqu'à ce que la simulation l'ait traitée, voir Miner.attempts).
## - Relâcher : le déplacement en cours se termine, puis le mineur s'arrête.
## Clavier : flèches, ou ZQSD (AZERTY) / WASD (QWERTY) via les touches physiques ;
## Espace : interaction, E : support, F : dynamite, G : gadget spécial (phase 8).

const KEY_DIRS := {
	KEY_UP: Cell.Dir.UP, KEY_RIGHT: Cell.Dir.RIGHT, KEY_DOWN: Cell.Dir.DOWN, KEY_LEFT: Cell.Dir.LEFT,
}
const PHYSICAL_KEY_DIRS := {
	KEY_W: Cell.Dir.UP, KEY_D: Cell.Dir.RIGHT, KEY_S: Cell.Dir.DOWN, KEY_A: Cell.Dir.LEFT,
}
const KEY_ACTIONS := {
	KEY_SPACE: MinerInput.Action.INTERACT, KEY_E: MinerInput.Action.SUPPORT, KEY_F: MinerInput.Action.DYNAMITE,
	KEY_G: MinerInput.Action.SPECIAL,
}

var miner: Miner
var touch_dir: int = Cell.Dir.NONE      ## direction du pavé tactile (0 = relâché)
var _held: Array[int] = []              ## directions clavier enfoncées, la dernière gagne
var _pending_dir: int = Cell.Dir.NONE   ## pression courte pas encore traitée
var _pending_attempts := 0
var _pending_action: int = MinerInput.Action.NONE   ## action demandée, envoyée une seule fois
var _new_press: int = Cell.Dir.NONE     ## en ligne : appui pas encore envoyé au serveur


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	if key.pressed and KEY_ACTIONS.has(key.keycode):
		queue_action(KEY_ACTIONS[key.keycode])
		get_viewport().set_input_as_handled()
		return
	var dir: int = KEY_DIRS.get(key.keycode, PHYSICAL_KEY_DIRS.get(key.physical_keycode, Cell.Dir.NONE))
	if dir == Cell.Dir.NONE:
		return
	if key.pressed:
		_held.erase(dir)
		_held.append(dir)
		press(dir)
	else:
		_held.erase(dir)
	get_viewport().set_input_as_handled()


## Début d'un appui (clavier ou tactile) : garantit au moins un pas dans cette direction.
func press(dir: int) -> void:
	_new_press = dir
	_pending_dir = dir
	_pending_attempts = miner.attempts if miner != null else 0


## Bouton d'action (clavier ou tactile) : l'action part au prochain tick, une seule fois.
func queue_action(action: int) -> void:
	_pending_action = action


## Menu ouvert pendant la partie : plus aucune direction ni action en attente.
func release_all() -> void:
	_held.clear()
	_pending_dir = Cell.Dir.NONE
	_pending_action = MinerInput.Action.NONE


func set_touch_dir(dir: int) -> void:
	if dir != Cell.Dir.NONE and dir != touch_dir:
		press(dir)
	touch_dir = dir


func get_input(_sim: GameSimulation, m: Miner) -> MinerInput:
	var dir := touch_dir
	if dir == Cell.Dir.NONE and not _held.is_empty():
		dir = _held.back()
	if _pending_dir != Cell.Dir.NONE:
		if m.attempts != _pending_attempts or not m.alive:
			_pending_dir = Cell.Dir.NONE   # la simulation a traité l'appui
		elif dir == Cell.Dir.NONE:
			dir = _pending_dir
	var action := _pending_action
	_pending_action = MinerInput.Action.NONE
	return MinerInput.new(dir, action)


## En ligne : commande brute envoyée au serveur à chaque tick. La pression courte est gérée par le
## serveur (RemoteController), qui connaît l'état exact du mineur : on lui signale seulement chaque
## nouvel appui (bit press), sans attendre que la copie locale, en retard, l'ait traité.
func take_raw_input() -> MinerInput:
	var dir := held_dir()
	var inp := MinerInput.new(dir, _pending_action)
	if _new_press != Cell.Dir.NONE:
		inp.dir = _new_press
		inp.press = true
		_new_press = Cell.Dir.NONE
	_pending_action = MinerInput.Action.NONE
	return inp


## Direction tenue en ce moment (pavé tactile, sinon dernière touche enfoncée).
func held_dir() -> int:
	if touch_dir != Cell.Dir.NONE or _held.is_empty():
		return touch_dir
	return _held.back()


## En ligne : quelque chose de nouveau à envoyer tout de suite (appui, action, changement de direction).
func has_news(last_sent_dir: int) -> bool:
	return _new_press != Cell.Dir.NONE or _pending_action != MinerInput.Action.NONE or held_dir() != last_sent_dir
