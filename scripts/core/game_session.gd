class_name GameSession
extends Node
## Fait avancer la simulation à pas fixe (20 Hz) quel que soit le nombre d'images par seconde,
## en demandant à chaque tick la commande de chaque contrôleur (comme GameSession de VoltRiders).
## L'affichage interpole entre deux ticks grâce à alpha.

signal stepped(events: Array[Dictionary])

const MAX_STEPS_PER_FRAME := 4

var sim: GameSimulation
var controllers := {}       ## id du mineur -> MinerController
var paused := false
var alpha := 0.0            ## position entre le tick précédent et le suivant (0..1)
var _acc := 0.0


func setup(p_sim: GameSimulation, p_controllers: Dictionary) -> void:
	sim = p_sim
	controllers = p_controllers
	_acc = 0.0


func _process(delta: float) -> void:
	if sim == null or paused:
		return
	_acc += delta
	var steps := 0
	while _acc >= GameConfig.TICK_DT and steps < MAX_STEPS_PER_FRAME:
		step_once()
		_acc -= GameConfig.TICK_DT
		steps += 1
	if steps == MAX_STEPS_PER_FRAME:
		_acc = 0.0   # appareil trop lent : on ralentit plutôt que de rattraper sans fin
	alpha = clampf(_acc / GameConfig.TICK_DT, 0.0, 1.0)


func step_once() -> void:
	var inputs := {}
	for m in sim.miners:
		var c: MinerController = controllers.get(m.id)
		if c != null:
			inputs[m.id] = c.get_input(sim, m)
	sim.step(inputs)
	if not sim.events.is_empty():
		stepped.emit(sim.events.duplicate())


## Temps affiché, en ticks (fractionnaire) : on montre l'état entre le tick précédent et le courant.
## Partie terminée : la simulation n'avance plus, l'affichage se fige sur le dernier tick (sinon alpha continue de
## boucler et les mineurs en marche vibrent entre deux positions).
func display_tick() -> float:
	if sim.finished:
		return float(sim.tick)
	return float(sim.tick - 1) + alpha
