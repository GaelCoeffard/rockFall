class_name SoloMenu
extends Control
## Écran « Solo » (03/12) : on choisit entre le Tutoriel (07/12 : les niveaux d'apprentissage), l'Aventure
## (niveaux, étoiles, chapeaux à débloquer) et une partie libre contre des bots (OfflineMenu : mode, grotte,
## durée, nombre de joueurs).

signal tutorial_requested
signal adventure_requested
signal free_requested
signal back_requested


func _ready() -> void:
	var box := HomeKit.page(self, 14)
	box.add_child(HomeKit.title_plate(Lang.t("Solo"), "gamepad"))
	box.add_child(HomeKit.flex(1.0))

	var tutorial := _choice(Lang.t("Tutoriel"), BevelStyle.Kind.STONE, "pickaxes",
		Lang.t("Apprends les règles en 16 grottes : rochers, bêtes, étais, dynamite, magma…"))
	_add_stars(tutorial, Adventure.TUTORIAL, BevelStyle.Kind.STONE)
	tutorial.get_meta("button").pressed.connect(func() -> void: tutorial_requested.emit())
	box.add_child(tutorial)

	var adventure := _choice(Lang.t("Aventure"), BevelStyle.Kind.GREEN, "scroll",
		Lang.t("Des grottes à finir une à une, avec des étoiles et des chapeaux à gagner."))
	_add_stars(adventure, Adventure.ADVENTURE, BevelStyle.Kind.GREEN)
	adventure.get_meta("button").pressed.connect(func() -> void: adventure_requested.emit())
	box.add_child(adventure)

	var free := _choice(Lang.t("Partie libre"), BevelStyle.Kind.GOLD, "players",
		Lang.t("Toi et jusqu'à 3 bots : choisis le mode, la grotte et la durée."))
	free.get_meta("button").pressed.connect(func() -> void: free_requested.emit())
	box.add_child(free)

	box.add_child(HomeKit.flex(1.4))
	var back := HomeKit.button(Lang.t("Retour"), BevelStyle.Kind.STONE, 74)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 400
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)


## Étoile et compteur « gagnées / possibles » du parcours, à droite du titre d'un choix.
func _add_stars(choice: VBoxContainer, track: String, kind: BevelStyle.Kind) -> void:
	var count := HomeKit.text("%d / %d" % [Adventure.total_stars(track), Adventure.max_stars(track)], 34)
	count.add_theme_color_override("font_outline_color", BevelStyle.PALETTES[kind].outline)
	count.add_theme_constant_override("outline_size", 10)
	var line: HBoxContainer = choice.get_meta("line")
	var star := Control.new()
	star.custom_minimum_size = Vector2(42, 42)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.draw.connect(func() -> void: StarRow.draw_star(star, star.size * 0.5, 21.0, true))
	line.add_child(star)
	line.add_child(count)


## Grand bouton (illustration à gauche, titre centré) suivi d'une phrase d'explication.
## Méta « button » : le bouton ; « line » : la ligne du titre (pour y ajouter des éléments).
func _choice(title: String, kind: BevelStyle.Kind, icon_name: String, about: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var b := HomeKit.button("", kind, 128, 140, HomeKit.icon(icon_name, 1.1))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 140
	line.offset_bottom = -8
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 14)
	var t := HomeKit.text(title, 52)
	t.add_theme_color_override("font_outline_color", BevelStyle.PALETTES[kind].outline)
	t.add_theme_constant_override("outline_size", 12)
	line.add_child(t)
	b.add_child(line)
	b.button_down.connect(func() -> void: line.position.y = 4)
	b.button_up.connect(func() -> void: line.position.y = 0)
	v.add_child(b)
	var hint := HomeKit.text(about, 24, Color(0.88, 0.85, 0.92))
	hint.add_theme_constant_override("outline_size", 6)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	v.set_meta("button", b)
	v.set_meta("line", line)
	return v
