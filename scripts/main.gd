extends Node
## Point d'entrée. Phase 1 : lance directement la grotte de démonstration.
## Le menu principal arrive en phase 3.


func _ready() -> void:
	add_child(GameScreen.new())
