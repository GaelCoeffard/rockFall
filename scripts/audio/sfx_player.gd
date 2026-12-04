class_name SfxPlayer
extends Node
## Effets sonores (bus SFX, et bus UI pour les clics de boutons). Sources : les sons de Gaël (tools/, 04/12) et des
## sons CC0 trouvés sur OpenGameArt (voir assets/audio/sfx/CREDITS.md). Tous découpés et harmonisés dans
## assets/audio/sfx : les sons fréquents plus discrets que les grands événements (explosion, éboulement, jingles).
## Une seule instance, créée par main.gd (jamais sur le serveur) ; GameScreen appelle SfxPlayer.play() selon les
## événements de la simulation, et magma() pour l'ambiance des grottes à magma.

const DIR := "res://assets/audio/sfx/"
const SOUNDS := {
	"collect": "collect_crystal",     ## cristal ramassé (joueur local)
	"collect_big": "collect_big",     ## cristal soleil ramassé (joueur local)
	"exit_open": "door_opens",        ## la porte de sortie s'ouvre
	"death": "player_dead",           ## le joueur local meurt
	"win": "level_win",               ## niveau réussi / partie gagnée
	"defeat": "defeat",               ## niveau perdu / partie perdue
	"secure": "secure",               ## butin sécurisé (joueur local)
	"dig": ["dig_1", "dig_2", "dig_3", "dig_4"],   ## le joueur local creuse (4 prises tirées au hasard, discrètes)
	"rock_land": "rock_land",         ## un rocher finit sa chute (près du joueur)
	"crystal_land": "crystal_land",   ## un cristal finit sa chute
	"rock_push": "rock_push",         ## un rocher poussé
	"fuse": "fuse",                   ## dynamite posée (mèche)
	"explosion": "explosion",         ## dynamite qui explose
	"quake": "quake",                 ## tremblement / éboulement (Survie)
	"magic_wall_on": "magic_wall_on", ## le mur magique s'active
	"magic_pass": "magic_pass",       ## un objet traverse le mur magique
	"shield": "shield",               ## gadget bouclier
	"drill": "drill",                 ## gadget foreuse
	"magnet": "magnet",               ## gadget aimant
	"teleport": "teleport",           ## gadget téléporteur
	"crate_open": "crate_open",       ## caisse ramassée (étai, dynamite, caisse mystère)
	"support_placed": "support_placed",   ## étai posé
	"support_broken": "support_broken",   ## étai détruit
	"respawn": "respawn",             ## le joueur local réapparaît
	"creature_death": "creature_death",   ## créature tuée
	"tick": "tick",                   ## dernières secondes du chronomètre
	"ui_click": "ui_click",           ## bouton d'interface (bus UI)
}
const UI_KEYS := ["ui_click"]
const VOICES := 12         ## lecteurs simultanés
const MAX_SAME := 3        ## instances simultanées d'un même son
## Légère variation de hauteur pour les sons répétés, pour éviter l'effet mitraillette.
const PITCH_JITTER := {"collect": 0.04, "dig": 0.1, "rock_land": 0.08, "crystal_land": 0.06, "rock_push": 0.06,
	"magic_pass": 0.05, "support_placed": 0.05}
const MAGMA := "magma_loop"
const MAGMA_FADE := 24.0   ## dB par seconde au plus, pour que l'ambiance monte et descende en douceur

static var instance: SfxPlayer

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _magma: AudioStreamPlayer
var _magma_target := -80.0
var _ui: AudioStreamPlayer


func _ready() -> void:
	instance = self
	for key: String in SOUNDS:
		var names: Array = SOUNDS[key] if SOUNDS[key] is Array else [SOUNDS[key]]
		var list: Array[AudioStream] = []
		for n: String in names:
			list.append(load(DIR + n + ".ogg"))
		_streams[key] = list
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	_magma = AudioStreamPlayer.new()
	_magma.bus = "SFX"
	_magma.stream = load(DIR + MAGMA + ".ogg")
	_magma.volume_db = -80.0
	add_child(_magma)
	_ui = AudioStreamPlayer.new()
	_ui.bus = "UI"
	add_child(_ui)
	get_tree().node_added.connect(_on_node_added)


## Clic sur tous les boutons de l'interface (les boutons d'action en partie ne sont pas des Button).
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(func() -> void: play("ui_click"))


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func play(key: String, volume_db: float = 0.0) -> void:
	if instance != null:
		instance._play(key, volume_db)


## Ambiance magma : niveau de 0 (inaudible, coupée) à 1 (mineur au bord d'une coulée).
static func magma(level: float) -> void:
	if instance != null:
		instance._set_magma(level)


func _play(key: String, volume_db: float) -> void:
	var list: Array = _streams.get(key, [])
	if list.is_empty():
		return
	var stream: AudioStream = list.pick_random()
	if key in UI_KEYS:
		_ui.stream = stream
		_ui.volume_db = volume_db
		_ui.play()
		return
	var same := 0
	var oldest: AudioStreamPlayer = null
	var free: AudioStreamPlayer = null
	for p in _voices:
		if not p.playing:
			if free == null:
				free = p
		elif list.has(p.stream):
			same += 1
			if oldest == null or p.get_playback_position() > oldest.get_playback_position():
				oldest = p
	# Trop d'instances du même son : on relance la plus ancienne plutôt que d'empiler.
	var p := oldest if same >= MAX_SAME else free
	if p == null:
		p = _voices[0]
		for v in _voices:
			if v.get_playback_position() > p.get_playback_position():
				p = v
	var jitter := float(PITCH_JITTER.get(key, 0.0))
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	p.play()


func _set_magma(level: float) -> void:
	_magma_target = linear_to_db(level) if level > 0.01 else -80.0
	if level > 0.01 and not _magma.playing:
		_magma.volume_db = -60.0
		_magma.play()


func _process(delta: float) -> void:
	if not _magma.playing:
		return
	_magma.volume_db = move_toward(_magma.volume_db, maxf(_magma_target, -60.0), MAGMA_FADE * delta)
	if _magma_target <= -80.0 and _magma.volume_db <= -59.0:
		_magma.stop()
