extends Node
## Point d'entrée : enchaîne les écrans (menu principal, hors ligne, partie).

var _screen: Node
var _last_config: Dictionary = {}


func _ready() -> void:
	show_main_menu()


func _swap(screen: Node) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = screen
	add_child(screen)


func show_main_menu() -> void:
	var menu := MainMenu.new()
	menu.offline_requested.connect(show_offline_menu)
	_swap(menu)


func show_offline_menu() -> void:
	var menu := OfflineMenu.new()
	menu.play_requested.connect(start_game)
	menu.back_requested.connect(show_main_menu)
	_swap(menu)


func start_game(config: Dictionary) -> void:
	_last_config = config
	var game := GameScreen.new()
	game.config = config
	game.menu_requested.connect(show_offline_menu)
	_swap(game)
