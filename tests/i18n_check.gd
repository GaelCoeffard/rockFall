extends SceneTree
## Traduction (11/12) : contrôle de Lang en anglais et en français (sans écran).
##   godot --headless --path . --script res://tests/i18n_check.gd

var _fails := 0


func _initialize() -> void:
	TranslationServer.set_locale("en")
	_eq(Lang.t("Retour"), "Back")
	_eq(Lang.t("Cristaux : %d / %d") % [3, 12], "Crystals: 3 / 12")
	_eq(Lang.tn("%d vie", "%d vies", 1) % 1, "1 life")
	_eq(Lang.tn("%d vie", "%d vies", 0) % 0, "0 lives")
	_eq(Lang.tn("%d vie", "%d vies", 3) % 3, "3 lives")
	_eq(Lang.level("Original III · Difficulté 2"), "Original III · Difficulty 2")
	_eq(Lang.level("Le Dédale · difficulté 3"), "The Maze · Difficulty 3")
	_eq(Lang.level("Le labyrinthe de pierre"), "The stone maze")
	_eq(Lang.level("Grotte aléatoire n° 42"), "Grotte aléatoire n° 42")
	_eq(Lang.level("Mon niveau à moi"), "Mon niveau à moi")
	_eq(AdventureMenu.chapter_parts("1 · Premiers coups de pioche")[0], "Chapter 1")
	_eq(Lang.player("Bot Facile"), "Bot Easy")
	_eq(Lang.player("Bot Difficile 2"), "Bot Hard 2")
	_eq(Lang.player("Gaël"), "Gaël")
	_eq(Achievements.description("diff3_done"), "Finish the Adventure's difficulty 3 levels")
	_eq(Achievements.title_of("first_steps"), "First steps")
	_eq(MinerSkins.unlock_text(["tuto"]), "Finish the Tutorial")
	_eq(Lang.date({"day": 11, "month": 12, "year": 2026}), "12/11/2026")
	TranslationServer.set_locale("fr")
	_eq(Lang.t("Retour"), "Retour")
	_eq(Lang.tn("%d vie", "%d vies", 0) % 0, "0 vie")
	_eq(Lang.tn("%d vie", "%d vies", 2) % 2, "2 vies")
	_eq(Lang.level("Le Dédale · difficulté 3"), "Le Dédale · difficulté 3")
	_eq(Achievements.description("diff3_done"), "Finir les niveaux de difficulté 3 de l'Aventure")
	_eq(Lang.player("Bot Facile"), "Bot Facile")
	print("i18n_check : %s" % ("OK" if _fails == 0 else "%d échec(s)" % _fails))
	quit(1 if _fails > 0 else 0)


func _eq(got: String, want: String) -> void:
	if got != want:
		_fails += 1
		print("ÉCHEC : « %s » au lieu de « %s »" % [got, want])
