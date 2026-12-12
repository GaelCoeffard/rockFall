extends Node
## Point d'entrée : enchaîne les écrans (menu principal, hors ligne, salon en ligne, partie).
## Sur le serveur dédié (Net.is_server), aucune interface n'est créée.

var current: Node
var _pending := Callable()       ## action à faire dès que la connexion au serveur est établie
var _creating := false           ## un salon est demandé au serveur (succès « Hôte » quand il est ouvert)


func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # textes traduits explicitement (Lang.t)
	if Net.is_server:
		return
	UiKit.apply_theme(get_window())
	Settings.apply()   # images/s, volumes
	add_child(MusicPlayer.new())
	add_child(SfxPlayer.new())
	add_child(AchievementToast.new())
	get_tree().set_quit_on_go_back(false)
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(_on_connection_failed)
	Net.disconnected.connect(_on_disconnected)
	Net.room_joined.connect(func(_code: String) -> void:
		if _creating:
			_creating = false
			Achievements.unlock("host")
			Achievements.save()
		show_lobby())
	Net.error_received.connect(_status)
	Net.match_started.connect(start_game)
	Net.match_ended.connect(_on_match_ended)
	show_main_menu()


func _swap(screen: Node) -> void:
	if current != null:
		current.queue_free()
	current = screen
	add_child(screen)
	if not screen is GameScreen:
		MusicPlayer.menu()   # accueil, salon, réglages, hors ligne


func _status(text: String) -> void:
	if current != null and current.has_method("set_status"):
		current.call("set_status", text)


# ---------------------------------------------------------------- écrans

func show_main_menu() -> void:
	_pending = Callable()
	var menu := MainMenu.new()
	menu.solo_requested.connect(show_solo)
	menu.create_requested.connect(func() -> void:
		var n := menu.player_name()
		_with_connection(func() -> void:
			_creating = true
			Net.create_room(n, MinerSkins.selected())))
	menu.join_requested.connect(func(code: String) -> void:
		_creating = false
		var n := menu.player_name()
		_with_connection(func() -> void: Net.join_room(code, n, MinerSkins.selected())))
	menu.advanced_requested.connect(show_advanced)
	menu.settings_requested.connect(show_settings)
	menu.profile_requested.connect(show_profile)
	menu.editor_requested.connect(show_editor_menu)
	_swap(menu)


## Choix du jeu en solo : Aventure (niveaux et étoiles) ou partie libre (écran OfflineMenu, avec des bots).
func show_solo() -> void:
	var menu := SoloMenu.new()
	menu.adventure_requested.connect(show_adventure)
	menu.tutorial_requested.connect(show_adventure.bind(Adventure.TUTORIAL))
	menu.free_requested.connect(show_offline_menu)
	menu.back_requested.connect(show_main_menu)
	_swap(menu)


## Liste des niveaux d'un parcours solo : Aventure (par défaut) ou Tutoriel (Adventure.TRACKS).
func show_adventure(track := Adventure.ADVENTURE) -> void:
	var menu := AdventureMenu.new(track)
	menu.play_requested.connect(start_game)
	menu.back_requested.connect(show_solo)
	_swap(menu)


## Éditeur de niveaux : liste « Mes niveaux », puis l'éditeur lui-même (source : voir EditorScreen.source).
func show_editor_menu() -> void:
	var menu := EditorMenu.new()
	menu.back_requested.connect(show_main_menu)
	menu.edit_requested.connect(show_editor)
	menu.play_requested.connect(start_game)
	menu.skins_requested.connect(show_skin_editor)
	_swap(menu)


## PC : éditeur de skins (voir les animations, décaler une image d'un calque).
func show_skin_editor() -> void:
	var editor: Control = preload("res://scripts/editor/skin_editor.gd").new()
	editor.back_requested.connect(show_editor_menu)
	_swap(editor)


func show_editor(source: Dictionary) -> void:
	var editor := EditorScreen.new()
	editor.source = source
	editor.back_requested.connect(show_editor_menu)
	editor.test_requested.connect(start_game)
	editor.open_requested.connect(show_editor)   # flèches ◀ ▶ : niveau voisin
	_swap(editor)


## Retour d'une partie lancée depuis l'éditeur (config.editor : « edit » ou « list »).
func _back_to_editor(config: Dictionary) -> void:
	if str(config.get("editor", "")) == "edit":
		show_editor({"draft": true})
	else:
		show_editor_menu()


## Profil du joueur (pseudo, tenue, chapeaux ; plus tard les succès). section : onglet à ouvrir (« » : le dernier).
func show_profile(section := "") -> void:
	var menu := ProfileMenu.new(section)
	menu.back_requested.connect(show_main_menu)
	_swap(menu)


func show_offline_menu() -> void:
	var menu := OfflineMenu.new()
	menu.play_requested.connect(start_game)
	menu.back_requested.connect(show_solo)
	_swap(menu)


func show_advanced() -> void:
	var adv := AdvancedMenu.new()
	adv.back_requested.connect(show_main_menu)
	_swap(adv)


func show_settings() -> void:
	var menu := SettingsMenu.new()
	menu.back_requested.connect(show_main_menu)
	_swap(menu)


func show_lobby() -> void:
	if Net.room_code.is_empty():
		show_main_menu()
		return
	var lobby := LobbyMenu.new()
	lobby.leave_requested.connect(_leave_online)
	_swap(lobby)


func start_game(config: Dictionary) -> void:
	var game := GameScreen.new()
	game.config = config
	game.menu_requested.connect(show_offline_menu)
	game.lobby_requested.connect(show_lobby)
	game.quit_requested.connect(_leave_online)
	game.adventure_requested.connect(func() -> void: show_adventure(game.track()))
	game.editor_requested.connect(func() -> void: _back_to_editor(game.config))
	_swap(game)


func _leave_online() -> void:
	Net.leave_room()
	show_main_menu()


# ---------------------------------------------------------------- en ligne

func _with_connection(action: Callable) -> void:
	var address := AdvancedMenu.server_address()
	if Net.is_connected_to_server() and Net.current_address == address:
		action.call()
		return
	_pending = action
	if Net.connect_to_server(address) != OK:
		_pending = Callable()
		_status(Lang.t("Adresse de serveur invalide : %s (voir Options avancées).") % address)
		return
	_status(Lang.t("Connexion au serveur…"))


func _on_connected() -> void:
	_status("")
	if _pending.is_valid():
		var action := _pending
		_pending = Callable()
		action.call()


func _on_connection_failed() -> void:
	_pending = Callable()
	_status(Lang.t("Connexion au serveur impossible (%s).") % AdvancedMenu.server_address())


func _on_disconnected() -> void:
	if current is GameScreen and (current as GameScreen).online() or current is LobbyMenu:
		show_main_menu()
		_status(Lang.t("Déconnecté du serveur."))


## Fin de partie côté serveur : on revient au salon, sauf si les résultats sont affichés
## (le joueur revient au salon avec le bouton « Salon »).
func _on_match_ended() -> void:
	if current is GameScreen:
		var g := current as GameScreen
		if g.online() and g.session.sim != null and g.session.sim.finished:
			return
		show_lobby()
		_status(Lang.t("L'hôte a arrêté la partie."))


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if current is GameScreen:
		(current as GameScreen).back_pressed()   # menu de la partie (ou retour si les résultats sont affichés)
	elif current is LobbyMenu:
		_leave_online()
	elif current is MainMenu:
		get_tree().quit()
	elif current is EditorScreen:
		(current as EditorScreen).go_back()
	elif current != null and current.get_script() == preload("res://scripts/editor/skin_editor.gd"):
		current.call("go_back")   # demande confirmation s'il reste des décalages pas enregistrés
	elif current is EditorMenu:
		(current as EditorMenu).go_back()   # ferme d'abord la liste des niveaux si elle est ouverte
	elif current is AdventureMenu or current is OfflineMenu:
		show_solo()
	else:
		show_main_menu()
