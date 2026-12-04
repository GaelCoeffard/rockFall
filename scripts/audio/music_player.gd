class_name MusicPlayer
extends Node
## Musique (bus Music), d'après les consignes de Gaël :
## - accueil, salon, réglages, menu hors ligne : « accueil », en boucle ;
## - pendant une partie : « partie 1 » et « partie 2 » enchaînés en boucle ; à chaque niveau, le morceau de départ
##   alterne ; au premier niveau, il est tiré au hasard.
## Une seule instance, créée par main.gd (jamais sur le serveur) ; GameScreen appelle level_started() à chaque niveau.

const MENU := "res://assets/audio/music/accueil.mp3"
const GAME := ["res://assets/audio/music/partie_1.mp3", "res://assets/audio/music/partie_2.mp3"]
const FADE := 0.6
const VOLUME_DB := 0.0

static var instance: MusicPlayer

var _player: AudioStreamPlayer
var _mode := ""               ## "menu", "game" ou ""
var _track := 0               ## morceau de partie en cours (0 ou 1)
var _next_first := -1         ## morceau de départ du prochain niveau ; -1 : tirage au hasard
var _tween: Tween
var _duck_tween: Tween


func _ready() -> void:
	instance = self
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	add_child(_player)
	_player.finished.connect(_on_finished)


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func menu() -> void:
	if instance != null:
		instance.play_menu()


static func level_started() -> void:
	if instance != null:
		instance.play_level()


## Baisse la musique le temps d'un jingle (victoire), puis la remonte.
static func duck(seconds: float, depth_db: float = -14.0) -> void:
	if instance != null:
		instance._duck(seconds, depth_db)


func _duck(seconds: float, depth_db: float) -> void:
	if _duck_tween != null:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(_player, "volume_db", VOLUME_DB + depth_db, 0.15)
	_duck_tween.tween_interval(seconds)
	_duck_tween.tween_property(_player, "volume_db", VOLUME_DB, 1.0)


func play_menu() -> void:
	if _mode == "menu":
		return
	_mode = "menu"
	var stream: AudioStream = load(MENU)
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_switch(stream)


func play_level() -> void:
	if _next_first < 0:
		_next_first = randi() % 2
	_track = _next_first
	_next_first = 1 - _next_first
	_mode = "game"
	_switch(_game_stream(_track))


func _game_stream(i: int) -> AudioStream:
	var stream: AudioStream = load(GAME[i])
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	return stream


## Morceau de partie terminé : on enchaîne sur l'autre.
func _on_finished() -> void:
	if _mode != "game":
		return
	_track = 1 - _track
	_player.stream = _game_stream(_track)
	_player.volume_db = VOLUME_DB
	_player.play()


## Fondu sortant du morceau en cours, puis le nouveau.
func _switch(stream: AudioStream) -> void:
	if _tween != null:
		_tween.kill()
	if not _player.playing:
		_start(stream)
		return
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", -40.0, FADE)
	_tween.tween_callback(_start.bind(stream))


func _start(stream: AudioStream) -> void:
	if _duck_tween != null:
		_duck_tween.kill()
	_player.stream = stream
	_player.volume_db = VOLUME_DB
	_player.play()
