class_name SettingsMenu
extends Control
## Écran « Réglages » (phase 7, refait le 03/12 au style de l'accueil) : son, commandes tactiles, vibrations,
## affichage et performances.
## Chaque changement est enregistré et appliqué tout de suite (Settings) ; les commandes et l'affichage
## valent à partir de la prochaine partie.

signal back_requested

static var PERCENTS := [[Lang.mark("Coupé"), 0], ["10 %", 10], ["20 %", 20], ["30 %", 30], ["40 %", 40], ["50 %", 50], ["60 %", 60],
	["70 %", 70], ["80 %", 80], ["90 %", 90], ["100 %", 100]]
const SIZES := [["70 %", 70], ["80 %", 80], ["90 %", 90], ["100 %", 100], ["110 %", 110], ["120 %", 120],
	["130 %", 130], ["140 %", 140]]
const OPACITIES := [["40 %", 40], ["60 %", 60], ["80 %", 80], ["100 %", 100]]
static var YES_NO := [[Lang.mark("Oui"), true], [Lang.mark("Non"), false]]
static var HANDS := [[Lang.mark("Droitier"), false], [Lang.mark("Gaucher"), true]]
static var PADS := [[Lang.mark("Fixe"), false], [Lang.mark("Sous le pouce"), true]]
static var FPS := [[Lang.mark("60 img/s"), 60], [Lang.mark("30 img/s"), 30]]
static var ZOOMS := [[Lang.mark("Proche (9)"), 9], [Lang.mark("Normal (11)"), 11], [Lang.mark("Large (13)"), 13]]

var _box: VBoxContainer
var _rows: VBoxContainer


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var outer := HomeKit.page(self, 10, "header_settings.png")
	outer.add_child(HomeKit.title_plate(Lang.t("Réglages"), "gear"))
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

	_section(Lang.t("Son"), "sound")
	_row(Lang.t("Musique"), "music_volume", PERCENTS)
	_row(Lang.t("Effets"), "sfx_volume", PERCENTS)
	_section(Lang.t("Commandes"), "gamepad")
	_row(Lang.t("Taille"), "controls_scale", SIZES)
	_row(Lang.t("Opacité"), "controls_opacity", OPACITIES)
	_row(Lang.t("Main"), "left_handed", HANDS)
	_row(Lang.t("Pavé"), "floating_pad", PADS)
	_row(Lang.t("Vibrer"), "vibration", YES_NO, func(v: Variant) -> void:
		if v:
			Haptics.pulse(Haptics.SECURE))
	_section(Lang.t("Affichage"), "screen")
	_row(Lang.t("Vue"), "camera_cells", ZOOMS)
	_row(Lang.t("Fluidité"), "fps", FPS)
	_row(Lang.t("Lumières"), "lights", YES_NO)
	_row(Lang.t("Compteur"), "show_fps", YES_NO)
	_language_row()
	var hint := HomeKit.text(Lang.t("30 img/s et « Lumières : Non » économisent la batterie sur les petits téléphones. "
		+ "Le compteur affiche les performances en partie."), 22, Color(0.85, 0.82, 0.9))
	hint.add_theme_constant_override("outline_size", 6)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(hint)

	var bottom := HomeKit.row()
	var reset := HomeKit.button(Lang.t("Par défaut"), BevelStyle.Kind.STONE, 80)
	reset.pressed.connect(func() -> void:
		Settings.reset()
		_build.call_deferred())
	bottom.add_child(reset)
	var back := HomeKit.button(Lang.t("Retour"), BevelStyle.Kind.GOLD, 80)
	back.pressed.connect(func() -> void: back_requested.emit())
	bottom.add_child(back)
	outer.add_child(bottom)


## Langue : celle du système tant que le joueur n'en a pas choisi une ; le menu est reconstruit dans la
## nouvelle langue.
func _language_row() -> void:
	var options: Array = []
	var index := 0
	for l: Array in Lang.LANGUAGES:
		if l[0] == Lang.current():
			index = options.size()
		options.append([l[1], l[0]])
	_rows.add_child(HomeKit.selector(Lang.t("Langue"), "", options, index, func(v: Variant) -> void:
		Settings.set_value("language", v)
		_build.call_deferred(), true, 170.0, 44.0))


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
