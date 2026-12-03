extends SceneTree
## Construit les niveaux de l'Aventure solo (phase 8) : data/levels/adventure/NN.json.
##   godot --headless --path . --script res://tools/build_adventure.gd -- [dossier, data/levels/adventure]
##
## Niveaux dessinés à la main pour RockFall (aucun plan repris d'un autre jeu), 3 chapitres (5, 5 et 6). Chaque niveau
## a un départ (1), une sortie (X) qui s'ouvre au quota, une durée et un conseil. bonus_extra (facultatif) : butin
## à ajouter aux cristaux posés pour la 3e étoile (cristaux à fabriquer, par exemple avec le mur magique). Contrôles à la construction :
## lignes de même longueur et pourtour fermé, un départ et une sortie, quota atteignable (cristaux, papillons),
## grotte stable (rien ne tombe ni ne meurt pendant 5 s sans commande), sortie et cristaux du quota accessibles
## en creusant (un rocher compte comme franchissable : il se pousse, se fore ou saute à la dynamite).
## Le test tests/adventure_check.gd fait en plus jouer un bot sur chaque niveau.
## Attention : ce script réécrit tous les fichiers. Un niveau retouché avec l'éditeur intégré (mode développeur,
## docs/LEVEL_FORMAT.md) serait écrasé : recopier d'abord ses lignes dans LEVELS.

const LEVELS := [
	# ---------------------------------------------------------------- Chapitre 1
	{"chapter": "1 · Premiers coups de pioche", "name": "Premiers pas", "quota": 12, "time_s": 120,
		"hint": "Creuse la terre, ramasse les cristaux, puis rejoins la sortie quand elle s'ouvre.",
		"rows": [
			"####################",
			"#1..::::s:::::e::::#",
			"#::::::::::::::::::#",
			"#::s::::::e:::::::X#",
			"#:::::####:::::::..#",
			"#::e::#ss#:::s:::..#",
			"#:::::#::#:::::::::#",
			"#:s:::::::::::e::::#",
			"#::::::::s:::::::::#",
			"####################"]},
	{"chapter": "1 · Premiers coups de pioche", "name": "Gare aux rochers", "quota": 25, "time_s": 150,
		"hint": "Un rocher tombe quand tu creuses dessous : écarte-toi vite, il ne tue qu'en tombant.",
		"rows": [
			"####################",
			"#1.::O:::O::O:::O::#",
			"#::::::::::::::::::#",
			"#:O::s::O:::e::O:::#",
			"#::::::::::::::::::#",
			"#::e::O:::s:::O::e:#",
			"#::::::::::::::::::#",
			"#O::::O:::O::r::::O#",
			"#::s::::::::::::s::#",
			"#:::O:::e:::O::::::#",
			"#::::::::::::::::::#",
			"#::a:::O:::::O::a::#",
			"#:::::::::::::::::X#",
			"####################"]},
	{"chapter": "1 · Premiers coups de pioche", "name": "Pousse-cailloux", "quota": 20, "time_s": 150,
		"hint": "Pousse un rocher s'il y a de la place derrière lui ; au-dessus d'un trou, il y tombe.",
		"rows": [
			"####################",
			"#1..O.....::::::::.#",
			"##.######.#####::#.#",
			"#e..O..s#:::::#::#.#",
			"#####.###:::::#::#.#",
			"#:::::::::::::::::.#",
			"#:################.#",
			"#:#a...O.e..O..r...#",
			"#:####.####.######:#",
			"#:::::::s::::::::::#",
			"#::e:::::::::::::::#",
			"#::::::::::::s::::X#",
			"####################"]},
	{"chapter": "1 · Premiers coups de pioche", "name": "La cascade", "quota": 30, "time_s": 180,
		"hint": "Les rochers posés sur d'autres roulent sur le côté dès que la place se libère.",
		"rows": [
			"####################",
			"#1.:::::::::::::::.#",
			"#:::::::OOO::::::::#",
			"#::::::OOOOO:::::::#",
			"#:::::OOrrrOO::::::#",
			"#::::::::::::::::::#",
			"#::e:::::::::::::e:#",
			"#:::::::::::::::::.#",
			"#::OO::::a:::::OO::#",
			"#::ee:::::::::::ee:#",
			"#::::::::::::::::::#",
			"#::::::::::::::::.X#",
			"####################"]},
	{"chapter": "1 · Premiers coups de pioche", "name": "Le grand puits", "quota": 40, "time_s": 180,
		"hint": "Tout en bas, la sortie. Les cristaux tombent comme les rochers : méfie-toi d'en haut.",
		"rows": [
			"####################",
			"#1.:::::s::::::::::#",
			"#:::::::::::::::e::#",
			"#::O::e::::O:::::::#",
			"#::::::::::::::::::#",
			"#:::::::##::::a::::#",
			"#::a::::##:::::::O:#",
			"#:::::::##:::::::::#",
			"#::::O::##::::e::::#",
			"#:::::::##:::::::::#",
			"#::e::::::::O::::::#",
			"#:::::::::::::::r::#",
			"#::::O:::::::::::::#",
			"#:::::::a:::::O::::#",
			"#::r:::::::::::::::#",
			"#::::::::::e:::::::#",
			"#:::O:::::::::::a::#",
			"#::::::::::::::::::#",
			"#X.::::::::::::::::#",
			"####################"]},
	# ---------------------------------------------------------------- Chapitre 2
	{"chapter": "2 · Bêtes et bricoles", "name": "Le scarabée", "quota": 30, "time_s": 180,
		"hint": "Le scarabée longe toujours les murs du même côté : observe son trajet avant de passer.",
		"rows": [
			"####################",
			"#1.::::::::::::::::#",
			"#::::::::::::::::::#",
			"#::#............#::#",
			"#::#.####.#####.#::#",
			"#::#.#aa:.:::rr.#::#",
			"#::#.####.#####.#::#",
			"#::#b...........#::#",
			"#::##############::#",
			"#::e::::::::::::e::#",
			"#::::::::::::::::::#",
			"#:::::::::::::::::X#",
			"####################"]},
	{"chapter": "2 · Bêtes et bricoles", "name": "Les étais", "quota": 35, "time_s": 180,
		"hint": "Pose un étai (E) sous un rocher : il le retient pendant que tu passes dessous.",
		"rows": [
			"####################",
			"#1.S::::::::::::S::#",
			"#::::::::::::::::::#",
			"#OO:OO:OO:OO:OO:OO:#",
			"#::::::::::::::::::#",
			"#:r::a::r::a::r::a:#",
			"#::::::::::::::::::#",
			"#OO:OO:OO:OO:OO:OO:#",
			"#::::::::::::::::::#",
			"#:e::s::e::s::e::s:#",
			"#::::::::::::::::::#",
			"#S::::::::::::::::X#",
			"####################"]},
	{"chapter": "2 · Bêtes et bricoles", "name": "Boum !", "quota": 40, "time_s": 180,
		"hint": "Les murs fissurés (fissure orange) cèdent à la dynamite (F). Compte tes charges : d'autres caisses t'attendent en route. Pose, puis éloigne-toi !",
		"rules": {"start_dynamite": 2},
		"rows": [
			"####################",
			"#1.D:::::::::::::D.#",
			"#::::::::::::::::::#",
			"#%%%%%#######%%%%%%#",
			"#a:r:a#:::::#r::g::#",
			"#%%%%%#::D::#%%%%%%#",
			"#:::::#:::::#::::::#",
			"#::e::%:::::%::e:::#",
			"#:::::#######::::::#",
			"#::::::::::::::D:::#",
			"#####%%%%%%%%%######",
			"#X..:::::r::::::...#",
			"####################"]},
	{"chapter": "2 · Bêtes et bricoles", "name": "Le papillon", "quota": 30, "time_s": 210,
		"hint": "Un papillon écrasé par un rocher se change en cristaux. Fais tomber le rocher au bon moment.",
		"rows": [
			"####################",
			"#1.::::::::::::::::#",
			"#::::::O:::::O:::::#",
			"#:::::.:.:::.:.::::#",
			"#::#...........#:::#",
			"#::#.####%####.#:::#",
			"#::#.#:::e:::#.#:::#",
			"#::#.#########.#:::#",
			"#::#f..........#:::#",
			"#::##############::#",
			"#::::e:::::::::a:::#",
			"#::r::::::::::a::::#",
			"#::s::::::::::::::X#",
			"####################"]},
	{"chapter": "2 · Bêtes et bricoles", "name": "Le terrier", "quota": 45, "time_s": 210,
		"hint": "Les taupes sont inoffensives, mais leurs galeries font tomber les rochers.",
		"rows": [
			"####################",
			"#1.::::::::::::::::#",
			"#::::O:::O:::O:::O:#",
			"#:m::::::::::::::::#",
			"#::a::O:::r:::O::a:#",
			"#::::::::::::::m:::#",
			"#:O:::O::::::O:::O:#",
			"#::e:::::a:::::e:::#",
			"#::::m:::::::::::::#",
			"#::O:::::O:::::O:::#",
			"#::r:::::::::::::r:#",
			"#::::::::::::::::::#",
			"#:::::::::::::::::X#",
			"####################"]},
	# ---------------------------------------------------------------- Chapitre 3
	{"chapter": "3 · Les profondeurs", "name": "La traque", "quota": 35, "time_s": 210,
		"hint": "Le chasseur te suit dans les galeries mais ne creuse pas : la terre te protège.",
		"rows": [
			"####################",
			"#1.:::::::::::::::.#",
			"#::::::::::::::::::#",
			"#:::O::::::::::O:::#",
			"#::.:..........:..:#",
			"#:::r::::a::::r:::.#",
			"#::::::::::::::::::#",
			"#::::::::h:::::::::#",
			"#::.......:.......:#",
			"#::a:::::::::::::a:#",
			"#::e:::::r:::::e:::#",
			"#:::::::::::::::::X#",
			"####################"]},
	{"chapter": "3 · Les profondeurs", "name": "Caisses mystère", "quota": 50, "time_s": 210,
		"hint": "Chaque caisse « ? » cache un gadget : bouclier, foreuse, aimant ou téléporteur (G).",
		"rows": [
			"####################",
			"#1.?:::::D:::::::?:#",
			"#::::::::::::::::::#",
			"######::######::####",
			"#a:r:%::#rr:a#::%gD#",
			"#:a::%::#::::#::%::#",
			"#::::%?:#::::#?:%::#",
			"#::::%::##%%##::%::#",
			"#e:a:%::::::::::%::#",
			"######....b.....####",
			"#::::::::::::::::::#",
			"#::?::::::::::::::X#",
			"####################"]},
	{"chapter": "3 · Les profondeurs", "name": "La coulée", "quota": 50, "time_s": 180,
		"hint": "Le magma gagne du terrain. Prends les cristaux près de la coulée en premier.",
		"rules": {"magma_grow_percent": 6, "magma_fast_ticks": 1200, "magma_fast_percent": 10, "magma_max_cells": 200},
		"rows": [
			"####################",
			"#1.:::::::::::::::.#",
			"#::::::::::::::::::#",
			"#::a::::::::::::r::#",
			"#::::::::~~::::::::#",
			"#:::r::::~~::::a:::#",
			"#::::::::::::::::::#",
			"#:e:::::::::::::::e#",
			"#::::::::::::::::::#",
			"#::a:::::r::::::a::#",
			"#::::::::::::::::::#",
			"#:::::::::::::::::X#",
			"####################"]},
	{"chapter": "3 · Les profondeurs", "name": "Le labyrinthe", "quota": 50, "time_s": 240,
		"hint": "Scarabées et chasseur se partagent le dédale. Un rocher bien placé règle bien des problèmes.",
		"rows": [
			"####################",
			"#1:::#:::a::#::::r:#",
			"#:##:#:####:#:####:#",
			"#:#e:::#..b.#:::a#:#",
			"#:#:####.##.###:#::#",
			"#:::::r#....#:O::#:#",
			"####:###.##.#:::::##",
			"#a::::::.##........#",
			"#:####:#.#h#:#####.#",
			"#:#r::::.#.#::::g#.#",
			"#:####:#....#:####.#",
			"#:::::::::#:::::::X#",
			"####################"]},
	{"chapter": "3 · Les profondeurs", "name": "Le mur des alchimistes", "quota": 50, "time_s": 240, "bonus_extra": 6,
		"hint": "Un rocher qui traverse le mur magique en ressort en saphir, mais un cristal en ressort en rocher ! Une fois réveillé, le mur ne reste magique que 30 s.",
		"rows": [
			"####################",
			"#1.OOrOOO:OOOrOOO:.#",
			"#::::::::::::::::::#",
			"#::MMMMMMMMMMMMMM::#",
			"#::..............::#",
			"#::::::::::::::::::#",
			"#:a::::e::::e::::a:#",
			"#::::O:::::::O:::::#",
			"#::e::::::::::::e::#",
			"#:::::::a::a:::::::#",
			"#::O::::::::::::O::#",
			"#:a::::e::::e:::::a#",
			"#:::::::::::::::::X#",
			"####################"]},
	{"chapter": "3 · Les profondeurs", "name": "Le cœur de la montagne", "quota": 70, "time_s": 300,
		"hint": "Tout ce que tu as appris, réuni. Le cristal solaire du fond vaut le détour.",
		"rows": [
			"####################",
			"#1.S::::O::::O::?.D#",
			"#:::::::::::::::::.#",
			"#::OOO::::m::::OO::#",
			"#::rar:::::::::ae::#",
			"#####%%#####::######",
			"#......#.f.#::::::.#",
			"#.#%##.#...#::O:::.#",
			"#.#gg#.##.##::a::h.#",
			"#.#::#......::::::.#",
			"#.####::::::::::::.#",
			"#....::::O::::O::::#",
			"#:::::::::::::::::.#",
			"#:a:::::r:::::a:::X#",
			"####################"]},
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "res://data/levels/adventure"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	var failures := 0
	for i in LEVELS.size():
		var lv: Dictionary = LEVELS[i]
		var rows := PackedStringArray(lv.rows)
		var errors := check(rows, int(lv.quota), lv.get("rules", {}))
		var total := 0
		var world := GridWorld.from_rows(rows)
		if world != null:
			total = _value(world)
		var data := {"name": lv.name, "version": 1, "chapter": lv.chapter, "quota": lv.quota, "time_s": lv.time_s,
			"bonus": total + int(lv.get("bonus_extra", 0)), "hint": lv.hint, "rules": lv.get("rules", {}), "rows": Array(rows)}
		var path := out.path_join("%02d.json" % (i + 1))
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data, " ", false))
		f.close()
		print("%02d %-26s %s  quota %d / %d" % [i + 1, lv.name, "OK " if errors.is_empty() else "REFUS", lv.quota, total])
		if not errors.is_empty():
			failures += 1
			print("    ", errors)
	print("RESULT %s" % ("OK" if failures == 0 else "ÉCHEC (%d)" % failures))
	quit(0 if failures == 0 else 1)


## Valeur des cristaux posés + papillons (qui se changent en cristaux).
static func _value(world: GridWorld) -> int:
	return LevelCheck.value(world)


## Liste des défauts du niveau (vide : niveau valable). Contrôles dans LevelCheck (partagés avec l'éditeur).
static func check(rows: PackedStringArray, quota: int, rules: Dictionary) -> Array:
	return LevelCheck.adventure(rows, quota, rules)
