class_name GameScreen
extends Node
## Écran de jeu : une Ruée vers les cristaux, jusqu'à 4 mineurs (humains et bots), hors ligne ou en ligne.
## Assemble simulation, boucle, contrôles, rendu, caméra, HUD et résultats.
## Hors ligne : R recommence, Échap revient au menu, la caméra suit P1 (humain ou bot).
## En ligne (config.online) : NetSession rejoue les ticks du serveur, la caméra suit le joueur local,
## Échap quitte le salon, « Salon » revient au salon après les résultats.

signal menu_requested
signal lobby_requested
signal quit_requested

const DEFAULT_CONFIG := {
	"level": "res://data/levels/demo_01.json",
	"duration_ticks": GameConfig.RUSH_DURATION_TICKS,
	"seed": 1,
	"players": [{"id": 1, "name": "Joueur", "bot": -1}],
}

## {level, duration_ticks, seed, players: [{id, name, bot}], online, local_id} ;
## bot = -1 pour un humain, sinon BotController.Level.
var config: Dictionary = DEFAULT_CONFIG
var session: GameSession
var controller: LocalController
var bots: Array[BotController] = []
var focus: Miner                 ## mineur suivi par la caméra et le HUD (P1)
var _round := 0
var renderer: WorldRenderer
var camera: Camera2D
var touch_pad: TouchPad
var buttons := {}            ## MinerInput.Action -> ActionButton
var hud: Control
var timer_label: Label
var loot_label: Label
var rank_box: HBoxContainer
var results: PanelContainer


func _ready() -> void:
	session = NetSession.new() if online() else GameSession.new()
	add_child(session)
	controller = LocalController.new()
	add_child(controller)
	renderer = WorldRenderer.new()
	add_child(renderer)
	camera = Camera2D.new()
	add_child(camera)
	_build_ui()
	start()


func online() -> bool:
	return bool(config.get("online", false))


func start() -> void:
	var world := LevelData.load_world(str(config.get("level", DEFAULT_CONFIG.level)))
	if world == null:
		timer_label.text = "Niveau introuvable"
		return
	var players: Array = config.get("players", DEFAULT_CONFIG.players)
	players = players.slice(0, mini(players.size(), world.spawns.size()))
	# Chaque « Rejouer » change la graine : les bots ne rejouent pas exactement la même partie.
	var seed_value := int(config.get("seed", 1)) + _round * 7919
	_round += 1
	var sim := GameSimulation.new(world, players, seed_value,
		{"duration_ticks": int(config.get("duration_ticks", GameConfig.RUSH_DURATION_TICKS))})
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
		var view := GameSimulation.new(LevelData.load_world(str(config.level)), players, seed_value,
			{"duration_ticks": int(config.get("duration_ticks", GameConfig.RUSH_DURATION_TICKS))})
		controller.miner = view.miner(int(config.get("local_id", 0)))
		focus = controller.miner if controller.miner != null else view.miners[0]
		(session as NetSession).setup_online(sim, view, controller.miner.id if controller.miner != null else 0, controller)
	else:
		session.setup(sim, controllers)
	session.paused = false
	session.stepped.connect(_on_stepped)
	renderer.setup(session, focus.id)
	var s := GameConfig.CELL_PIXELS
	camera.limit_left = 0
	camera.limit_top = -s * 3                        # marge pour le HUD
	camera.limit_right = world.width * s
	camera.limit_bottom = world.height * s + s * 5   # marge pour les commandes tactiles
	camera.position = renderer.miner_pos(focus)
	camera.make_current()
	results.visible = false
	_rebuild_ranking()


# --- Interface ------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	var bar := ColorRect.new()
	bar.color = Color(0.05, 0.03, 0.06, 0.85)
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0, 170)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bar)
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
	top.add_child(timer_label)
	rank_box = HBoxContainer.new()
	rank_box.position = Vector2(16, 78)
	rank_box.add_theme_constant_override("separation", 10)
	hud.add_child(rank_box)
	touch_pad = TouchPad.new()
	touch_pad.size = Vector2(300, 300)
	hud.add_child(touch_pad)
	touch_pad.direction_changed.connect(func(d: int) -> void: controller.set_touch_dir(d))
	for spec: Array in [[MinerInput.Action.INTERACT, "Creuser", Color(0.5, 0.8, 1.0), 110.0],
			[MinerInput.Action.SUPPORT, "Étai", Color(1.0, 0.7, 0.2), 140.0],
			[MinerInput.Action.DYNAMITE, "TNT", Color(1.0, 0.3, 0.3), 140.0]]:
		var b := ActionButton.new()
		b.label = spec[1]
		b.color = spec[2]
		b.size = Vector2(spec[3], spec[3])
		var action: int = spec[0]
		b.pressed.connect(func() -> void: controller.queue_action(action))
		hud.add_child(b)
		buttons[action] = b
	_build_results(layer)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	return l


## Commandes en bas : pavé à gauche, gadgets à droite (CdC §15), recalculées si la fenêtre change.
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	touch_pad.position = Vector2(24, vp.y - touch_pad.size.y - 40)
	var sup: ActionButton = buttons[MinerInput.Action.SUPPORT]
	var dyn: ActionButton = buttons[MinerInput.Action.DYNAMITE]
	var inter: ActionButton = buttons[MinerInput.Action.INTERACT]
	dyn.position = Vector2(vp.x - dyn.size.x - 24, vp.y - dyn.size.y - 50)
	sup.position = Vector2(dyn.position.x - sup.size.x - 20, vp.y - sup.size.y - 50)
	inter.position = Vector2(vp.x - inter.size.x - 40, dyn.position.y - inter.size.y - 30)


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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.05, 0.1, 0.95)
	style.border_color = Color(1.0, 0.8, 0.3)
	style.set_border_width_all(4)
	style.set_corner_radius_all(18)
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
	var title := _label(44)
	title.text = "Fin de la Ruée !"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var rank := 1
	for m in session.sim.mode.ranking(session.sim):
		var line := _label(28)
		line.text = "%d. %s   %d pts   (%d cristaux, %d morts)" % [rank, m.name, m.secured,
			m.crystals_collected, m.deaths]
		line.add_theme_color_override("font_color", GameConfig.PLAYER_COLORS[m.slot])
		box.add_child(line)
		rank += 1
	var again := Button.new()
	again.text = "Salon" if online() else "Rejouer"
	again.add_theme_font_size_override("font_size", 34)
	again.custom_minimum_size = Vector2(0, 80)
	again.pressed.connect(func() -> void:
		if online():
			lobby_requested.emit()
		else:
			start())
	box.add_child(again)
	var menu := Button.new()
	menu.text = "Quitter le salon" if online() else "Menu"
	menu.add_theme_font_size_override("font_size", 34)
	menu.custom_minimum_size = Vector2(0, 80)
	menu.pressed.connect(func() -> void:
		if online():
			quit_requested.emit()
		else:
			menu_requested.emit())
	box.add_child(menu)
	results.visible = true
	_center_results.call_deferred()


func _center_results() -> void:
	results.reset_size()
	results.position = (get_viewport().get_visible_rect().size - results.size) * 0.5


# --- Boucle -----------------------------------------------------------------------

func _on_stepped(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "game_over":
			_show_results()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_R and not online():
		start()
	elif key.keycode == KEY_ESCAPE:
		if online():
			quit_requested.emit()
		else:
			menu_requested.emit()


func _process(delta: float) -> void:
	var sim := session.sim
	if sim == null:
		return
	var m := focus
	var s := float(GameConfig.CELL_PIXELS)
	var vp := get_viewport().get_visible_rect().size
	camera.zoom = Vector2.ONE * (vp.x / (GameConfig.CAMERA_WIDTH_CELLS * s))
	# Le mineur un peu sous le centre : on voit mieux ce qui peut tomber d'en haut (CdC §16).
	var target := renderer.miner_pos(m) - Vector2(0, s * 1.5)
	camera.position = camera.position.lerp(target, clampf(delta * 8.0, 0.0, 1.0))
	@warning_ignore("integer_division")
	var seconds := (sim.mode.remaining_ticks(sim) + GameConfig.TICK_RATE - 1) / GameConfig.TICK_RATE
	@warning_ignore("integer_division")
	var minutes := seconds / 60
	timer_label.text = "%d:%02d" % [minutes, seconds % 60]
	timer_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if seconds <= 30 else Color.WHITE)
	loot_label.text = "Butin %d   Sécurisé %d%s" % [m.carried, m.secured, "" if m.alive else "   …"]
	var ranking := sim.mode.ranking(sim)
	for i in ranking.size():
		var card := rank_box.get_node_or_null("P%d" % ranking[i].id) as Label
		if card != null:
			rank_box.move_child(card, i)
			card.text = "%d. %s %d (+%d)" % [i + 1, _short(ranking[i]), ranking[i].secured, ranking[i].carried]
	(buttons[MinerInput.Action.SUPPORT] as ActionButton).set_count(m.supports)
	(buttons[MinerInput.Action.DYNAMITE] as ActionButton).set_count(m.dynamite)


## Nom court pour les cartes du classement : « P2 » pour les bots, le pseudo sinon.
func _short(m: Miner) -> String:
	if m.left:
		return "P%d parti" % (m.slot + 1)
	if m.name.begins_with("Bot"):
		return "P%d" % (m.slot + 1)
	return m.name.left(8)
