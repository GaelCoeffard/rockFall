class_name GameScreen
extends Node
## Écran de jeu : une Ruée vers les cristaux, jusqu'à 4 mineurs (humains et bots), hors ligne ou en ligne.
## Assemble simulation, boucle, contrôles, rendu, caméra, HUD et résultats.
## Hors ligne : R recommence, la caméra suit P1 (humain ou bot).
## En ligne (config.online) : NetSession rejoue les ticks du serveur, la caméra suit le joueur local,
## « Salon » revient au salon après les résultats.
## Bouton pause du bandeau, Échap ou retour Android : menu PauseMenu (partie en pause hors ligne seulement).

signal menu_requested
signal lobby_requested
signal quit_requested
signal adventure_requested       ## Aventure : retour à la liste des niveaux
signal editor_requested          ## partie lancée depuis l'éditeur de niveaux : y revenir

const ExitArrow := preload("res://scripts/ui/exit_arrow.gd")

const DEFAULT_CONFIG := {
	"level": "res://data/levels/demo_01.json",
	"duration_ticks": GameConfig.RUSH_DURATION_TICKS,
	"seed": 1,
	"players": [{"id": 1, "name": "Joueur", "bot": -1}],
}

## {level, duration_ticks, seed, players: [{id, name, bot, look}], online, local_id, art, mode, quota,
##  adventure_index} ; mode : GameConfig.MODE_NAMES (Ruée par défaut) ; adventure_index : niveau de l'Aventure ;
## art = false : rendu provisoire en formes simples au lieu de la direction artistique (sprites, éclairage 2D) ;
## bot = -1 pour un humain, sinon BotController.Level.
var config: Dictionary = DEFAULT_CONFIG
var session: GameSession
var controller: LocalController
var bots: Array[BotController] = []
var focus: Miner                 ## mineur suivi par la caméra et le HUD (P1)
var _round := 0
var renderer: WorldRenderer
var lights: LightRig          ## éclairage 2D, seulement avec la direction artistique (config.art)
var camera: Camera2D
var touch_pad: TouchPad
var buttons := {}            ## MinerInput.Action -> ActionButton
var hud: Control
var hud_bar: HudBar
var exit_arrow: ExitArrow      ## Aventure : flèche au bord de l'écran vers la sortie ouverte hors champ
var timer_label: Label
var loot_label: Label
var rank_box: HBoxContainer
var results: PanelContainer
var pause_button: Button
var pause_menu: PauseMenu      ## menu ouvert pendant la partie (null : fermé)
var _ui_layer: CanvasLayer
var perf_label: Label         ## compteur de performances (réglage « Compteur d'images »)
var _camera_cells := GameConfig.CAMERA_WIDTH_CELLS
var _perf_time := 0.0
var _last_seconds := -1        ## dernière seconde affichée (tic-tac des 10 dernières secondes)
var _magma_check := 0.0       ## délai avant de remesurer la distance au magma (ambiance sonore)
var tracker: AchievementTracker   ## succès du joueur local pendant la partie (null : il ne joue pas)


func _ready() -> void:
	session = NetSession.new() if online() else GameSession.new()
	add_child(session)
	controller = LocalController.new()
	add_child(controller)
	renderer = WorldRenderer.new()
	add_child(renderer)
	_camera_cells = Settings.camera_cells()
	if bool(config.get("art", true)):
		renderer.art = ArtSet.get_set()
		if bool(Settings.get_value("lights")):
			lights = LightRig.new()
			add_child(lights)
	camera = Camera2D.new()
	add_child(camera)
	_build_ui()
	start()


func online() -> bool:
	return bool(config.get("online", false))


func start() -> void:
	# Grotte générée : la graine de base la choisit (« Rejouer » garde la même grotte).
	var world := LevelData.load_world(str(config.get("level", DEFAULT_CONFIG.level)), int(config.get("seed", 1)))
	if world == null:
		timer_label.text = Lang.t("Niveau introuvable")
		timer_label.visible = true
		return
	var players: Array = config.get("players", DEFAULT_CONFIG.players)
	players = players.slice(0, mini(players.size(), world.spawns.size()))
	# Chaque « Rejouer » change la graine : les bots ne rejouent pas exactement la même partie.
	var seed_value := int(config.get("seed", 1)) + _round * 7919
	_round += 1
	var options := LevelData.sim_options(str(config.get("level", DEFAULT_CONFIG.level)), int(config.get("seed", 1)),
		int(config.get("duration_ticks", GameConfig.RUSH_DURATION_TICKS)), str(config.get("mode", "rush")),
		int(config.get("quota", 0)))
	var sim := GameSimulation.new(world, players, seed_value, options)
	for b in bots:
		b.queue_free()
	bots.clear()
	controller.miner = null
	var controllers := {}
	if online():
		controller.miner = sim.miner(int(config.get("local_id", 0)))
	for i in players.size():
		if online():
			break
		var p: Dictionary = players[i]
		var id := int(p.get("id", i + 1))
		var level := int(p.get("bot", -1))
		if level < 0 and controller.miner == null:
			controller.miner = sim.miner(id)
			controllers[id] = controller
		else:
			var bot := BotController.new(maxi(level, 0), seed_value * 31 + i)
			add_child(bot)
			bots.append(bot)
			controllers[id] = bot
	focus = controller.miner if online() and controller.miner != null else sim.miners[0]
	var human := controller.miner != null
	touch_pad.visible = human
	for b: ActionButton in buttons.values():
		b.visible = human
	if session.stepped.is_connected(renderer._on_stepped):
		session.stepped.disconnect(renderer._on_stepped)
	if session.stepped.is_connected(_on_stepped):
		session.stepped.disconnect(_on_stepped)
	if online():
		# Deux copies identiques : celle rejouée à l'identique du serveur, et celle affichée (prédite).
		var view := GameSimulation.new(LevelData.load_world(str(config.level), int(config.get("seed", 1))), players, seed_value,
			options.duplicate())
		controller.miner = view.miner(int(config.get("local_id", 0)))
		focus = controller.miner if controller.miner != null else view.miners[0]
		(session as NetSession).setup_online(sim, view, controller.miner.id if controller.miner != null else 0, controller)
	else:
		session.setup(sim, controllers)
	session.paused = false
	session.stepped.connect(_on_stepped)
	_start_tracker(sim)
	renderer.setup(session, focus.id)
	MinerSkins.by_miner.clear()
	MinerSkins.solo_game = players.size() == 1   # seul : couleurs « solo » (Père Noël rouge)
	for p: Dictionary in players:
		MinerSkins.by_miner[int(p.get("id", 0))] = int(p.get("look", 0))   # tenue (code MinerSkins)
	if lights != null:
		lights.setup(renderer)
	exit_arrow.setup(world)
	var s := GameConfig.CELL_PIXELS
	camera.limit_left = 0
	camera.limit_top = -s * 3                        # marge pour le HUD
	camera.limit_right = world.width * s
	camera.limit_bottom = world.height * s + s * 5   # marge pour les commandes tactiles
	camera.position = renderer.miner_pos(focus)
	camera.make_current()
	results.visible = false
	if is_instance_valid(_announce):
		_announce.queue_free()
	close_pause_menu()
	_rebuild_ranking()
	MusicPlayer.level_started()
	SfxPlayer.magma(0.0)
	_magma_check = 0.0
	_last_seconds = -1


## Succès : suivi du joueur local (pas quand on regarde des bots). En ligne, sur la copie confirmée.
func _start_tracker(sim: GameSimulation) -> void:
	if tracker != null:
		tracker.finish()
	tracker = null
	if session is NetSession and (session as NetSession).confirmed_stepped.is_connected(_on_confirmed):
		(session as NetSession).confirmed_stepped.disconnect(_on_confirmed)
	if controller.miner == null:
		return
	tracker = AchievementTracker.new(sim, controller.miner.id, online(), from_editor())
	if online():
		(session as NetSession).confirmed_stepped.connect(_on_confirmed)


func _on_confirmed(events: Array[Dictionary]) -> void:
	if tracker != null:
		tracker.on_events(events)


# --- Interface ------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud_bar = HudBar.new()
	hud_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud.add_child(hud_bar)
	# Les libellés texte ne servent plus qu'aux messages (niveau introuvable) : le bandeau dessine le reste.
	var top := HBoxContainer.new()
	top.position = Vector2(20, 10)
	top.custom_minimum_size = Vector2(680, 60)
	top.add_theme_constant_override("separation", 30)
	hud.add_child(top)
	loot_label = _label(30)
	top.add_child(loot_label)
	timer_label = _label(40)
	timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer_label.visible = false
	top.add_child(timer_label)
	loot_label.visible = false
	rank_box = HBoxContainer.new()
	rank_box.visible = false
	rank_box.position = Vector2(16, 78)
	rank_box.add_theme_constant_override("separation", 10)
	hud.add_child(rank_box)
	exit_arrow = ExitArrow.new()   # sous les commandes tactiles
	hud.add_child(exit_arrow)
	var k := Settings.controls_scale()
	touch_pad = TouchPad.new()
	touch_pad.size = Vector2(300, 300) * k
	touch_pad.floating = bool(Settings.get_value("floating_pad"))
	touch_pad.modulate.a = Settings.controls_opacity()   # le pavé seul : les boutons restent à 100 %
	hud.add_child(touch_pad)
	touch_pad.direction_changed.connect(func(d: int) -> void: controller.set_touch_dir(d))
	var art := ArtSet.get_set()
	for spec: Array in [[MinerInput.Action.INTERACT, Lang.t("Creuser"), Color(0.5, 0.8, 1.0), 116.0, art.dirt],
			[MinerInput.Action.SUPPORT, Lang.t("Étai"), Color(1.0, 0.7, 0.2), 150.0, art.support],
			[MinerInput.Action.DYNAMITE, Lang.t("TNT"), Color(1.0, 0.3, 0.35), 150.0, art.dynamite],
			[MinerInput.Action.SPECIAL, Lang.t("Gadget"), Color(0.75, 0.5, 1.0), 116.0, null]]:
		var b := ActionButton.new()
		b.label = spec[1]
		b.color = spec[2]
		b.icon = spec[4]
		b.size = Vector2(spec[3], spec[3]) * k
		var action: int = spec[0]
		b.pressed.connect(func() -> void: controller.queue_action(action))
		hud.add_child(b)
		buttons[action] = b
	perf_label = _label(22)
	perf_label.visible = bool(Settings.get_value("show_fps"))
	if perf_label.visible:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	hud.add_child(perf_label)
	pause_button = PauseMenu.pause_button()
	pause_button.pressed.connect(open_pause_menu)
	hud.add_child(pause_button)
	hud_bar.right_reserve = pause_button.size.x + 12
	_ui_layer = layer
	_build_results(layer)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	return l


## Commandes en bas : pavé à gauche, gadgets à droite (CdC §15), ou l'inverse pour un gaucher ; hors des zones
## sûres (encoche, barre de gestes). Recalculées si la fenêtre change.
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var inset := SafeArea.insets(get_viewport())
	var k := Settings.controls_scale()
	var left := 24.0 + inset.position.x
	var right := vp.x - 24.0 - inset.size.x
	var bottom := vp.y - inset.size.y
	hud_bar.position = Vector2(0, inset.position.y)
	pause_button.position = Vector2(vp.x - inset.size.x - 14 - pause_button.size.x, inset.position.y + 11)
	perf_label.position = Vector2(left, inset.position.y + HudBar.HEIGHT + 6)
	var sup: ActionButton = buttons[MinerInput.Action.SUPPORT]
	var dyn: ActionButton = buttons[MinerInput.Action.DYNAMITE]
	var inter: ActionButton = buttons[MinerInput.Action.INTERACT]
	var special: ActionButton = buttons[MinerInput.Action.SPECIAL]
	# Étai seul dans le coin bas gauche (loin de TNT et Creuser : moins d'appuis par erreur), le pavé en
	# diagonale au-dessus à droite, sans chevaucher sa zone d'appui.
	sup.position = Vector2(left - 8 * k, bottom - sup.size.y - 24 * k)
	var gap := touch_pad.size.x * 0.5 + sup.size.x * 0.6
	var pad_c := sup.position + sup.size * 0.5 + Vector2(0.6, -0.8) * gap
	touch_pad.position = pad_c - touch_pad.size * 0.5
	touch_pad.position.x = maxf(touch_pad.position.x, left)
	dyn.position = Vector2(right - dyn.size.x, bottom - dyn.size.y - 50 * k)
	inter.position = Vector2(right - inter.size.x - 16 * k, dyn.position.y - inter.size.y - 30 * k)
	# Gadget spécial (phase 8) : à gauche de la TNT, ou au-dessus de Creuser si le pavé prend la place.
	special.position = Vector2(dyn.position.x - special.size.x - 24 * k, dyn.position.y + (dyn.size.y - special.size.y) * 0.5)
	if touch_pad.position.x + touch_pad.size.x + 16 > special.position.x:
		var cx := right - dyn.size.x * 0.5
		inter.position = Vector2(cx - inter.size.x * 0.5, dyn.position.y - inter.size.y - 24 * k)
		special.position = Vector2(cx - special.size.x * 0.5, inter.position.y - special.size.y - 24 * k)
	if bool(Settings.get_value("left_handed")):
		# miroir horizontal : chaque commande garde sa distance au bord opposé
		touch_pad.position.x = vp.x - inset.size.x - (touch_pad.position.x - inset.position.x) - touch_pad.size.x
		for b: ActionButton in [sup, dyn, inter, special]:
			b.position.x = inset.position.x + (vp.x - inset.size.x - b.position.x - b.size.x)
	touch_pad.home = touch_pad.position
	# Pavé flottant : il apparaît sous le pouce n'importe où sous le bandeau (les boutons, servis avant lui,
	# gardent leurs appuis).
	touch_pad.zone = Rect2(0, inset.position.y + HudBar.HEIGHT, vp.x, bottom - inset.position.y - HudBar.HEIGHT)


func _rebuild_ranking() -> void:
	for c in rank_box.get_children():
		c.queue_free()
	for m in session.sim.miners:
		var card := Label.new()
		card.name = "P%d" % m.id
		card.add_theme_font_size_override("font_size", 24)
		card.add_theme_color_override("font_color", GameConfig.PLAYER_COLORS[m.slot])
		rank_box.add_child(card)


func _build_results(layer: CanvasLayer) -> void:
	results = PanelContainer.new()
	results.custom_minimum_size = Vector2(560, 0)
	results.position = Vector2(80, 360)
	var style := UiKit.panel_style()
	style.set_content_margin_all(28)
	results.add_theme_stylebox_override("panel", style)
	results.visible = false
	layer.add_child(results)


func _show_results() -> void:
	for c in results.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	results.add_child(box)
	var sim := session.sim
	var outcome := sim.mode.result(sim, focus)
	if tracker != null:
		tracker.finish()
	if controller.miner != null:
		SfxPlayer.play("win" if outcome.win else "defeat")
		MusicPlayer.duck(3.0 if outcome.win else 1.5)
	box.add_child(UiKit.title(str(outcome.title), 48))
	if int(outcome.stars) > 0 or adventure():
		box.add_child(StarRow.new(int(outcome.stars), 64.0))
	if str(outcome.subtitle) != "":
		var sub := _label(26)
		sub.text = str(outcome.subtitle)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if outcome.win else Color(1.0, 0.7, 0.6))
		box.add_child(sub)
	var level := str(config.get("level", DEFAULT_CONFIG.level))
	if from_editor():
		_editor_buttons(box)
		results.visible = true
		_center_results.call_deferred()
		return
	if adventure():
		var path := level
		var record := Adventure.record(path, int(outcome.stars))
		Achievements.check_progress()
		if record:
			var rec := _label(24)
			var total := Adventure.total_stars(track())
			rec.text = Lang.tn("Nouveau record ! %d étoile au total.", "Nouveau record ! %d étoiles au total.", total) % total
			rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rec.add_theme_color_override("font_color", UiKit.ACCENT)
			box.add_child(rec)
		_adventure_buttons(box, bool(outcome.win))
		results.visible = true
		_center_results.call_deferred()
		_announce_unlocks()
		return
	var cave := _label(24)
	cave.text = Lang.level(str(LevelData.load_level(level, int(config.get("seed", 1))).get("name", "")))
	cave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cave)
	var rank := 1
	for m in sim.mode.ranking(sim):
		var line := _label(28)
		line.text = Lang.t("%d. %s   %d pts   (%d cristaux, %d morts%s)") % [rank, Lang.player(m.name), m.secured,
			m.crystals_collected, m.deaths, Lang.t(", éliminé") if m.out else ""]
		line.add_theme_color_override("font_color", GameConfig.PLAYER_COLORS[m.slot])
		box.add_child(line)
		rank += 1
	var again := UiKit.button(Lang.t("Salon") if online() else Lang.t("Rejouer"), true)
	again.pressed.connect(func() -> void:
		if online():
			lobby_requested.emit()
		else:
			start())
	box.add_child(again)
	if not online() and LevelData.is_generated(level):
		var fresh := UiKit.button(Lang.t("Nouvelle grotte"))
		fresh.pressed.connect(func() -> void:
			config = config.duplicate()
			config.seed = (int(config.get("seed", 1)) * 1103515245 + 12345) & 0x7FFFFFFF
			_round = 0
			start())
		box.add_child(fresh)
	var menu := UiKit.button(Lang.t("Quitter le salon") if online() else Lang.t("Menu"))
	menu.pressed.connect(func() -> void:
		if online():
			quit_requested.emit()
		else:
			menu_requested.emit())
	box.add_child(menu)
	results.visible = true
	_center_results.call_deferred()


var _announce: UnlockAnnounce


## Tenues et couvre-chefs débloqués par ce niveau (09/12) : annonce par-dessus l'écran de fin.
func _announce_unlocks() -> void:
	var items := MinerSkins.new_unlocks()
	if items.is_empty():
		return
	_announce = UnlockAnnounce.new(items)
	_ui_layer.add_child(_announce)


## Partie lancée depuis l'éditeur (config.editor) : pas d'étoiles enregistrées, retour à l'éditeur.
func from_editor() -> bool:
	return str(config.get("editor", "")) != ""


func _editor_buttons(box: VBoxContainer) -> void:
	var again := UiKit.button(Lang.t("Rejouer"), true)
	again.pressed.connect(start)
	box.add_child(again)
	var back := UiKit.button(Lang.t("Retour à l'éditeur") if str(config.editor) == "edit" else Lang.t("Mes niveaux"))
	back.pressed.connect(func() -> void: editor_requested.emit())
	box.add_child(back)


func adventure() -> bool:
	return str(config.get("mode", "rush")) == "adventure"


## Parcours solo de la partie (Aventure ou Tutoriel), d'après le dossier du niveau.
func track() -> String:
	return Adventure.track_of(str(config.get("level", "")))


## Fin d'un niveau de l'Aventure : niveau suivant (s'il est ouvert), rejouer, liste des niveaux.
func _adventure_buttons(box: VBoxContainer, win: bool) -> void:
	var index := int(config.get("adventure_index", 0))
	var list := Adventure.levels(track())
	if win and index + 1 < list.size():
		var next := UiKit.button(Lang.t("Niveau suivant"), true)
		next.pressed.connect(func() -> void:
			config = AdventureMenu.level_config(index + 1, track())
			_round = 0
			start())
		box.add_child(next)
	var again := UiKit.button(Lang.t("Rejouer"), not win)
	again.pressed.connect(start)
	box.add_child(again)
	var menu := UiKit.button(Lang.t("Niveaux"))
	menu.pressed.connect(func() -> void: adventure_requested.emit())
	box.add_child(menu)


func _center_results() -> void:
	results.reset_size()
	results.position = (get_viewport().get_visible_rect().size - results.size) * 0.5


# --- Boucle -----------------------------------------------------------------------

func _on_stepped(events: Array[Dictionary]) -> void:
	var me := controller.miner
	if tracker != null and not online():
		tracker.on_events(events)
	for e in events:
		if e.type == "game_over":
			_show_results()
		else:
			if me != null:
				_vibrate(e, me)
			_sound(e, me)


## Effets sonores (bus SFX). Les sons du joueur local (me, null si on regarde des bots) sont joués en entier ; ceux qui
## arrivent ailleurs dans la grotte s'atténuent avec la distance au mineur suivi (voir _near_db).
func _sound(e: Dictionary, me: Miner) -> void:
	var mine := me != null and e.has("miner") and int(e.miner) == me.id
	match e.type:
		"collect":
			if mine:
				SfxPlayer.play("collect_big" if int(e.obj) == Cell.Obj.SUN_CRYSTAL else "collect")
		"death":
			if mine:
				SfxPlayer.play("death")
			else:
				_play_near("death", e.cell, -8.0)
		"exit_open":
			SfxPlayer.play("exit_open")
		"secure":
			if mine:
				SfxPlayer.play("secure")
		"dig":
			if mine:
				SfxPlayer.play("dig")
		"respawn":
			if mine:
				SfxPlayer.play("respawn")
		"pickup":
			if mine:
				SfxPlayer.play("crate_open")
		"land":
			_play_near("crystal_land" if Cell.is_crystal(int(e.obj)) else "rock_land", e.cell)
		"obj_move":
			if e.get("push", false):
				_play_near("rock_push", e.to)
		"dynamite_placed":
			_play_near("fuse", e.cell)
		"explosion":
			_play_near("explosion", e.cell, 0.0, 10.0)
		"quake":
			SfxPlayer.play("quake")
		"magic_wall_on":
			_play_near("magic_wall_on", e.cell)
		"magic_pass":
			_play_near("magic_pass", e.cell)
		"shield", "drill", "magnet", "teleport":
			_play_near(e.type, e.cell)
		"support_placed":
			_play_near("support_placed", e.cell)
		"support_destroyed":
			_play_near("support_broken", e.cell)
		"creature_death":
			_play_near("creature_death", e.cell)


## Distance (en cases) jusqu'à laquelle un son garde tout son volume, puis sur combien de cases il s'éteint.
const SOUND_FULL_CELLS := 4.0
const SOUND_FADE_CELLS := 8.0


## Joue un son situé en `cell`, atténué selon la distance au mineur suivi ; rien s'il est trop loin.
func _play_near(key: String, cell: Vector2i, volume_db: float = 0.0, fade_cells: float = SOUND_FADE_CELLS) -> void:
	if focus == null:
		return
	var d := Vector2(cell - focus.cell).length()
	var k := clampf(1.0 - (d - SOUND_FULL_CELLS) / fade_cells, 0.0, 1.0)
	if k > 0.02:
		SfxPlayer.play(key, volume_db + linear_to_db(k))


## Ambiance magma : plus forte à mesure que le mineur suivi s'approche d'une coulée (rien au-delà de
## MAGMA_HEAR_CELLS cases). Mesurée quelques fois par seconde seulement.
const MAGMA_HEAR_CELLS := 7


func _update_magma(delta: float) -> void:
	_magma_check -= delta
	if _magma_check > 0.0:
		return
	_magma_check = 0.25
	var w := session.sim.world
	var best := 99.0
	var c := focus.cell
	for dy in range(-MAGMA_HEAR_CELLS, MAGMA_HEAR_CELLS + 1):
		for dx in range(-MAGMA_HEAR_CELLS, MAGMA_HEAR_CELLS + 1):
			var p := c + Vector2i(dx, dy)
			if w.in_bounds(p) and w.terrain_at(p) == Cell.Terrain.MAGMA:
				best = minf(best, Vector2(dx, dy).length())
	var level := clampf(1.0 - (best - 1.0) / float(MAGMA_HEAR_CELLS), 0.0, 1.0) if best < 99.0 else 0.0
	SfxPlayer.magma(0.0 if session.sim.finished else level * level)


func _exit_tree() -> void:
	SfxPlayer.magma(0.0)
	Achievements.save()


## Retours haptiques pour le joueur local (réglage « Vibrations »).
func _vibrate(e: Dictionary, me: Miner) -> void:
	match e.type:
		"collect":
			if int(e.miner) == me.id:
				Haptics.pulse(Haptics.COLLECT)
		"secure":
			if int(e.miner) == me.id:
				Haptics.pulse(Haptics.SECURE)
		"death":
			if int(e.miner) == me.id:
				Haptics.pulse(Haptics.DEATH)
		"quake":
			Haptics.pulse(Haptics.EXPLOSION)
		"explosion":
			var d: Vector2i = (e.cell as Vector2i) - me.cell
			if maxi(absi(d.x), absi(d.y)) <= int(e.get("radius", 1)) + 3:
				Haptics.pulse(Haptics.EXPLOSION)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_R and not online():
		start()
	elif key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back_pressed()


## Échap ou retour Android : ouvre le menu pendant la partie, le referme s'il est ouvert ; résultats affichés
## (ou niveau introuvable) : retour direct à l'écran d'où vient la partie.
func back_pressed() -> void:
	if is_instance_valid(_announce):
		_announce.queue_free()
	elif pause_menu != null:
		close_pause_menu()
	elif session.sim != null and not results.visible:
		open_pause_menu()
	else:
		leave()


## Quitte la partie vers l'écran d'où elle vient : salon quitté en ligne, éditeur, liste des niveaux, Solo.
func leave() -> void:
	if online():
		quit_requested.emit()
	elif from_editor():
		editor_requested.emit()
	elif adventure():
		adventure_requested.emit()
	else:
		menu_requested.emit()


## Le niveau peut être recommencé depuis le menu : Aventure, Tutoriel et essai depuis l'éditeur.
func can_restart() -> bool:
	return not online() and (adventure() or from_editor())


func open_pause_menu() -> void:
	if pause_menu != null or session.sim == null or results.visible:
		return
	var level := str(config.get("level", DEFAULT_CONFIG.level))
	var title := Lang.level(str(LevelData.load_level(level, int(config.get("seed", 1))).get("name", "")))
	if adventure() and not from_editor():
		title = Lang.t("Niveau %d · %s") % [int(config.get("adventure_index", 0)) + 1, title]
	pause_menu = PauseMenu.new(title, online(), can_restart(), Lang.t("Quitter la partie") if online() else Lang.t("Abandonner"))
	pause_menu.resume_requested.connect(close_pause_menu)
	pause_menu.restart_requested.connect(func() -> void:
		close_pause_menu()
		start())
	pause_menu.quit_requested.connect(leave)
	_ui_layer.add_child(pause_menu)
	if not online():
		session.paused = true
	# Commandes coupées tant que le menu est ouvert (pavé et boutons écoutent les touchers avant l'interface).
	controller.set_touch_dir(Cell.Dir.NONE)
	controller.release_all()
	controller.set_process_unhandled_input(false)
	touch_pad.visible = false
	for b: ActionButton in buttons.values():
		b.visible = false
	pause_button.visible = false


func close_pause_menu() -> void:
	if pause_menu == null:
		return
	pause_menu.queue_free()
	pause_menu = null
	session.paused = false
	controller.set_process_unhandled_input(true)
	var human := controller.miner != null
	touch_pad.visible = human
	for action: int in buttons:
		(buttons[action] as ActionButton).visible = human and action != MinerInput.Action.SPECIAL
	pause_button.visible = true


## Téléphone : l'appli passe en arrière-plan (appel, bouton accueil) -> menu ouvert, partie en pause en solo.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and session.sim != null and not session.sim.finished:
		open_pause_menu()


func _process(delta: float) -> void:
	var sim := session.sim
	if sim == null:
		return
	pause_button.visible = pause_menu == null and not results.visible
	var m := focus
	var s := float(GameConfig.CELL_PIXELS)
	var vp := get_viewport().get_visible_rect().size
	camera.zoom = Vector2.ONE * (vp.x / (_camera_cells * s))
	# Marge du haut pour le bandeau, agrandie par l'encoche.
	camera.limit_top = -int(s * 3 + SafeArea.insets(get_viewport()).position.y / camera.zoom.y)
	if perf_label.visible:
		_update_perf(delta)
	_update_magma(delta)
	# Le mineur un peu sous le centre : on voit mieux ce qui peut tomber d'en haut (CdC §16).
	var target := renderer.miner_pos(m) - Vector2(0, s * 1.5)
	camera.position = camera.position.lerp(target, clampf(delta * 8.0, 0.0, 1.0))
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * renderer.shake
	_update_exit_arrow(delta, sim, m, vp)
	@warning_ignore("integer_division")
	var seconds := (sim.mode.remaining_ticks(sim) + GameConfig.TICK_RATE - 1) / GameConfig.TICK_RATE
	@warning_ignore("integer_division")
	var minutes := seconds / 60
	timer_label.text = "%d:%02d" % [minutes, seconds % 60]
	if seconds != _last_seconds:
		if seconds <= 10 and seconds > 0 and not sim.finished and controller.miner != null and _last_seconds >= 0:
			SfxPlayer.play("tick")
		_last_seconds = seconds
	timer_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if seconds <= 30 else Color.WHITE)
	loot_label.text = Lang.t("Butin %d   Sécurisé %d%s") % [m.carried, m.secured, "" if m.alive else "   …"]
	hud_bar.size.x = vp.x
	hud_bar.update(sim, m)
	var ranking := sim.mode.ranking(sim)
	for i in ranking.size():
		var card := rank_box.get_node_or_null("P%d" % ranking[i].id) as Label
		if card != null:
			rank_box.move_child(card, i)
			card.text = "%d. %s %d (+%d)" % [i + 1, _short(ranking[i]), ranking[i].secured, ranking[i].carried]
	(buttons[MinerInput.Action.SUPPORT] as ActionButton).set_count(m.supports)
	(buttons[MinerInput.Action.DYNAMITE] as ActionButton).set_count(m.dynamite)
	var special := buttons[MinerInput.Action.SPECIAL] as ActionButton
	special.visible = touch_pad.visible and m.special != Cell.Gadget.NONE and m.alive
	special.set_gadget(m.special)


## Porte ouverte hors champ : la flèche du bord montre la sortie la plus proche du mineur suivi.
func _update_exit_arrow(delta: float, sim: GameSimulation, m: Miner, vp: Vector2) -> void:
	var target: Variant = null
	if sim.exit_open and not sim.finished and m.alive and not results.visible and pause_menu == null:
		var cell: Variant = exit_arrow.nearest(m.cell, sim.world)
		if cell != null:
			var s := float(GameConfig.CELL_PIXELS)
			target = Vector2(cell as Vector2i) * s + Vector2(s, s) * 0.5
	var inset := SafeArea.insets(get_viewport())
	var top := inset.position.y + HudBar.HEIGHT - 24.0   # bas visible du bandeau
	var bottom := vp.y - inset.size.y
	# Au-dessus des commandes tactiles, pour ne pas les masquer.
	if touch_pad.visible:
		bottom = minf(bottom, touch_pad.home.y - 8.0)   # position de repos (le pavé flottant se déplace)
	for c: ActionButton in buttons.values():
		if c.visible:
			bottom = minf(bottom, c.position.y - 8.0)
	var area := Rect2(inset.position.x, top, vp.x - inset.position.x - inset.size.x, maxf(bottom - top, 200.0))
	exit_arrow.update_arrow(delta, target, area)


## Profilage sur téléphone : images/s, temps d'une image et appels de dessin, deux fois par seconde.
func _update_perf(delta: float) -> void:
	_perf_time += delta
	if _perf_time < 0.5:
		return
	_perf_time = 0.0
	var vp := get_viewport().get_viewport_rid()
	perf_label.text = Lang.t("%d img/s   CPU %.1f ms   GPU %.1f ms   %d dessins   %d Mo") % [Engine.get_frames_per_second(),
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)]


## Nom court pour les cartes du classement : « P2 » pour les bots, le pseudo sinon.
func _short(m: Miner) -> String:
	if m.left:
		return Lang.t("P%d parti") % (m.slot + 1)
	if m.name.begins_with("Bot"):
		return "P%d" % (m.slot + 1)
	return m.name.left(8)
