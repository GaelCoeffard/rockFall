class_name Achievements
extends RefCounted
## Succès du joueur (07/12) : catalogue, statistiques cumulées et déblocages, enregistrés sur l'appareil
## (user://achievements.cfg, à part des préférences : ce fichier change souvent pendant une partie).
##
## - CATALOG : un succès = {id, group, title, desc, goal, stat | calc}. « stat » : compteur cumulé (add());
##   « calc » : valeur recalculée d'après la progression solo (Adventure, Looks) ; ni l'un ni l'autre :
##   succès ponctuel débloqué directement par unlock().
## - La détection en partie est dans AchievementTracker (événements de la simulation) ; les menus
##   (éditeur, profil, salon) appellent add() / unlock() / note_day().
## - Chaque déblocage est mis dans pending ; AchievementToast (créé par Main) les affiche un par un.
## Tout est gardé en mémoire et écrit d'un coup par save() (fin de partie, déblocage, sortie d'un menu).

const PATH := "user://achievements.cfg"

## Groupes, dans l'ordre de l'onglet « Succès » du profil : [id, titre, icône de assets/ui/home/icons].
const GROUPS := [
	["progress", "Progression", "flag"],
	["adventure", "Aventure", "difficulty"],
	["loot", "Cristaux et butin", "cave"],
	["rocks", "Rochers et danger", "pickaxes"],
	["creatures", "Créatures", "group"],
	["magma", "Magma et mur magique", "chain"],
	["gadgets", "Explosifs et gadgets", "gear"],
	["speed", "Vitesse et style", "stopwatch"],
	["online", "Multijoueur", "players"],
	["editor", "Éditeur et profil", "editor"],
]

const DIFFICULTY_TITLES := ["Apprenti", "Compagnon", "Contremaître", "Maître mineur", "Grand maître"]
const DIFFICULTY_STAR_TITLES := ["Étoile de bronze", "Étoile d'argent", "Étoile d'or", "Étoile de platine",
	"Étoile de diamant"]

const KM_CELLS := 10000   ## Marathonien : 10 km, à 1 m par case

static var CATALOG: Array = _catalog()

static var _loaded := false
static var _stats := {}         ## clé -> int (compteurs) ou Array (ensembles : jours, gadgets)
static var _unlocked := {}      ## id -> date (unix) du déblocage
static var _dirty := false
## Succès débloqués pas encore montrés (ids), lus par AchievementToast.
static var pending: Array[String] = []


static func _catalog() -> Array:
	var c: Array = [
		# Progression
		_d("first_steps", "progress", Lang.mark("Premiers pas"), Lang.mark("Finir le premier niveau du Tutoriel"), 1, "", "tutorial_first"),
		_d("graduate", "progress", Lang.mark("Diplômé"), Lang.mark("Finir les %d niveaux du Tutoriel"), -1, "", "tutorial_done"),
		_d("perfectionist", "progress", Lang.mark("Perfectionniste"), Lang.mark("3 étoiles sur tous les niveaux du Tutoriel"), -1, "",
			"tutorial_perfect"),
		_d("explorer", "progress", Lang.mark("Explorateur"), Lang.mark("Finir 10 niveaux de l'Aventure"), 10, "", "adventure_done"),
		_d("adventurer", "progress", Lang.mark("Aventurier"), Lang.mark("Finir 50 niveaux de l'Aventure"), 50, "", "adventure_done"),
		_d("legend", "progress", Lang.mark("Légende de la mine"), Lang.mark("Finir les %d niveaux de l'Aventure"), -1, "", "adventure_done"),
		_d("constellation", "progress", Lang.mark("Constellation"), Lang.mark("Gagner 100 étoiles (Aventure et Tutoriel)"), 100, "", "stars"),
		_d("milky_way", "progress", Lang.mark("Voie lactée"), Lang.mark("Gagner toutes les étoiles : %d"), -1, "", "stars"),
		_d("flawless", "progress", Lang.mark("Sans faute"), Lang.mark("3 étoiles sur 10 niveaux d'affilée"), 10, "best_streak"),
		_d("collector", "progress", Lang.mark("Collectionneur"), Lang.mark("Débloquer toutes les tenues et tous les couvre-chefs"), -1, "", "hats"),
	]
	# Aventure : un succès par difficulté finie, un autre avec 3 étoiles partout.
	for d in 5:
		c.append(_d("diff%d_done" % (d + 1), "adventure", DIFFICULTY_TITLES[d],
			Lang.mark("Finir les niveaux de difficulté %d de l'Aventure"), -1, "", "diff_done:%d" % (d + 1)))
		c[-1].arg = d + 1
	for d in 5:
		c.append(_d("diff%d_stars" % (d + 1), "adventure", DIFFICULTY_STAR_TITLES[d],
			Lang.mark("3 étoiles sur tous les niveaux de difficulté %d"), -1, "", "diff_stars:%d" % (d + 1)))
		c[-1].arg = d + 1
	c.append_array([
		# Cristaux et butin
		_d("first_shard", "loot", Lang.mark("Premier éclat"), Lang.mark("Ramasser un cristal"), 1, "crystals"),
		_d("prospector", "loot", Lang.mark("Prospecteur"), Lang.mark("Ramasser 1 000 cristaux"), 1000, "crystals"),
		_d("tycoon", "loot", Lang.mark("Magnat"), Lang.mark("Ramasser 10 000 cristaux"), 10000, "crystals"),
		_d("sweep", "loot", Lang.mark("Razzia"), Lang.mark("Finir un niveau sans laisser un seul cristal dans la grotte")),
		_d("greedy", "loot", Lang.mark("Gourmand"), Lang.mark("Finir un niveau avec 50 % de cristaux de plus que le quota")),
		_d("exact", "loot", Lang.mark("Pile ou face"), Lang.mark("Sortir avec exactement le quota de cristaux")),
		# Rochers et danger
		_d("close_call", "rocks", Lang.mark("Ça passe de justesse"), Lang.mark("S'écarter d'un rocher qui te tombait déjà dessus")),
		_d("pusher", "rocks", Lang.mark("Poussez pas"), Lang.mark("Pousser 100 rochers"), 100, "pushes"),
		_d("avalanche", "rocks", Lang.mark("Avalanche"), Lang.mark("Voir 10 rochers tomber en même temps"), 10, "best_avalanche"),
		_d("hard_head", "rocks", Lang.mark("Tête dure"), Lang.mark("Mourir écrasé 10 fois"), 10, "crushed"),
		_d("tightrope", "rocks", Lang.mark("Funambule"), Lang.mark("Finir un niveau sans qu'un rocher ne tombe juste au-dessus de toi")),
		_d("propped", "rocks", Lang.mark("Étayé"), Lang.mark("Poser 50 étais"), 50, "supports"),
		_d("saved_by_prop", "rocks", Lang.mark("Sauvé par l'étai"), Lang.mark("Un étai arrête un rocher qui tombait sur toi")),
		# Créatures
		_d("butterfly_hunter", "creatures", Lang.mark("Chasseur de papillons"), Lang.mark("Changer un papillon en cristaux"), 1,
			"butterflies"),
		_d("lepidopterist", "creatures", Lang.mark("Lépidoptériste"), Lang.mark("Changer 50 papillons en cristaux"), 50, "butterflies"),
		_d("beetle_crusher", "creatures", Lang.mark("Scarabée écrasé"), Lang.mark("Écraser un scarabée sous un rocher")),
		_d("exterminator", "creatures", Lang.mark("Exterminateur"), Lang.mark("Éliminer 100 créatures"), 100, "creatures"),
		_d("pacifist", "creatures", Lang.mark("Pacifiste"), Lang.mark("Finir un niveau avec des créatures sans en tuer aucune")),
		_d("double", "creatures", Lang.mark("Coup double"), Lang.mark("Éliminer deux créatures avec un seul rocher")),
		# Magma et mur magique
		_d("firefighter", "magma", Lang.mark("Pompier"), Lang.mark("Enfermer du magma jusqu'à le changer en émeraudes")),
		_d("living_wall", "magma", Lang.mark("Mur vivant"), Lang.mark("Boucher toi-même le dernier passage d'une coulée de magma")),
		_d("alchemist", "magma", Lang.mark("Alchimiste"), Lang.mark("Changer un rocher en cristal au mur magique"), 1, "magic"),
		_d("grand_alchemist", "magma", Lang.mark("Grand alchimiste"), Lang.mark("100 transformations au mur magique"), 100, "magic"),
		_d("too_late", "magma", Lang.mark("Trop tard"), Lang.mark("Laisser le magma durcir en rochers")),
		# Explosifs et gadgets
		_d("boom", "gadgets", Lang.mark("Boum"), Lang.mark("Faire exploser une TNT"), 1, "tnt"),
		_d("demolisher", "gadgets", Lang.mark("Démolisseur"), Lang.mark("Faire exploser 100 TNT"), 100, "tnt"),
		_d("chain", "gadgets", Lang.mark("Réaction en chaîne"), Lang.mark("Une de tes TNT en fait sauter une autre")),
		_d("protected", "gadgets", Lang.mark("Protégé"), Lang.mark("Le bouclier t'évite un coup fatal")),
		_d("mole", "gadgets", Lang.mark("Taupe"), Lang.mark("Creuser 50 cases avec la foreuse"), 50, "drill_cells"),
		_d("magnetic", "gadgets", Lang.mark("Attraction fatale"), Lang.mark("Attirer 20 cristaux avec l'aimant"), 20, "magnet_crystals"),
		_d("elsewhere", "gadgets", Lang.mark("Ailleurs"), Lang.mark("Utiliser le téléporteur"), 1, "teleports"),
		_d("surprise", "gadgets", Lang.mark("Boîte à surprises"), Lang.mark("Ouvrir 50 caisses « ? »"), 50, "crates"),
		_d("full_kit", "gadgets", Lang.mark("Panoplie"), Lang.mark("Utiliser les 4 gadgets"), 4, "gadgets_used"),
		# Vitesse et style
		_d("lightning", "speed", Lang.mark("Éclair"), Lang.mark("Finir un niveau en moins de 30 secondes")),
		_d("on_time", "speed", Lang.mark("Au chrono"), Lang.mark("Finir un niveau avec plus de 75 % du temps restant")),
		_d("cold_sweat", "speed", Lang.mark("Sueurs froides"), Lang.mark("Sortir avec moins de 3 secondes restantes")),
		_d("unbreakable", "speed", Lang.mark("Increvable"), Lang.mark("Finir 20 niveaux sans mourir"), 20, "deathless_wins"),
		_d("marathon", "speed", Lang.mark("Marathonien"), Lang.mark("Parcourir 10 km (une case = 1 m)"), KM_CELLS, "moves"),
		# Multijoueur
		_d("first_contact", "online", Lang.mark("Premier contact"), Lang.mark("Jouer une partie en ligne"), 1, "online_games"),
		_d("host", "online", Lang.mark("Hôte"), Lang.mark("Créer un salon")),
		_d("victory", "online", Lang.mark("Victoire"), Lang.mark("Gagner une partie en ligne"), 1, "online_wins"),
		_d("champion", "online", Lang.mark("Champion"), Lang.mark("Gagner 25 parties en ligne"), 25, "online_wins"),
		_d("teammate", "online", Lang.mark("Équipier"), Lang.mark("Finir une partie en ligne à 4 joueurs")),
		_d("low_blow", "online", Lang.mark("Coup bas"), Lang.mark("Faire sauter un adversaire avec ta TNT")),
		_d("sharing", "online", Lang.mark("Partage"), Lang.mark("Finir une partie en ligne sans qu'aucun joueur ne meure")),
		# Éditeur et profil
		_d("architect", "editor", Lang.mark("Architecte"), Lang.mark("Créer un niveau dans l'éditeur"), 1, "levels_created"),
		_d("tested", "editor", Lang.mark("Testé et approuvé"), Lang.mark("Finir un de tes niveaux")),
		_d("builder", "editor", Lang.mark("Bâtisseur"), Lang.mark("Créer 10 niveaux"), 10, "levels_created"),
		_d("new_look", "editor", Lang.mark("Nouveau look"), Lang.mark("Changer de tenue ou de chapeau")),
		_d("faithful", "editor", Lang.mark("Fidèle"), Lang.mark("Jouer 7 jours différents"), 7, "days"),
	])
	return c


## goal -1 : calculé (nombre de niveaux, d'étoiles…), voir goal().
static func _d(id: String, group: String, title: String, desc: String, goal := 1, stat := "", calc := "") -> Dictionary:
	return {"id": id, "group": group, "title": title, "desc": desc, "goal": goal, "stat": stat, "calc": calc}


static func find(id: String) -> Dictionary:
	for a: Dictionary in CATALOG:
		if a.id == id:
			return a
	return {}


# ---------------------------------------------------------------- enregistrement

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var s: Variant = cfg.get_value("achievements", "stats", {})
	_stats = s if s is Dictionary else {}
	var u: Variant = cfg.get_value("achievements", "unlocked", {})
	_unlocked = u if u is Dictionary else {}


static func save() -> void:
	if not _dirty:
		return
	_dirty = false
	var cfg := ConfigFile.new()
	cfg.set_value("achievements", "stats", _stats)
	cfg.set_value("achievements", "unlocked", _unlocked)
	cfg.save(PATH)


## Oublie tout (tests).
static func reset() -> void:
	_loaded = true
	_stats = {}
	_unlocked = {}
	pending.clear()
	_dirty = true
	save()


## Relit le fichier (tests, ou après une restauration).
static func reload_file() -> void:
	_loaded = false
	_stats = {}
	_unlocked = {}
	_load()


# ---------------------------------------------------------------- statistiques

static func stat(key: String) -> int:
	_load()
	var v: Variant = _stats.get(key, 0)
	return v.size() if v is Array else int(v)


## Ajoute n à un compteur, puis débloque les succès qui en dépendent.
static func add(key: String, n := 1) -> void:
	if n == 0:
		return
	_load()
	_stats[key] = int(_stats.get(key, 0)) + n
	_dirty = true
	_check_stat(key)


## Garde le maximum (records : plus longue série, plus grosse avalanche).
static func best(key: String, value: int) -> void:
	_load()
	if value <= int(_stats.get(key, 0)):
		return
	_stats[key] = value
	_dirty = true
	_check_stat(key)


## Ajoute une valeur à un ensemble (jours joués, gadgets utilisés).
static func add_to_set(key: String, value: Variant) -> void:
	_load()
	var list: Array = _stats.get(key, []) if _stats.get(key, []) is Array else []
	if list.has(value):
		return
	list.append(value)
	_stats[key] = list
	_dirty = true
	_check_stat(key)


## Série de niveaux à 3 étoiles (Sans faute) : remise à zéro dès qu'un niveau fini en a moins.
static func streak(three_stars: bool) -> void:
	_load()
	var n := int(_stats.get("streak", 0)) + 1 if three_stars else 0
	_stats["streak"] = n
	_dirty = true
	best("best_streak", n)


## Jour de jeu (Fidèle), noté au lancement d'une partie.
static func note_day() -> void:
	add_to_set("days", Time.get_date_string_from_system())


static func _check_stat(key: String) -> void:
	for a: Dictionary in CATALOG:
		if a.stat == key and not is_unlocked(a.id) and progress(a.id) >= goal(a.id):
			unlock(a.id)


# ---------------------------------------------------------------- déblocages

static func is_unlocked(id: String) -> bool:
	_load()
	return _unlocked.has(id)


## Débloque un succès (une seule fois) et le met dans la file des notifications.
static func unlock(id: String) -> void:
	_load()
	if _unlocked.has(id) or find(id).is_empty():
		return
	_unlocked[id] = int(Time.get_unix_time_from_system())
	_dirty = true
	pending.append(id)


static func unlocked_count() -> int:
	_load()
	var n := 0
	for a: Dictionary in CATALOG:
		if _unlocked.has(a.id):
			n += 1
	return n


## Date de déblocage (unix), 0 si verrouillé.
static func unlocked_at(id: String) -> int:
	_load()
	return int(_unlocked.get(id, 0))


## Valeur visée (pour la barre de progression).
static func goal(id: String) -> int:
	var a := find(id)
	if a.is_empty():
		return 1
	if int(a.goal) > 0:
		return int(a.goal)
	var calc: String = a.calc
	if calc.begins_with("tutorial"):
		return Adventure.levels(Adventure.TUTORIAL).size() * (3 if calc == "tutorial_perfect" else 1)
	if calc == "adventure_done":
		return Adventure.levels(Adventure.ADVENTURE).size()
	if calc == "stars":
		return Adventure.max_stars()
	if calc == "hats":
		return MinerSkins.item_count()
	if calc.begins_with("diff_"):
		return difficulty_levels(int(calc.get_slice(":", 1))).size() * (3 if calc.begins_with("diff_stars") else 1)
	return 1


## Où en est le joueur (0..goal).
static func progress(id: String) -> int:
	var a := find(id)
	if a.is_empty():
		return 0
	if is_unlocked(id):
		return goal(id)
	if a.stat != "":
		return mini(stat(a.stat), goal(id))
	var calc: String = a.calc
	match calc:
		"tutorial_first":
			var list := Adventure.levels(Adventure.TUTORIAL)
			return int(not list.is_empty() and Adventure.stars(list[0]) > 0)
		"tutorial_done":
			return _finished(Adventure.levels(Adventure.TUTORIAL))
		"tutorial_perfect":
			return _star_sum(Adventure.levels(Adventure.TUTORIAL))
		"adventure_done":
			return mini(_finished(Adventure.levels(Adventure.ADVENTURE)), goal(id))
		"stars":
			return mini(Adventure.total_stars(), goal(id))
		"hats":
			return MinerSkins.unlocked_count()
	if calc.begins_with("diff_done"):
		return _finished(difficulty_levels(int(calc.get_slice(":", 1))))
	if calc.begins_with("diff_stars"):
		return _star_sum(difficulty_levels(int(calc.get_slice(":", 1))))
	return 0


static func _finished(list: Array) -> int:
	var n := 0
	for p: String in list:
		n += int(Adventure.stars(p) > 0)
	return n


static func _star_sum(list: Array) -> int:
	var n := 0
	for p: String in list:
		n += mini(Adventure.stars(p), 3)
	return n


## Niveaux de l'Aventure d'une difficulté (fichiers original-<d>-NNN.json).
static func difficulty_levels(d: int) -> Array:
	var prefix := "original-%d-" % d
	return Adventure.levels(Adventure.ADVENTURE).filter(func(p: String) -> bool:
		return p.get_file().begins_with(prefix))


## Recalcule les succès de progression (étoiles, niveaux, tenues) : après un niveau solo, à l'ouverture du
## profil (rattrape la progression faite avant l'arrivée des succès).
static func check_progress() -> void:
	for a: Dictionary in CATALOG:
		if a.calc != "" and not is_unlocked(a.id) and goal(a.id) > 0 and progress(a.id) >= goal(a.id):
			unlock(a.id)
	save()


## Texte du succès, traduit, avec les nombres calculés (%d) : le numéro de difficulté (arg) ou l'objectif.
static func description(id: String) -> String:
	var a := find(id)
	var d := Lang.t(str(a.get("desc", "")))
	if a.has("arg"):
		return d % int(a.arg)
	return d % goal(id) if d.contains("%d") else d


## Titre du succès, traduit.
static func title_of(id: String) -> String:
	return Lang.t(str(find(id).get("title", id)))


## Textes des constantes (groupes, titres par difficulté), pour l'outil d'extraction (tools/i18n_extract.gd).
static func _i18n() -> void:
	Lang.mark("Progression")
	Lang.mark("Cristaux et butin")
	Lang.mark("Rochers et danger")
	Lang.mark("Créatures")
	Lang.mark("Magma et mur magique")
	Lang.mark("Explosifs et gadgets")
	Lang.mark("Vitesse et style")
	Lang.mark("Multijoueur")
	Lang.mark("Éditeur et profil")
	Lang.mark("Apprenti")
	Lang.mark("Compagnon")
	Lang.mark("Contremaître")
	Lang.mark("Maître mineur")
	Lang.mark("Grand maître")
	Lang.mark("Étoile de bronze")
	Lang.mark("Étoile d'argent")
	Lang.mark("Étoile d'or")
	Lang.mark("Étoile de platine")
	Lang.mark("Étoile de diamant")
