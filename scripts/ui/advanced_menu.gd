class_name AdvancedMenu
extends Control
## Options avancées : serveur personnalisé (par exemple un serveur lancé sur un PC du réseau local)
## et test de connexion. Vide = serveur officiel (GameConfig.DEFAULT_SERVER).

signal back_requested

var server_edit: LineEdit
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.background(self)
	var box := UiKit.column(self, 22)
	box.add_child(UiKit.title(Lang.t("Options avancées"), 56))
	box.add_child(UiKit.label(Lang.t("Serveur (vide = %s)") % GameConfig.DEFAULT_SERVER, 26))
	server_edit = UiKit.line_edit(str(Prefs.get_value("server", "")), 64)
	server_edit.placeholder_text = "%s:%d" % [GameConfig.DEFAULT_SERVER, GameConfig.DEFAULT_PORT]
	server_edit.text_changed.connect(func(t: String) -> void: Prefs.set_value("server", t.strip_edges()))
	box.add_child(server_edit)
	var test := UiKit.button(Lang.t("Tester la connexion"), true)
	test.pressed.connect(_test)
	box.add_child(test)
	_status = UiKit.label(Lang.t("État : %s") % Lang.t(Net.server_status), 28)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	var back := UiKit.button(Lang.t("Retour"))
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)
	Net.server_status_changed.connect(func() -> void: _status.text = Lang.t("État : %s") % Lang.t(Net.server_status))
	Net.error_received.connect(func(t: String) -> void: _status.text = t)


static func server_address() -> String:
	var s := str(Prefs.get_value("server", "")).strip_edges()
	return s if not s.is_empty() else GameConfig.DEFAULT_SERVER


func _test() -> void:
	if Net.connect_to_server(server_address()) != OK:
		_status.text = Lang.t("Adresse invalide : %s") % server_address()
