extends Control
## Éditeur de skins (PC seulement, 10/12) : ouvert depuis le menu de l'éditeur de niveaux (bouton « Skins »).
## Montre un mineur assemblé comme dans le jeu (corps, cheveux, costume, couvre-chef : voir MinerSkins._bake et
## shaders/miner_skin.gdshader), tous les éléments même pas débloqués, dans la direction choisie, en animation
## ou image par image, avec le nom des planches utilisées.
## Retouche : décaler une image (une case de 128 x 160) d'un calque de quelques pixels ; le masque de couleur du
## calque (_mask.png) est décalé pareil. Rien d'autre n'est touché dans la planche. Enregistrement seulement quand
## le jeu est lancé depuis l'éditeur Godot (res:// est alors le dossier du projet) ; l'original de chaque planche
## est d'abord copié dans output/skins_sauvegardes/<date>/ et chaque décalage est noté dans
## output/skins_sauvegardes/journal.txt (pour reporter le décalage sur les copies @2x de art/calques_mineur, x2).
## Déblocage : le seuil d'étoiles d'une tenue ou d'un chapeau (condition ["stars", n]) se règle ici ; Enregistrer
## l'écrit dans le catalogue de scripts/rendering/miner_skins.gd (donnée du jeu, exportée avec lui).
## Pas de class_name (chargé par main.gd avec preload).

signal back_requested

const W := MinerSkins.W
const H := MinerSkins.H
const DIR := MinerSkins.DIR
const DIRECTIONS := [["Face", 0], ["Gauche", 1], ["Droite", 2], ["Dos", 3]]
const SPEEDS := [["100 ms (jeu)", 100], ["160 ms", 160], ["250 ms", 250], ["500 ms", 500]]
const ZOOM := 3.0
const BACKUP_DIR := "res://output/skins_sauvegardes"
## Rôles des calques, dans l'ordre de dessin du shader.
const ROLE_NAMES := {"body": "Corps", "hair": "Cheveux", "suit": "Costume", "hat": "Chapeau", "body_mask": "Masque du corps"}

## Pour les tests : dossier où écrire à la place du projet (planches et sauvegardes). Vide = le projet.
var write_root := ""

var _gender := 0
var _costume := 0
var _helmet := 0          ## MinerSkins.NO_HELMET : tête nue
var _slot := 0            ## place pour la couleur (MinerSkins.SOLO ou 0..3)
var _row := 0
var _col := 0
var _playing := true
var _speed := 100
var _elapsed := 0.0
var _onion := false
var _grid := true
var _alone := false       ## calque choisi seul (sans les autres ni recoloration)
var _mirror := false      ## décaler aussi la même image dans l'autre profil
var _step := 1
var _edit_role := "hat"
var _dirty := {}          ## chemin res:// -> true : planches modifiées pas encore enregistrées
var _images := {}         ## chemin res:// -> Image de travail
var _textures := {}       ## chemin res:// -> ImageTexture (mise à jour après chaque décalage)
var _undo: Array = []     ## [{chemin: Image avant}, ...]
var _backed_up := {}      ## chemins déjà sauvegardés pendant cette visite
var _back_armed := false
var _layers := {}         ## rôle -> {path, mask} pour la combinaison affichée
var _journal_pending: Array = []   ## lignes du journal des décalages pas encore enregistrés

var _vp: SubViewport
var _mat: ShaderMaterial
var _preview: Control
var _strip: Control
var _files_label: RichTextLabel
var _bbox_label: Label
var _frame_label: Label
var _play_button: Button
var _status: Label
var _helmet_row: Control
var _role_row: HBoxContainer
var _mirror_check: CheckButton
var _dir_buttons: Array[Button] = []
var _unlock_box: VBoxContainer
var _stars_dirty := {}    ## « costume:viking » -> nouveau seuil d'étoiles pas encore écrit dans miner_skins.gd


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var look := MinerSkins.selected()
	_gender = MinerSkins.gender_of(look)
	_costume = MinerSkins.costume_of(look)
	_helmet = MinerSkins.helmet_of(look)
	_slot = MinerSkins.SOLO
	UiKit.background(self)
	var outer := UiKit.column(self, 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	outer.add_child(head)
	var title := UiKit.title("Éditeur de skins", 52)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var back := UiKit.button("Retour")
	back.custom_minimum_size = Vector2(170, 76)
	back.add_theme_font_size_override("font_size", 30)
	back.pressed.connect(go_back)
	head.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	_build_choices(box)
	_build_view(box)
	_build_playback(box)
	_build_files(box)
	_build_edit(box)
	_build_viewport()
	_apply_combo()


# ---------------------------------------------------------------- construction de l'écran

func _build_choices(box: VBoxContainer) -> void:
	box.add_child(_small_selector("Corps", MinerSkins.GENDERS.map(func(g: Dictionary) -> Array:
		return [g.name, MinerSkins.GENDERS.find(g)]), _gender, func(v: Variant) -> void:
			_gender = int(v)
			_apply_combo()))
	var costumes := [["(aucune)", MinerSkins.NO_COSTUME]]
	for i in MinerSkins.COSTUMES.size():
		costumes.append([MinerSkins.COSTUMES[i].name + _lock_mark("costume", i), i])
	box.add_child(_small_selector("Tenue", costumes, _costume + 1, func(v: Variant) -> void:
		_costume = int(v)
		_apply_combo()))
	var helmets := [["(tête nue)", MinerSkins.NO_HELMET]]
	for i in MinerSkins.HELMETS.size():
		helmets.append([MinerSkins.HELMETS[i].name + _lock_mark("helmet", i), i])
	_helmet_row = _small_selector("Chapeau", helmets, _helmet + 1, func(v: Variant) -> void:
		_helmet = int(v)
		_apply_combo())
	box.add_child(_helmet_row)
	var slots := [["Solo", MinerSkins.SOLO]]
	for i in MinerSkins.TINTS.size():
		slots.append(["J%d" % (i + 1), i])
	box.add_child(_small_selector("Couleur", slots, 0, func(v: Variant) -> void:
		_slot = int(v)
		_apply_combo()))
	_unlock_box = VBoxContainer.new()
	_unlock_box.add_theme_constant_override("separation", 4)
	box.add_child(_unlock_box)
	var dirs := HBoxContainer.new()
	dirs.add_theme_constant_override("separation", 8)
	box.add_child(dirs)
	var group := ButtonGroup.new()
	for d: Array in DIRECTIONS:
		var b := _small_button(str(d[0]))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = int(d[1]) == _row
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_row = int(d[1])
			_refresh())
		dirs.add_child(b)
		_dir_buttons.append(b)


func _build_view(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(W, H) * ZOOM
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.draw.connect(_draw_preview)
	row.add_child(_preview)
	# Les 4 images de la direction, en petit : un clic choisit l'image.
	_strip = Control.new()
	_strip.custom_minimum_size = Vector2(W * 0.75, H * 3.0)
	_strip.draw.connect(_draw_strip)
	_strip.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_set_frame(clampi(int(e.position.y / (H * 0.75)), 0, 3), true))
	row.add_child(_strip)
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 6)
	box.add_child(toggles)
	for spec: Array in [["Grille", "_grid"], ["Pelure", "_onion"], ["Calque seul", "_alone"]]:
		var c := CheckButton.new()
		c.text = spec[0]
		c.add_theme_font_size_override("font_size", 24)
		c.button_pressed = bool(get(spec[1]))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var prop: String = spec[1]
		c.toggled.connect(func(on: bool) -> void:
			set(prop, on)
			_refresh())
		toggles.add_child(c)
	_bbox_label = UiKit.label("", 20, Color(0.8, 0.85, 0.9))
	_bbox_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_bbox_label)


func _build_playback(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var prev := _small_button("◀")
	prev.custom_minimum_size = Vector2(90, 70)
	prev.pressed.connect(func() -> void: _set_frame(posmod(_col - 1, 4), true))
	row.add_child(prev)
	_play_button = _small_button("Pause")
	_play_button.custom_minimum_size = Vector2(150, 70)
	_play_button.pressed.connect(func() -> void:
		_playing = not _playing
		_refresh())
	row.add_child(_play_button)
	var next := _small_button("▶")
	next.custom_minimum_size = Vector2(90, 70)
	next.pressed.connect(func() -> void: _set_frame(posmod(_col + 1, 4), true))
	row.add_child(next)
	_frame_label = UiKit.label("", 26, UiKit.ACCENT)
	_frame_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_frame_label)
	box.add_child(_small_selector("Vitesse", SPEEDS, 0, func(v: Variant) -> void: _speed = int(v)))
	var keys := UiKit.label("Clavier : Espace lecture/pause, Q / D image précédente / suivante, "
		+ "flèches = décaler le calque choisi.", 18, Color(0.7, 0.7, 0.75))
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(keys)


func _build_files(box: VBoxContainer) -> void:
	box.add_child(UiKit.label("Planches utilisées", 28, Color(0.6, 0.85, 1.0)))
	_files_label = RichTextLabel.new()
	_files_label.bbcode_enabled = true
	_files_label.fit_content = true
	_files_label.scroll_active = false
	_files_label.selection_enabled = true
	_files_label.add_theme_font_size_override("normal_font_size", 20)
	_files_label.add_theme_font_size_override("bold_font_size", 20)
	box.add_child(_files_label)


func _build_edit(box: VBoxContainer) -> void:
	box.add_child(UiKit.label("Décaler l'image affichée", 28, Color(0.6, 0.85, 1.0)))
	_role_row = HBoxContainer.new()
	_role_row.add_theme_constant_override("separation", 6)
	box.add_child(_role_row)
	box.add_child(_small_selector("Pixels", [[1, 1], [2, 2], [3, 3], [4, 4], [6, 6], [8, 8]], 0,
		func(v: Variant) -> void: _step = int(v)))
	var arrows := HBoxContainer.new()
	arrows.add_theme_constant_override("separation", 8)
	arrows.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(arrows)
	for spec: Array in [["←", Vector2i.LEFT], ["↑", Vector2i.UP], ["↓", Vector2i.DOWN], ["→", Vector2i.RIGHT]]:
		var b := _small_button(spec[0])
		b.custom_minimum_size = Vector2(110, 76)
		b.add_theme_font_size_override("font_size", 40)
		var d: Vector2i = spec[1]
		b.pressed.connect(func() -> void: shift(d * _step))
		arrows.add_child(b)
	_mirror_check = CheckButton.new()
	_mirror_check.text = "Aussi la même image de l'autre profil (miroir)"
	_mirror_check.add_theme_font_size_override("font_size", 22)
	_mirror_check.toggled.connect(func(on: bool) -> void: _mirror = on)
	box.add_child(_mirror_check)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	var undo := _small_button("Annuler")
	undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo.pressed.connect(undo_last)
	actions.add_child(undo)
	var save := _small_button("Enregistrer", true)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.disabled = not can_save()
	save.pressed.connect(save_all)
	actions.add_child(save)
	_status = UiKit.label("" if can_save() else "Enregistrement possible seulement en lançant le jeu depuis l'éditeur Godot.",
		22, Color(1.0, 0.85, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)


## Planche complète assemblée par le shader du jeu (mise à jour à chaque image : 512 x 640, c'est léger).
func _build_viewport() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/miner_skin.gdshader")
	_vp = SubViewport.new()
	_vp.size = Vector2i(W * 4, H * 4)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(_vp.size)
	rect.material = _mat
	_vp.add_child(rect)
	add_child(_vp)


func _small_button(text: String, primary := false) -> Button:
	var b := UiKit.button(text, primary)
	b.custom_minimum_size = Vector2(0, 66)
	b.add_theme_font_size_override("font_size", 26)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _small_selector(caption: String, options: Array, index: int, on_change: Callable) -> HBoxContainer:
	var row := UiKit.selector(caption, options, index, on_change)
	for c: Node in row.get_children():
		if c is Button:
			(c as Button).custom_minimum_size = Vector2(80, 62)
			(c as Button).focus_mode = Control.FOCUS_NONE
		elif c is Label:
			(c as Label).add_theme_font_size_override("font_size", 26)
	return row


func _lock_mark(kind: String, i: int) -> String:
	var ok := MinerSkins.costume_unlocked(i) if kind == "costume" else MinerSkins.helmet_unlocked(i)
	return "" if ok else " (bloqué)"


# ---------------------------------------------------------------- déblocage (seuil d'étoiles)

## Lignes « Déblocage » de la tenue et du chapeau affichés : seuil d'étoiles réglable quand la condition est
## ["stars", n] (écrit dans scripts/rendering/miner_skins.gd par Enregistrer), sinon la condition en clair.
func _build_unlocks() -> void:
	for c: Node in _unlock_box.get_children():
		c.queue_free()
	var items: Array = []
	if _costume >= 0:
		items.append(["costume", _costume])
	var h := _worn_helmet()
	if h >= 0 and not (_costume >= 0 and MinerSkins.COSTUMES[_costume].get("full", false)):
		items.append(["helmet", h])
	for it: Array in items:
		var kind: String = it[0]
		var i: int = it[1]
		var entry: Dictionary = (MinerSkins.COSTUMES if kind == "costume" else MinerSkins.HELMETS)[i]
		var u := MinerSkins.unlock_of(kind, i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_unlock_box.add_child(row)
		var cap := UiKit.label("%s :" % entry.name, 22, Color(0.6, 0.85, 1.0))
		row.add_child(cap)
		if u.is_empty() or str(u[0]) != "stars":
			var t := UiKit.label(MinerSkins.unlock_text(u), 20)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(t)
			continue
		var key := MinerSkins.item_key(kind, i)
		var value := UiKit.label("", 24, UiKit.ACCENT)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var show := func() -> void:
			value.text = "%d étoiles%s" % [int(MinerSkins.unlock_of(kind, i)[1]), " *" if _stars_dirty.has(key) else ""]
		show.call()
		for d: int in [-5, -1]:
			row.add_child(_stars_button(d, kind, i, show))
		row.add_child(value)
		for d: int in [1, 5]:
			row.add_child(_stars_button(d, kind, i, show))


func _stars_button(d: int, kind: String, i: int, show: Callable) -> Button:
	var b := _small_button("%+d" % d)
	b.custom_minimum_size = Vector2(66, 54)
	b.add_theme_font_size_override("font_size", 22)
	b.disabled = not can_save()
	b.pressed.connect(func() -> void:
		var key := MinerSkins.item_key(kind, i)
		var n := clampi(int(MinerSkins.unlock_of(kind, i)[1]) + d, 1, 999)
		MinerSkins.stars_override[key] = n
		_stars_dirty[key] = n
		show.call()
		_set_status("Seuil d'étoiles changé (pas encore enregistré) : appuie sur Enregistrer."))
	return b


## Remplace le seuil d'étoiles de l'élément id dans le catalogue (COSTUMES ou HELMETS) du texte de
## miner_skins.gd : seulement le "unlock": ["stars", n] de cette entrée (pas old_unlock). "" si introuvable.
static func replace_stars(src: String, kind: String, id: String, n: int) -> String:
	var start := src.find("const COSTUMES := [" if kind == "costume" else "const HELMETS := [")
	if start < 0:
		return ""
	var at := src.find('{"id": "%s"' % id, start)
	if at < 0:
		return ""
	var next := src.find('{"id": ', at + 1)
	var re := RegEx.create_from_string('(?<!old_)"unlock": \\["stars", (\\d+)\\]')
	var m := re.search(src, at, next if next >= 0 else -1)
	if m == null:
		return ""
	return src.substr(0, m.get_start(1)) + str(n) + src.substr(m.get_end(1))


func _save_stars() -> String:
	if _stars_dirty.is_empty():
		return ""
	var res_path := "res://scripts/rendering/miner_skins.gd"
	var file := _out_path(res_path)
	var src := FileAccess.get_file_as_string(file if FileAccess.file_exists(file) else ProjectSettings.globalize_path(res_path))
	var done: Array = []
	for key: String in _stars_dirty:
		var kind := key.get_slice(":", 0)
		var id := key.get_slice(":", 1)
		var out := replace_stars(src, kind, id, int(_stars_dirty[key]))
		if out == "":
			return "Seuil introuvable pour %s dans miner_skins.gd." % key
		src = out
		done.append("%s = %d" % [id, int(_stars_dirty[key])])
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return "Impossible d'écrire miner_skins.gd."
	f.store_string(src)
	f.close()
	_stars_dirty.clear()
	_build_unlocks()
	return "Seuils écrits dans miner_skins.gd : %s." % ", ".join(done)


# ---------------------------------------------------------------- calques

## Planches de la combinaison choisie : rôle -> {path, mask (ou "")}. Même choix de fichiers que MinerSkins._bake.
static func layers_for(gender: int, costume: int, helmet: int) -> Dictionary:
	var out := {}
	var femme := gender == 1
	var dir := DIR + str(MinerSkins.GENDERS[gender].dir)
	var bare := helmet < 0 or helmet >= MinerSkins.HELMETS.size()
	var has_suit := costume >= 0 and costume < MinerSkins.COSTUMES.size()
	if femme:
		var hid: String = "nue" if bare or MinerSkins.HELMETS[helmet].get("bare", false) else str(MinerSkins.HELMETS[helmet].id)
		out["body"] = {"path": dir + "body_%s.png" % hid, "mask": ""}
		out["hair"] = {"path": dir + "hair_%s.png" % hid, "mask": ""}
	else:
		out["body"] = {"path": DIR + ("body_bare.png" if bare else str(MinerSkins.HELMETS[helmet].body)), "mask": ""}
	if has_suit:
		var c: Dictionary = MinerSkins.COSTUMES[costume]
		if c.has("body_mask"):
			out["body_mask"] = {"path": dir + "body_mask.png" if femme else DIR + str(c.body_mask), "mask": ""}
		out["suit"] = {"path": dir + "%s_suit.png" % c.id if femme else DIR + str(c.texture),
			"mask": dir + "%s_suit_mask.png" % c.id if femme else DIR + str(c.mask)}
	if not bare:
		var h: Dictionary = MinerSkins.HELMETS[helmet]
		out["hat"] = {"path": dir + "%s_hat.png" % h.id if femme else DIR + str(h.texture),
			"mask": dir + "%s_hat_mask.png" % h.id if femme else DIR + str(h.mask)}
	return out


## Couvre-chef réellement porté (une tenue complète impose le sien, comme en jeu).
func _worn_helmet() -> int:
	if _costume >= 0 and MinerSkins.COSTUMES[_costume].get("full", false):
		return int(MinerSkins.COSTUMES[_costume].helmet)
	return _helmet


func _apply_combo() -> void:
	_layers = layers_for(_gender, _costume, _worn_helmet())
	var editable := _editable_roles()
	if not editable.has(_edit_role):
		_edit_role = "hat" if editable.has("hat") else ("suit" if editable.has("suit") else "body")
	for c: Node in _role_row.get_children():
		c.queue_free()
	var group := ButtonGroup.new()
	for role: String in editable:
		var b := _small_button(str(ROLE_NAMES[role]))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = role == _edit_role
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_edit_role = role
			_refresh())
		_role_row.add_child(b)
	_build_unlocks()
	var femme := _gender == 1
	_mat.set_shader_parameter("has_hair", femme)
	_mat.set_shader_parameter("body", _texture(_layers.body.path))
	if femme:
		_mat.set_shader_parameter("hair", _texture(_layers.hair.path))
	var has_suit := _layers.has("suit")
	_mat.set_shader_parameter("has_suit", has_suit)
	_mat.set_shader_parameter("has_body_mask", _layers.has("body_mask"))
	if _layers.has("body_mask"):
		_mat.set_shader_parameter("body_mask", _texture(_layers.body_mask.path))
	if has_suit:
		_mat.set_shader_parameter("suit", _texture(_layers.suit.path))
		_mat.set_shader_parameter("suit_mask", _texture(_layers.suit.mask))
		_mat.set_shader_parameter("tint", MinerSkins._tint(MinerSkins.COSTUMES[_costume], _tint_slot()))
	var has_hat := _layers.has("hat")
	_mat.set_shader_parameter("has_helmet", has_hat)
	if has_hat:
		_mat.set_shader_parameter("helmet", _texture(_layers.hat.path))
		_mat.set_shader_parameter("helmet_mask", _texture(_layers.hat.mask))
		_mat.set_shader_parameter("helmet_tint", MinerSkins._tint(MinerSkins.HELMETS[_worn_helmet()], _tint_slot()))
	_refresh()


func _tint_slot() -> int:
	return MinerSkins.SOLO if _slot == MinerSkins.SOLO else posmod(_slot, MinerSkins.TINTS.size())


## Calques qu'on peut décaler (le masque du corps suit le costume : il n'est pas proposé seul).
func _editable_roles() -> Array:
	return ["hat", "suit", "body", "hair"].filter(func(r: String) -> bool: return _layers.has(r))


## Image de travail d'une planche, lue sur le disque (le PNG lui-même, pas la version importée par Godot).
func image(path: String) -> Image:
	if not _images.has(path):
		var img := Image.new()
		var file := _disk_path(path)
		if not FileAccess.file_exists(file) or img.load(file) != OK:
			var tex: Texture2D = load(path)
			img = tex.get_image() if tex != null else Image.create(W * 4, H * 4, false, Image.FORMAT_RGBA8)
		_images[path] = img
	return _images[path]


func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = ImageTexture.create_from_image(image(path))
	return _textures[path]


func _disk_path(path: String) -> String:
	if write_root != "":
		var p := write_root.path_join(path.trim_prefix("res://"))
		if FileAccess.file_exists(p):
			return p
	return ProjectSettings.globalize_path(path)


# ---------------------------------------------------------------- dessin

func _process(delta: float) -> void:
	if _playing:
		_elapsed += delta * 1000.0
		if _elapsed >= _speed:
			_elapsed = fmod(_elapsed, float(_speed))
			_set_frame((_col + 1) % 4, false)
	_preview.queue_redraw()
	_strip.queue_redraw()


func _set_frame(col: int, stop: bool) -> void:
	_col = col
	if stop:
		_playing = false
	_refresh()


func _refresh() -> void:
	if _play_button == null:
		return
	_play_button.text = "Pause" if _playing else "Lecture"
	_frame_label.text = "%s · image %d / 4" % [DIRECTIONS[_row][0], _col + 1]
	_mirror_check.visible = _row == 1 or _row == 2
	_files_label.text = _files_text()
	_bbox_label.text = _bbox_text()
	_preview.queue_redraw()
	_strip.queue_redraw()


func _cell(col: int, row: int) -> Rect2:
	return Rect2(col * W, row * H, W, H)


func _draw_checker(ci: Control, r: Rect2, cell: float) -> void:
	ci.draw_rect(r, Color(0.22, 0.22, 0.26))
	var nx := int(ceil(r.size.x / cell))
	var ny := int(ceil(r.size.y / cell))
	for y in ny:
		for x in nx:
			if (x + y) % 2 == 0:
				var p := r.position + Vector2(x, y) * cell
				ci.draw_rect(Rect2(p, Vector2(cell, cell)).intersection(r), Color(0.28, 0.28, 0.32))


## Ce qu'on montre : la planche assemblée, ou le calque choisi seul.
func _shown_texture() -> Texture2D:
	if _alone and _layers.has(_edit_role):
		return _texture(_layers[_edit_role].path)
	return _vp.get_texture()


func _draw_preview() -> void:
	var r := Rect2(Vector2.ZERO, _preview.size)
	_draw_checker(_preview, r, 8.0 * ZOOM)
	var tex := _shown_texture()
	if _onion:
		_preview.draw_texture_rect_region(tex, r, _cell(posmod(_col - 1, 4), _row), Color(1, 0.6, 0.6, 0.35))
	_preview.draw_texture_rect_region(tex, r, _cell(_col, _row), Color(1, 1, 1, 0.75) if _onion else Color.WHITE)
	if _grid:
		for x in range(8, W, 8):
			var c := Color(1, 1, 1, 0.22 if x == W / 2 else 0.07)
			_preview.draw_line(Vector2(x, 0) * ZOOM, Vector2(x, H) * ZOOM, c)
		for y in range(8, H, 8):
			_preview.draw_line(Vector2(0, y) * ZOOM, Vector2(W, y) * ZOOM, Color(1, 1, 1, 0.07))
		# pieds du personnage (MinerSkins.NEW_FEET)
		_preview.draw_line(Vector2(0, MinerSkins.NEW_FEET) * ZOOM, Vector2(W, MinerSkins.NEW_FEET) * ZOOM,
			Color(0.4, 0.9, 1.0, 0.35))
	# cadre du calque choisi dans cette image
	var bb := _bbox(_edit_role, _col, _row)
	if bb.has_area():
		_preview.draw_rect(Rect2(Vector2(bb.position) * ZOOM, Vector2(bb.size) * ZOOM), Color(1.0, 0.8, 0.2, 0.6), false, 2.0)
	_preview.draw_rect(r, UiKit.ACCENT, false, 2.0)


func _draw_strip() -> void:
	var s := 0.75
	var tex := _shown_texture()
	for i in 4:
		var r := Rect2(0, i * H * s, W * s, H * s)
		_draw_checker(_strip, r.grow(-2), 8.0)
		_strip.draw_texture_rect_region(tex, r.grow(-2), _cell(i, _row))
		_strip.draw_rect(r.grow(-2), UiKit.ACCENT if i == _col else Color(1, 1, 1, 0.2), false, 3.0 if i == _col else 1.0)
		_strip.draw_string(get_theme_default_font(), r.position + Vector2(6, 22), str(i + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.7))


## Cadre (en pixels de la case) du calque role dans l'image (col, row) : pixels assez opaques.
func _bbox(role: String, col: int, row: int) -> Rect2i:
	if not _layers.has(role):
		return Rect2i()
	var img := image(_layers[role].path)
	var reg := img.get_region(Rect2i(col * W, row * H, W, H))
	if not reg.detect_alpha():
		return Rect2i(0, 0, W, H) if not reg.is_invisible() else Rect2i()
	return reg.get_used_rect()


func _bbox_text() -> String:
	if not _layers.has(_edit_role):
		return ""
	var parts: Array = []
	for c in 4:
		var bb := _bbox(_edit_role, c, _row)
		var t := "vide" if not bb.has_area() else "%d,%d → %d,%d" % [bb.position.x, bb.position.y, bb.end.x - 1, bb.end.y - 1]
		parts.append(("[%d] : " if c == _col else "%d : ") % (c + 1) + t)
	return "%s (cadre jaune), coin haut-gauche → bas-droite :\n%s\n%s" % [ROLE_NAMES[_edit_role],
		"      ".join(parts.slice(0, 2)), "      ".join(parts.slice(2, 4))]


func _files_text() -> String:
	var lines: Array = []
	for role: String in ["body", "hair", "body_mask", "suit", "hat"]:
		if not _layers.has(role):
			continue
		var e: Dictionary = _layers[role]
		var name := str(e.path).trim_prefix("res://")
		if _dirty.has(e.path):
			name += " *"
		var line := "%s : %s" % [ROLE_NAMES[role], name]
		if str(e.mask) != "":
			line += "  +  " + str(e.mask).get_file() + (" *" if _dirty.has(e.mask) else "")
		lines.append("[b]%s[/b]" % line if role == _edit_role else line)
	if not _dirty.is_empty():
		lines.append("[color=#ffd27f]* modifiée, pas encore enregistrée[/color]")
	return "\n".join(lines)


# ---------------------------------------------------------------- retouche

func can_save() -> bool:
	return write_root != "" or OS.has_feature("editor")


## Décale de d pixels l'image affichée du calque choisi, et son masque (et l'image miroir si demandé).
func shift(d: Vector2i) -> void:
	if not _layers.has(_edit_role) or d == Vector2i.ZERO:
		return
	var e: Dictionary = _layers[_edit_role]
	var paths := [str(e.path)]
	if str(e.mask) != "":
		paths.append(str(e.mask))
	var before := {}
	for p: String in paths:
		before[p] = image(p).duplicate()
	_undo.append(before)
	var lost := 0
	for p: String in paths:
		var n := _shift_cell(image(p), _col, _row, d)
		if p == str(e.path):
			lost += n
		if _mirror and (_row == 1 or _row == 2):
			var n2 := _shift_cell(image(p), _col, 3 - _row, Vector2i(-d.x, d.y))
			if p == str(e.path):
				lost += n2
		_dirty[p] = true
		(_texture(p) as ImageTexture).update(image(p))
	var txt := "%s, image %d %s : décalé de %s." % [ROLE_NAMES[_edit_role], _col + 1, DIRECTIONS[_row][0], _vec_text(d)]
	if _mirror and (_row == 1 or _row == 2):
		txt += " (et la même image en %s)" % DIRECTIONS[3 - _row][0]
	if lost > 0:
		txt += " Attention : %d pixels sortis de la case (perdus)." % lost
	_journal_pending.append("%s\t%s\t%s\timage %d\t%s%s" % [Time.get_datetime_string_from_system(), e.path,
		DIRECTIONS[_row][0], _col + 1, _vec_text(d), " +miroir" if _mirror and (_row == 1 or _row == 2) else ""])
	_set_status(txt)
	_refresh()


static func _vec_text(d: Vector2i) -> String:
	var parts: Array = []
	if d.x != 0:
		parts.append("%d px %s" % [absi(d.x), "à droite" if d.x > 0 else "à gauche"])
	if d.y != 0:
		parts.append("%d px %s" % [absi(d.y), "vers le bas" if d.y > 0 else "vers le haut"])
	return ", ".join(parts)


## Décale le contenu de la case (col, row) de d pixels ; ce qui sort de la case est perdu, ce qui entre est vide.
## Renvoie le nombre de pixels visibles perdus.
static func _shift_cell(img: Image, col: int, row: int, d: Vector2i) -> int:
	var cell := Rect2i(col * W, row * H, W, H)
	var reg := img.get_region(cell)
	var keep := Rect2i(maxi(0, -d.x), maxi(0, -d.y), W - absi(d.x), H - absi(d.y))
	var lost := 0
	if keep.size.x <= 0 or keep.size.y <= 0:
		keep = Rect2i()
	var alpha := img.detect_alpha() != Image.ALPHA_NONE
	for y in H:
		for x in W:
			if not keep.has_point(Vector2i(x, y)):
				var c := reg.get_pixel(x, y)
				if (c.a if alpha else c.r) > 0.04:
					lost += 1
	img.fill_rect(cell, Color(0, 0, 0, 0))
	if keep.has_area():
		img.blit_rect(reg, keep, cell.position + keep.position + d)
	return lost


func undo_last() -> void:
	if _undo.is_empty():
		_set_status("Rien à annuler.")
		return
	var before: Dictionary = _undo.pop_back()
	for p: String in before:
		_images[p] = before[p]
		(_texture(p) as ImageTexture).update(before[p])
	if not _journal_pending.is_empty():
		_journal_pending.pop_back()
	_set_status("Dernier décalage annulé.")
	_refresh()


## Enregistre les planches modifiées (PNG du projet), après une copie de l'original dans output/skins_sauvegardes.
func save_all() -> void:
	if not can_save():
		return
	var stars_msg := _save_stars()
	if _dirty.is_empty():
		_set_status(stars_msg if stars_msg != "" else "Rien à enregistrer.")
		return
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var backup_root := _out_path(BACKUP_DIR)
	DirAccess.make_dir_recursive_absolute(backup_root)
	if not FileAccess.file_exists(backup_root.path_join(".gdignore")):
		FileAccess.open(backup_root.path_join(".gdignore"), FileAccess.WRITE).store_string("")
	var saved: Array = []
	for p: String in _dirty.keys():
		var dst := _out_path(p)
		if not _backed_up.has(p) and FileAccess.file_exists(dst):
			var copy := backup_root.path_join(stamp).path_join(p.trim_prefix("res://"))
			DirAccess.make_dir_recursive_absolute(copy.get_base_dir())
			DirAccess.copy_absolute(dst, copy)
			_backed_up[p] = copy
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		var err := image(p).save_png(dst)
		if err != OK:
			_set_status("Erreur %d en écrivant %s" % [err, p])
			return
		saved.append(p.get_file())
	var journal := FileAccess.open(backup_root.path_join("journal.txt"),
		FileAccess.READ_WRITE if FileAccess.file_exists(backup_root.path_join("journal.txt")) else FileAccess.WRITE)
	journal.seek_end()
	for l: String in _journal_pending:
		journal.store_line(l)
	journal.close()
	_journal_pending.clear()
	_dirty.clear()
	MinerSkins._cache.clear()   # le jeu reprendra les planches (une fois réimportées par l'éditeur Godot)
	_set_status("Enregistré : %s. Originaux copiés dans output/skins_sauvegardes/%s. Le jeu les verra après la réimport de Godot (revenir dans l'éditeur). %s"
		% [", ".join(saved), stamp, stars_msg])
	_refresh()


func _out_path(path: String) -> String:
	if write_root != "":
		return write_root.path_join(path.trim_prefix("res://"))
	return ProjectSettings.globalize_path(path)


func _set_status(t: String) -> void:
	_status.text = t
	_back_armed = false


## Retour (bouton, Échap) : demande confirmation s'il reste des décalages pas enregistrés.
func go_back() -> void:
	if not (_dirty.is_empty() and _stars_dirty.is_empty()) and not _back_armed:
		_set_status("Des changements ne sont pas enregistrés : Retour encore une fois pour les abandonner.")
		_back_armed = true
		return
	for key: String in _stars_dirty:
		MinerSkins.stars_override.erase(key)   # seuils abandonnés
	back_requested.emit()


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var dirs := {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}
	if dirs.has(k.keycode):
		shift(dirs[k.keycode] * _step)
	elif k.keycode == KEY_ESCAPE:
		go_back()
	elif k.keycode == KEY_SPACE:
		_playing = not _playing
		_refresh()
	elif k.keycode == KEY_Q or k.keycode == KEY_A:
		_set_frame(posmod(_col - 1, 4), true)
	elif k.keycode == KEY_D:
		_set_frame(posmod(_col + 1, 4), true)
	elif k.keycode == KEY_Z and k.ctrl_pressed:
		undo_last()
	elif k.keycode == KEY_S and k.ctrl_pressed:
		save_all()
	else:
		return
	get_viewport().set_input_as_handled()
