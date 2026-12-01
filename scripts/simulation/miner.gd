class_name Miner
extends RefCounted
## État d'un mineur dans la simulation. Aucune donnée d'affichage ici, sauf from_cell et
## move_tick qui permettent au rendu d'interpoler le déplacement en cours.

var id: int                 ## identifiant libre (réseau : id du pair, bots : négatif)
var slot: int               ## place 0..3 : couleur P1..P4
var name: String
var cell: Vector2i
var from_cell: Vector2i     ## case de départ du dernier déplacement
var move_tick: int = -1000  ## tick où le dernier déplacement a commencé
var facing: int = Cell.Dir.RIGHT
var cooldown: int = 0       ## ticks avant de pouvoir commencer un nouveau déplacement
var attempts: int = 0       ## nombre de commandes de direction traitées (sert à la pression courte)
var alive := true
var respawn_timer: int = 0
var invulnerable: int = 0   ## ticks d'invulnérabilité restants
var spawn: Vector2i
var carried: int = 0        ## butin transporté (CdC §9)
var secured: int = 0        ## score sécurisé
var deaths: int = 0
var secured_tick: int = 0   ## tick où le score sécurisé a augmenté pour la dernière fois (départage, CdC §9)
var supports: int = GameConfig.START_SUPPORTS
var dynamite: int = GameConfig.START_DYNAMITE
var crystals_collected: int = 0
var left := false           ## a quitté la partie en ligne : ne réapparaît plus, reste au classement
var special: int = Cell.Gadget.NONE   ## gadget spécial porté (phase 8), un seul à la fois
var shield: int = 0         ## ticks de Bouclier restants (le mineur est alors invulnérable)
var out := false            ## éliminé : plus de vie (Survie, Aventure), ne réapparaît plus
var out_tick: int = 0       ## tick de l'élimination (classement de la Survie)

## Champs copiés dans un instantané (GameSimulation.export_state).
const SAVED := ["id", "slot", "name", "cell", "from_cell", "move_tick", "facing", "cooldown", "attempts", "alive",
	"respawn_timer", "invulnerable", "spawn", "carried", "secured", "deaths", "secured_tick", "supports",
	"dynamite", "crystals_collected", "left", "special", "shield", "out", "out_tick"]


func _init(p_id: int, p_slot: int, p_name: String, p_spawn: Vector2i) -> void:
	id = p_id
	slot = p_slot
	name = p_name
	spawn = p_spawn
	cell = p_spawn
	from_cell = p_spawn


## Octets stables pour le hash de l'état.
func encode_state() -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	for v in [id, cell.x, cell.y, move_tick, facing, cooldown, attempts, int(alive), respawn_timer,
			invulnerable, carried, secured, deaths, secured_tick, supports, dynamite, crystals_collected, int(left),
			special, shield, int(out), out_tick]:
		buf.put_32(v)
	return buf.data_array
