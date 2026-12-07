class_name AdventureMenu
extends Control
## Aventure solo (CdC §10, §18) : liste des niveaux par chapitre, avec les étoiles gagnées. Un niveau s'ouvre
## quand le précédent est réussi (Adventure). Choisir un niveau montre son conseil puis le lance.
## Sert aussi au Tutoriel (07/12) : track = Adventure.TUTORIAL.

signal play_requested(config: Dictionary)
signal back_requested

var _info: Label
var _play: Button
var _chosen := -1
var track := Adventure.ADVENTURE


func _init(t := Adventure.ADVENTURE) -> void:
	track = t


## Configuration de GameScreen pour le niveau index d'un parcours (Aventure ou Tutoriel).
static func level_config(index: int, t := Adventure.ADVENTURE) -> Dictionary:
	var path: String = Adventure.levels(t)[index]
	var data := LevelData.load_json(path)
	var nick := str(Prefs.get_value("name", "Mineur"))
	return {
		"level": path,
		"mode": "adventure",
		"adventure_index": index,
		"duration_ticks": maxi(30, int(data.get("time_s", 150))) * GameConfig.TICK_RATE,
		# Graine tirée à chaque essai : caisses mystère et taupes changent d'une tentative à l'autre
		# (avant le 04/12, toujours 1 + index : la même caisse donnait toujours le même gadget).
		"seed": randi() & 0x7FFFFFFF,
		"players": [{"id": 1, "name": nick if nick != "" else "Mineur", "bot": -1, "look": MinerSkins.selected()}],
	}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.background(self)
	var box := UiKit.column(self, 14)
	box.add_child(UiKit.title(Adventure.TITLES[track], 60))
	var total := UiKit.label("★ %d / %d étoiles" % [Adventure.total_stars(track), Adventure.max_stars(track)], 30, UiKit.ACCENT)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(total)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	scroll.add_child(preload("res://scripts/ui/drag_scroll.gd").new())   # glisser le doigt n'importe où
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var levels := Adventure.levels(track)
	var chapter := ""
	var first_open := -1
	for i in levels.size():
		var data := LevelData.load_json(levels[i])
		if str(data.chapter) != chapter:
			chapter = str(data.chapter)
			var head := UiKit.label(chapter, 30, Color(0.6, 0.85, 1.0))
			list.add_child(head)
		var open := Adventure.is_open(i, track)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var b := UiKit.button("%d. %s" % [i + 1, data.name] if open else "%d. ???" % (i + 1))
		b.custom_minimum_size = Vector2(0, 80)
		b.add_theme_font_size_override("font_size", 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not open
		b.pressed.connect(_choose.bind(i))
		row.add_child(b)
		row.add_child(StarRow.new(Adventure.stars(levels[i]), 34.0))
		list.add_child(row)
		if open and Adventure.stars(levels[i]) == 0 and first_open < 0:
			first_open = i
	_info = UiKit.label("", 26)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.custom_minimum_size = Vector2(0, 110)
	box.add_child(_info)
	_play = UiKit.button("Jouer", true)
	_play.pressed.connect(func() -> void:
		if _chosen >= 0:
			play_requested.emit(level_config(_chosen, track)))
	box.add_child(_play)
	var back := UiKit.button("Retour")
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)
	if levels.is_empty():
		_info.text = "Aucun niveau trouvé."
		_play.disabled = true
	else:
		_choose(first_open if first_open >= 0 else 0)


func _choose(index: int) -> void:
	_chosen = index
	var data := LevelData.load_json(Adventure.levels(track)[index])
	var secs := int(data.get("time_s", 150))
	_info.text = "%s\nQuota : %d cristaux  ·  %d:%02d  ·  ★★★ à %d\n%s" % [data.name, int(data.quota), secs / 60, secs % 60,
		int(data.bonus), str(data.hint)]
