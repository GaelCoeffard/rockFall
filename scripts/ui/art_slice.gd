extends Node
## Scène test de la direction artistique (phase 6) : une grotte de 10 × 10 au rendu final.
## Lancer scenes/tests/art_slice.tscn (F6 dans l'éditeur). R recommence, Échap quitte.

const LEVEL := "res://data/levels/_art_slice.json"


func _ready() -> void:
	UiKit.apply_theme(get_window())
	var screen := GameScreen.new()
	screen.config = {
		"level": LEVEL,
		"duration_ticks": GameConfig.RUSH_DURATION_TICKS,
		"seed": 1,
		"players": [{"id": 1, "name": "Joueur", "bot": -1}],
		"art": true,
	}
	screen.menu_requested.connect(func() -> void: get_tree().quit())
	add_child(screen)
