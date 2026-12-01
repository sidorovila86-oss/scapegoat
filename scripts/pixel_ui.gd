class_name PixelUI
extends RefCounted
## Placeholder UI drawing in the game's style: one flat colour per object,
## palette colours, hard pixel edges, cut corners like a carved print.

const BG := Color("1d0a10")
const BG_LIGHT := Color("2e141c")
const INK := Color("e8d8b0")       ## frame cream
const DIM := Color("5e4048")
const KING_RED := Color("d83a34")
const GOLD := Color("e0a030")
## The game's gothic pixel font (Claude's design, tools/font/gothic_font.py).
## Crisp only at 14 (1:1) or 28 (2x). Card faces keep the small engine font.
const FONT := preload("res://assets/fonts/gothic.ttf")
const FONT_SIZE := 14
## Gothic Pixel UI (free), recoloured to our gold (author): panels and buttons.
const PANEL_TEX := preload("res://assets/ui/gothic/panel_frame.png")
const METER_TEX := preload("res://assets/ui/gothic/meter_frame.png")
const BTN_TEX := {
	"normal": preload("res://assets/ui/gothic/button_normal.png"),
	"hover": preload("res://assets/ui/gothic/button_hover.png"),
	"pressed": preload("res://assets/ui/gothic/button_pressed.png"),
	"disabled": preload("res://assets/ui/gothic/button_disabled.png"),
}


## Ornate gold panel (9-slice). The frame line sits 5 px inside the texture,
## so it is pulled out to the panel's edge.
static func panel_box(margin := 10.0, tint := Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = PANEL_TEX
	sb.set_texture_margin_all(14)
	sb.set_content_margin_all(margin)
	sb.set_expand_margin_all(4)
	sb.modulate_color = tint
	return sb


## The same panel drawn straight onto a canvas item. `clean`: wider 9-slice
## margins so the curls by the corners stay whole and only the plain middle of
## each edge is stretched (author: tall frames looked cut badly). Needs the
## rect at least ~40 px on each side.
static func gothic_frame(ci: CanvasItem, rect: Rect2, tint := Color.WHITE, clean := false) -> void:
	var sb := panel_box(0.0, tint)
	if clean:
		sb.texture_margin_left = 19
		sb.texture_margin_right = 19
		sb.texture_margin_top = 18
		sb.texture_margin_bottom = 18
	ci.draw_style_box(sb, rect)


## A thin gold frame (author: the panel is too heavy for small boxes): a 1 px
## line with a dark line inside, and a small petal on each corner.
static func thin_frame(ci: CanvasItem, rect: Rect2) -> void:
	var r := Rect2i(rect)
	var gold := Color("c08428")
	var lite := Color("f0c860")
	var dark := Color("5c2e1e")
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), gold)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), gold)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), gold)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), gold)
	ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, 1), dark)
	ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 2, r.size.x - 2, 1), dark)
	ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 1, r.size.y - 2), dark)
	ci.draw_rect(Rect2(r.end.x - 2, r.position.y + 1, 1, r.size.y - 2), dark)
	var petal := [".#.", "#o#", ".#."]
	for corner in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]:
		ci.draw_rect(Rect2(corner - Vector2i(2, 2), Vector2(5, 5)), Color("12050a"))
		for py in 3:
			for px in 3:
				var ch: String = petal[py][px]
				if ch != ".":
					ci.draw_rect(Rect2(corner + Vector2i(px - 1, py - 1), Vector2.ONE), lite if ch == "o" else gold)
		for d in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
			ci.draw_rect(Rect2(corner + d, Vector2.ONE), gold)


## A meter: the gothic bar frame with arrow ends, coloured blocks inside.
static func gothic_meter(ci: CanvasItem, pos: Vector2, segments: int, value: int, col: Color, seg_w := 5) -> void:
	var w := segments * seg_w + 19
	var sb := StyleBoxTexture.new()
	sb.texture = METER_TEX
	sb.texture_margin_left = 10
	sb.texture_margin_right = 10
	sb.texture_margin_top = 5
	sb.texture_margin_bottom = 5
	ci.draw_style_box(sb, Rect2(pos, Vector2(w, 18)))
	var empty := Color("2a1a22")
	for i in segments:
		var r := Rect2(pos.x + 10 + i * seg_w, pos.y + 6, seg_w - 1, 6)
		var c := col if i < value else empty
		ci.draw_rect(r, c)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), c.lightened(0.35))
		ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), c.darkened(0.35))


static func _button_box(tex: Texture2D) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 10
	sb.texture_margin_right = 10
	sb.texture_margin_top = 5
	sb.texture_margin_bottom = 5
	sb.content_margin_left = 13   # clear of the curled ends (author: they covered the text)
	sb.content_margin_right = 13
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb


## 1 px frame with the four corner pixels cut off.
static func frame(ci: CanvasItem, rect: Rect2i, color: Color, thick := 1) -> void:
	for t in thick:
		var r := rect.grow(-t)
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), color)
		ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 1, r.size.x - 2, 1), color)
		ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
		ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)


## Segmented bar: `segments` blocks, filled ones in `color`, empty ones dim.
static func bar(ci: CanvasItem, pos: Vector2i, value: float, color: Color, segments := 10, seg_w := 5, seg_h := 3) -> void:
	var filled := roundi(value / 100.0 * segments)
	for i in segments:
		var c := color if i < filled else DIM
		ci.draw_rect(Rect2(pos.x + i * (seg_w + 1), pos.y, seg_w, seg_h), c)


static func bar_width(segments := 10, seg_w := 5) -> int:
	return segments * (seg_w + 1) - 1


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = FONT
	th.default_font_size = FONT_SIZE
	var font: Font = FONT
	if font.fallbacks.is_empty():
		font.fallbacks = [ThemeDB.fallback_font]   # signs the gothic font lacks
	th.set_color("font_color", "Label", INK)
	th.set_color("default_color", "RichTextLabel", INK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = BG_LIGHT
	normal.border_color = INK
	normal.set_border_width_all(1)
	normal.set_content_margin_all(2)
	normal.content_margin_top = 0
	normal.content_margin_bottom = 0
	var hover := normal.duplicate()
	hover.border_color = GOLD
	var pressed := normal.duplicate()
	pressed.bg_color = BG
	pressed.border_color = GOLD
	# author: gothic buttons from the UI pack (the flat ones above stay as a fallback)
	th.set_stylebox("disabled", "Button", _button_box(BTN_TEX["disabled"]))
	th.set_color("font_disabled_color", "Button", DIM.lightened(0.2))
	th.set_stylebox("normal", "Button", _button_box(BTN_TEX["normal"]))
	th.set_stylebox("hover", "Button", _button_box(BTN_TEX["hover"]))
	th.set_stylebox("pressed", "Button", _button_box(BTN_TEX["pressed"]))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", INK)
	th.set_color("font_hover_color", "Button", GOLD)
	th.set_color("font_pressed_color", "Button", GOLD)
	return th
