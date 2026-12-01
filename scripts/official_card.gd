class_name OfficialCard
extends Control
## A portrait in the power tree: frame in the owner's colour, name,
## two segmented bars (trust in you, the king's trust in them).

signal hovered(card: OfficialCard)
signal unhovered(card: OfficialCard)
signal picked(card: OfficialCard)

const W := 68
const H := 104

var official: Official
var highlight := false
var enabled := true


func setup(o: Official) -> void:
	official = o
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var tex := TextureRect.new()
	tex.texture = o.portrait
	tex.position = Vector2(2, 2)
	tex.size = Vector2(64, 80)
	tex.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex)

	var label := Label.new()
	label.text = tr(o.display_name).to_upper()
	label.position = Vector2(0, 83)
	label.size = Vector2(W, 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", o.color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)

	mouse_entered.connect(func() -> void: hovered.emit(self))
	mouse_exited.connect(func() -> void: unhovered.emit(self))


func _gui_input(event: InputEvent) -> void:
	if not enabled:
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(self)


func _draw() -> void:
	var lit := highlight and enabled
	var c := official.color if lit else official.color.darkened(0.5)
	PixelUI.frame(self, Rect2i(0, 0, W, 84), c, 2 if lit else 1)
	var bx := (W - PixelUI.bar_width()) / 2
	PixelUI.bar(self, Vector2i(bx, 95), official.trust_you, PixelUI.INK)
	PixelUI.bar(self, Vector2i(bx, 100), official.trust_king, PixelUI.KING_RED)
