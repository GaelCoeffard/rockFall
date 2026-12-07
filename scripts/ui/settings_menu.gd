class_name SettingsMenu
extends Control
## Écran « Réglages » (phase 7, refait le 03/12 au style de l'accueil) : son, commandes tactiles, vibrations,
## affichage et performances.
## Chaque changement est enregistré et appliqué tout de suite (Settings) ; les commandes et l'affichage
## valent à partir de la prochaine partie.

signal back_requested

const PERCENTS := [["Coupé", 0], ["10 %", 10], ["20 %", 20], ["30 %", 30], ["40 %", 40], ["50 %", 50], ["60 %", 60],
	["70 %", 70], ["80 %", 80], ["90 %", 90], ["100 %", 100]]
const SIZES := [["70 %", 70], ["80 %", 80], ["90 %", 90], ["100 %", 100], ["110 %", 110], ["120 %", 120],
	["130 %", 130], ["140 %", 140]]
const OPACITIES := [["40 %", 40], ["60 %", 60], ["80 %", 80], ["100 %", 100]]
const YES_NO := [["Oui", true], ["Non", false]]
const HANDS := [["Droitier", false], ["Gaucher", true]]
const PADS := [["Fixe", false], ["Sous le pouce", true]]
const FPS := [["60 img/s", 60], ["30 img/s", 30]]
const ZOOMS := [["Proche (9)", 9], ["Normal (11)", 11], ["Large (13)", 13]]

var _box: VBoxContainer
var _rows: VBoxContainer


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var outer := HomeKit.page(self, 10, "header_settings.png")
	outer.add_child(HomeKit.title_plate("Réglages", "gear"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var pad := MarginContainer.new()   # place pour les ombres des panneaux
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(pad)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	pad.add_child(_box)

	_section("Son", "sound")
	_row("Musique", "music_volume", PERCENTS)
	_row("Effets", "sfx_volume", PERCENTS)
	_section("Commandes", "gamepad")
	_row("Taille", "controls_scale", SIZES)
	_row("Opacité", "controls_opacity", OPACITIES)
	_row("Main", "left_handed", HANDS)
	_row("Pavé", "floating_pad", PADS)
	_row("Vibrer", "vibration", YES_NO, func(v: Variant) -> void:
		if v:
			Haptics.pulse(Haptics.SECURE))
	_section("Affichage", "screen")
	_row("Vue", "camera_cells", ZOOMS)
	_row("Fluidité", "fps", FPS)
	_row("Lumières", "lights", YES_NO)
	_row("Compteur", "show_fps", YES_NO)
	var hint := HomeKit.text("30 img/s et « Lumières : Non » économisent la batterie sur les petits téléphones. "
		+ "Le compteur affiche les performances en partie.", 22, Color(0.85, 0.82, 0.9))
	hint.add_theme_constant_override("outline_size", 6)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(hint)

	var bottom := HomeKit.row()
	var reset := HomeKit.button("Par défaut", BevelStyle.Kind.STONE, 80)
	reset.pressed.connect(func() -> void:
		Settings.reset()
		_build.call_deferred())
	bottom.add_child(reset)
	var back := HomeKit.button("Retour", BevelStyle.Kind.GOLD, 80)
	back.pressed.connect(func() -> void: back_requested.emit())
	bottom.add_child(back)
	outer.add_child(bottom)


## Nouveau panneau de pierre, avec son onglet (icône + titre) en haut à gauche.
func _section(text: String, icon_name: String) -> void:
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	_box.add_child(TabbedPanel.new(HomeKit.tab(text, icon_name), HomeKit.stone_panel(_rows, 36), 28.0))


## Une ligne « < valeur > » liée à un réglage ; la valeur enregistrée est retrouvée dans les options.
func _row(caption: String, key: String, options: Array, extra := Callable()) -> void:
	var current: Variant = Settings.get_value(key)
	var index := 0
	for i in options.size():
		if options[i][1] == current:
			index = i
	_rows.add_child(HomeKit.selector(caption, "", options, index, func(v: Variant) -> void:
		Settings.set_value(key, v)
		if extra.is_valid():
			extra.call(v), true, 170.0, 44.0))
