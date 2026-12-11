extends SceneTree
## Extraction des textes à traduire (11/12) : met à jour locale/rockfall.pot et locale/en.po.
##   godot --headless --path . --script res://tools/i18n_extract.gd
##
## Ramasse les textes français :
## - des scripts : Lang.t("…" [, "contexte"]), Lang.tn("…", "…", n [, "contexte"]), Lang.mark("…") ;
##   un texte coupé sur plusieurs lignes ("…" + "…") est recollé ;
## - des niveaux livrés (data/levels/tutorial, adventure, series) : nom, chapitre, conseil, description,
##   nom de série (découpés comme Lang.level).
## en.po garde les traductions existantes ; les nouveaux textes y arrivent vides, les textes disparus sont
## retirés. Le script affiche le nombre de textes encore à traduire.

const SCRIPTS := "res://scripts"
const LEVEL_DIRS := ["res://data/levels/tutorial", "res://data/levels/adventure", "res://data/levels/series"]
const LEVEL_FIELDS := ["name", "chapter", "hint", "description", "series_name"]
const POT := "res://locale/rockfall.pot"
const LANGS := ["en"]

var _entries := {}    ## clé (contexte + \u0004 + texte) -> {id, plural, ctx, refs}
var _order: Array[String] = []
var _call := RegEx.create_from_string("Lang\\.(t|tn|mark)\\(")
var _lit := RegEx.create_from_string("^\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
var _plus := RegEx.create_from_string("^\\s*\\+\\s*")
var _comma := RegEx.create_from_string("^\\s*,")


func _initialize() -> void:
	for path in _files(SCRIPTS, "gd"):
		_scan_script(path)
	for dir: String in LEVEL_DIRS:
		for path in _files(dir, "json"):
			_scan_level(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://locale"))
	_write(POT, "")
	for lang: String in LANGS:
		_write("res://locale/%s.po" % lang, lang)
	quit()


func _files(dir: String, ext: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for sub in d.get_directories():
		out.append_array(_files(dir.path_join(sub), ext))
	for f in d.get_files():
		if f.get_extension() == ext:
			out.append(dir.path_join(f))
	out.sort()
	return out


func _scan_script(path: String) -> void:
	var src := FileAccess.get_file_as_string(path)
	for m in _call.search_all(src):
		var line_start := src.rfind("\n", m.get_start()) + 1
		if src.substr(line_start, m.get_start() - line_start).contains("#"):
			continue   # commentaire
		var pos := m.get_end()
		var args: Array[String] = []
		var expected := 2 if m.get_string(1) == "tn" else 1
		var ok := true
		for i in expected:
			if i > 0:
				var c := _comma.search(src.substr(pos, 20))
				if c == null:
					ok = false
					break
				pos += c.get_end()
			var r := _literal(src, pos)
			if r.is_empty():
				ok = false
				break
			args.append(r[0])
			pos = r[1]
		if not ok:
			continue   # texte calculé : rien à extraire ici
		var ctx := ""
		if m.get_string(1) != "mark":
			var rest := src.substr(pos, 400)
			if m.get_string(1) == "tn":
				# , n [, "contexte"] : le contexte est le littéral qui suit la 3e virgule, s'il y en a un
				var depth := 0
				var i := 0
				var commas := 0
				while i < rest.length():
					var ch := rest[i]
					if ch in "([{":
						depth += 1
					elif ch in ")]}":
						if depth == 0:
							break
						depth -= 1
					elif ch == "," and depth == 0:
						commas += 1
						if commas == 2:
							var r := _literal(rest, i + 1)
							if not r.is_empty():
								ctx = r[0]
							break
					i += 1
			else:
				var c := _comma.search(rest)
				if c != null:
					var r := _literal(rest, c.get_end())
					if not r.is_empty():
						ctx = r[0]
		var line := src.substr(0, m.get_start()).count("\n") + 1
		_add(args[0], args[1] if args.size() > 1 else "", ctx, "%s:%d" % [path.trim_prefix("res://"), line])


## Littéral (ou suite de littéraux reliés par +) à partir de pos : [texte, fin] ou [].
func _literal(src: String, pos: int) -> Array:
	var text := ""
	var found := false
	while true:
		var m := _lit.search(src.substr(pos, 2000))
		if m == null:
			break
		text += _unescape(m.get_string(1))
		found = true
		pos += m.get_end()
		var p := _plus.search(src.substr(pos, 40))
		if p == null or _lit.search(src.substr(pos + p.get_end(), 2000)) == null:
			break
		pos += p.get_end()
	return [text, pos] if found else []


func _unescape(s: String) -> String:
	return s.c_unescape()


func _scan_level(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	for field: String in LEVEL_FIELDS:
		var v := str(data.get(field, "")).strip_edges()
		if v == "":
			continue
		var ref := path.trim_prefix("res://") + ":" + field
		if field in ["hint", "description"]:
			_add(v, "", "", ref)
		else:
			for k in Lang.level_keys(v):
				_add(k, "", "", ref)


func _add(id: String, plural: String, ctx: String, ref: String) -> void:
	if id.strip_edges() == "":
		return
	var key := ctx + "\u0004" + id
	if not _entries.has(key):
		_entries[key] = {"id": id, "plural": plural, "ctx": ctx, "refs": PackedStringArray()}
		_order.append(key)
	var e: Dictionary = _entries[key]
	if plural != "" and e.plural == "":
		e.plural = plural
	if e.refs.size() < 4:
		e.refs.append(ref)


func _po_string(s: String) -> String:
	var esc := s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\t", "\\t")
	if not esc.contains("\n"):
		return "\"%s\"" % esc
	var lines := esc.split("\n")
	var out := "\"\""
	for i in lines.size():
		var piece := lines[i] + ("\\n" if i < lines.size() - 1 else "")
		if piece != "":
			out += "\n\"%s\"" % piece
	return out


func _write(path: String, lang: String) -> void:
	var old: Translation = null
	if lang != "" and FileAccess.file_exists(path):
		old = load(path) as Translation
	var plural_rule := "nplurals=2; plural=(n != 1);"
	var out := "msgid \"\"\nmsgstr \"\"\n"
	out += "\"Project-Id-Version: RockFall\\n\"\n\"MIME-Version: 1.0\\n\"\n"
	out += "\"Content-Type: text/plain; charset=UTF-8\\n\"\n\"Content-Transfer-Encoding: 8-bit\\n\"\n"
	if lang != "":
		out += "\"Language: %s\\n\"\n\"Plural-Forms: %s\\n\"\n" % [lang, plural_rule]
	var missing := 0
	for key in _order:
		var e: Dictionary = _entries[key]
		out += "\n#: %s\n" % " ".join(e.refs)
		if e.ctx != "":
			out += "msgctxt %s\n" % _po_string(e.ctx)
		out += "msgid %s\n" % _po_string(e.id)
		if e.plural != "":
			out += "msgid_plural %s\n" % _po_string(e.plural)
			var one := ""
			var many := ""
			if old != null:
				one = String(old.get_plural_message(e.id, e.plural, 1, e.ctx))
				many = String(old.get_plural_message(e.id, e.plural, 2, e.ctx))
			if one == "":
				missing += 1
			out += "msgstr[0] %s\nmsgstr[1] %s\n" % [_po_string(one), _po_string(many)]
		else:
			var tr_text := ""
			if old != null:
				tr_text = String(old.get_message(e.id, e.ctx))
			if lang != "" and tr_text == "":
				missing += 1
			out += "msgstr %s\n" % _po_string(tr_text)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(out)
	f.close()
	if lang == "":
		print("%s : %d textes" % [path, _order.size()])
	else:
		print("%s : %d textes, %d à traduire" % [path, _order.size(), missing])
