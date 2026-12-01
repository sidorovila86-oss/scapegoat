class_name SettingsPanel
extends Control
## Settings (author, 2026-11-24): volume and language. Opened by the gear in the
## corner or Esc. Saved between launches in user://settings.cfg.
## Default language: English (the jam build).

signal closed
signal language_changed
signal crt_changed

const SAVE := "user://settings.cfg"
const LANGS := [["en", "English"], ["ru", "Русский"]]
const CRTS := [["auto", "Auto"], ["off", "Off"]]

static var volume := 0.8        ## 0..1, the Master bus
static var locale := "en"
static var crt := "auto"        ## screen effect: auto (follows the screen size) / off
static var _loaded := false

var _vol_label: Label
var _lang_buttons: Array[Button] = []
var _crt_buttons: Array[Button] = []


## Reads the saved settings and applies them (call once at start).
static func load_and_apply() -> void:
	if not _loaded:
		_loaded = true
		var cf := ConfigFile.new()
		if cf.load(SAVE) == OK:
			volume = clampf(float(cf.get_value("audio", "volume", volume)), 0.0, 1.0)
			locale = String(cf.get_value("game", "locale", locale))
			crt = "off" if String(cf.get_value("video", "crt", crt)) == "off" else "auto"
	apply()


static func apply() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))
	TranslationServer.set_locale(locale)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "volume", volume)
	cf.set_value("game", "locale", locale)
	cf.set_value("video", "crt", crt)
	cf.save(SAVE)


func _ready() -> void:
	size = Vector2(960, 540)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the game waits under it
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUI.panel_box(14.0))
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(240, 0)
	panel.add_child(box)

	var head := Label.new()
	head.text = tr("Settings")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_color_override("font_color", PixelUI.GOLD)
	box.add_child(head)

	# volume
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 8)
	var vl := Label.new()
	vl.text = tr("Volume")
	vl.custom_minimum_size = Vector2(70, 0)
	vrow.add_child(vl)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = roundi(volume * 100.0)
	slider.custom_minimum_size = Vector2(110, 16)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_volume)
	vrow.add_child(slider)
	_vol_label = Label.new()
	_vol_label.custom_minimum_size = Vector2(40, 0)
	_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vol_label.text = "%d%%" % roundi(volume * 100.0)
	vrow.add_child(_vol_label)
	box.add_child(vrow)

	# language
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	var ll := Label.new()
	ll.text = tr("Language")
	ll.custom_minimum_size = Vector2(70, 0)
	lrow.add_child(ll)
	for l in LANGS:
		var b := Button.new()
		b.text = l[1]
		b.custom_minimum_size = Vector2(76, 20)
		b.pressed.connect(_on_lang.bind(l[0]))
		lrow.add_child(b)
		_lang_buttons.append(b)
	box.add_child(lrow)
	_mark_lang()

	# screen effect (author, 2026-11-25: unreadable text on a laptop)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	var cl := Label.new()
	cl.text = tr("Screen")
	cl.custom_minimum_size = Vector2(70, 0)
	crow.add_child(cl)
	for m in CRTS:
		var b := Button.new()
		b.text = tr(m[1])
		b.custom_minimum_size = Vector2(76, 20)
		b.pressed.connect(_on_crt.bind(m[0]))
		crow.add_child(b)
		_crt_buttons.append(b)
	box.add_child(crow)
	_mark_crt()

	# CC-BY needs the author named (Throne Room); the CC0 ones are thanked too
	var cr := Label.new()
	cr.text = tr("Music") + ": \"Medieval: King's Feast\", \"The Bard's Tale\" - RandomMind (CC0);
" 		+ "\"Throne Room\" - Of Far Different Nature (CC-BY 4.0). opengameart.org"
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.add_theme_font_size_override("font_size", 10)
	cr.add_theme_color_override("font_color", PixelUI.DIM.lightened(0.35))
	box.add_child(cr)

	var ok := Button.new()
	ok.text = tr("Close")
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.custom_minimum_size = Vector2(96, 20)
	ok.pressed.connect(close)
	box.add_child(ok)

	panel.reset_size()
	panel.position = ((Vector2(960, 540) - panel.size) / 2.0).round()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0, 0, 0, 0.6))


func _on_volume(v: float) -> void:
	volume = v / 100.0
	_vol_label.text = "%d%%" % roundi(v)
	apply()
	save()


func _on_lang(code: String) -> void:
	if code == locale:
		return
	locale = code
	apply()
	save()
	language_changed.emit()


func _on_crt(mode: String) -> void:
	crt = mode
	save()
	_mark_crt()
	crt_changed.emit()


func _mark_crt() -> void:
	for i in CRTS.size():
		_crt_buttons[i].modulate = Color.WHITE if CRTS[i][0] == crt else Color(1, 1, 1, 0.45)


func _mark_lang() -> void:
	for i in LANGS.size():
		_lang_buttons[i].modulate = Color.WHITE if LANGS[i][0] == locale else Color(1, 1, 1, 0.45)


func close() -> void:
	save()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
