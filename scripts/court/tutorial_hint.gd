class_name TutorialHint
extends Control
## Tutorial hints (author, DESIGN.md "Обучение"): a hint stops the game, stands
## in the middle of the screen over a darkened table with only its subject lit,
## and is shown once for all time (remembered between launches).
## Usage: await TutorialHint.show_once(parent, "blame", text, subject_rect)

signal closed

const SAVE := "user://tutorial.cfg"
static var memory_only := false   ## tools (screenshots) must not mark hints as seen
static var _seen := {}
static var _loaded := false
static var _open: TutorialHint = null   ## one hint at a time: the next one waits

var text := ""
var hole := Rect2()               ## the lit subject, in screen px


static func seen(id: String) -> bool:
	_load()
	return _seen.has(id)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(SAVE) == OK:
		for k in cf.get_section_keys("seen") if cf.has_section("seen") else PackedStringArray():
			_seen[k] = true


static func _mark(id: String) -> void:
	_seen[id] = true
	if memory_only:
		return
	var cf := ConfigFile.new()
	cf.load(SAVE)
	cf.set_value("seen", id, true)
	cf.save(SAVE)


## Shows the hint if it was never seen; waits until it is closed.
static func show_once(parent: Node, id: String, msg: String, subject: Rect2) -> void:
	if seen(id):
		return
	_mark(id)
	await show_hint(parent, msg, subject)


## Marks a hint as seen for this launch only (the tutorial teaches it itself).
static func skip_for_now(id: String) -> void:
	_load()
	_seen[id] = true


## Marks a hint as seen for good: another hint already said the same thing.
static func mark_seen(id: String) -> void:
	_load()
	_mark(id)


## Shows the hint every time (the tutorial); waits until it is closed.
static func show_hint(parent: Node, msg: String, subject: Rect2) -> void:
	# web freeze (2026-11-24): a hint waiting for a closed one hung for ever -
	# the closed one stays "valid" until freed, its signal never comes again
	while is_instance_valid(_open) and not _open.is_queued_for_deletion():
		await _open.closed
	var h := TutorialHint.new()
	_open = h
	h.text = msg
	h.hole = subject
	parent.add_child(h)
	var sfx := parent.get_node_or_null("/root/Sfx")   # autoload, not known to tool scripts
	if sfx:
		sfx.play("card_reveal")
	await h.closed


func _ready() -> void:
	size = Vector2(960, 540)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the game waits
	z_index = 50
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUI.panel_box(13.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(260, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 14)
	box.add_child(l)
	var ok := Button.new()
	ok.text = tr("Got it")
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.custom_minimum_size = Vector2(96, 20)   # author: the curls covered "Got it"
	ok.add_theme_font_size_override("font_size", 14)
	ok.pressed.connect(_close)
	box.add_child(ok)
	add_child(panel)
	panel.reset_size()
	panel.position = (Vector2(960, 540) - panel.size) / 2.0
	# keep the lit subject visible: move the window away if it covers it
	if Rect2(panel.position, panel.size).intersects(hole.grow(6)):
		panel.position.y = hole.end.y + 16 if hole.get_center().y < 270 else hole.position.y - panel.size.y - 16
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.6, 0.6)
	panel.create_tween().tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close() -> void:
	if _open == self:
		_open = null
	queue_free()
	closed.emit()


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	# the table goes dark round the subject
	var dark := Color(0, 0, 0, 0.62)
	var h := hole.grow(3)
	draw_rect(Rect2(0, 0, 960, h.position.y), dark)
	draw_rect(Rect2(0, h.end.y, 960, 540 - h.end.y), dark)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), dark)
	draw_rect(Rect2(h.end.x, h.position.y, 960 - h.end.x, h.size.y), dark)
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
	PixelUI.frame(self, Rect2i(h), Color(PixelUI.GOLD, pulse), 2)
