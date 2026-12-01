class_name SeatView
extends Control
## A courtier's portrait at the table: frame, name, blame pips, coins, cards.
## Whose turn it is grows a little and twitches (author: no glow).

signal clicked(view: SeatView)
signal hover_changed(view: SeatView, on: bool)

const W := 68
const H := 112

var c: Courtier
var active := false
var targetable := false
var _t := 0.0
var _flash := 0.0
var _flash_color := Color.WHITE
var _base_pos := Vector2.ZERO
var _grow := 0.0
var _revive := -1.0               ## Old soldier: <0 off, else seconds into the animation
const REVIVE_TIME := 2.2


func setup(courtier: Courtier) -> void:
	c = courtier
	size = Vector2(W, H)
	_base_pos = c.seat - Vector2(W / 2.0, 42)
	position = _base_pos
	pivot_offset = Vector2(W / 2.0, 42)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func() -> void: hover_changed.emit(self, true))
	mouse_exited.connect(func() -> void: hover_changed.emit(self, false))


## Author: the axe falls, he dies... and gets up again (Old soldier).
func revive() -> void:
	_revive = 0.0


func flash(col: Color) -> void:
	_flash = 1.0
	_flash_color = col


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 1.5)
	# active seat: a bit bigger, and every ~1.3 s a short 1 px twitch
	var on := active and c.alive
	_grow = move_toward(_grow, 1.0 if on else 0.0, delta * 6.0)
	scale = Vector2.ONE * (1.0 + 0.08 * _grow)
	var twitch := Vector2.ZERO
	if on and fmod(_t, 1.3) < 0.16:
		twitch = Vector2(1 if int(_t * 40.0) % 2 == 0 else -1, 0)
	if _revive >= 0.0:
		_revive += delta
		if _revive < 0.5:     # the blow: a hard shake
			twitch += Vector2(randf_range(-3, 3), randf_range(-2, 2))
		elif _revive > 1.3 and _revive < 1.6:   # gets up: a little hop
			twitch.y -= sin((_revive - 1.3) / 0.3 * PI) * 6.0
		if _revive >= REVIVE_TIME:
			_revive = -1.0
	position = (_base_pos + twitch).round()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
		accept_event()


func _draw() -> void:
	var font := PixelUI.FONT
	var lit := active or targetable or c.is_player
	if targetable:
		var a := 0.35 + 0.25 * sin(_t * 8.0)
		draw_rect(Rect2(-4, -4, W + 8, 92), Color(PixelUI.GOLD, a))
	draw_rect(Rect2(0, 0, W, 84), PixelUI.BG)
	draw_texture(c.portrait, Vector2(2 + (64 - c.portrait.get_width()) / 2, 2 + 80 - c.portrait.get_height()))
	if not c.alive:
		draw_rect(Rect2(2, 2, 64, 80), Color(0, 0, 0, 0.6))
		draw_line(Vector2(6, 6), Vector2(62, 78), PixelUI.KING_RED, 3)
		draw_line(Vector2(62, 6), Vector2(6, 78), PixelUI.KING_RED, 3)
	if _revive >= 0.0:
		_draw_revive()
	if _flash > 0.0:
		draw_rect(Rect2(2, 2, 64, 80), Color(_flash_color, _flash * 0.5))
	var fc := c.color if lit else c.color.darkened(0.25)
	if targetable:
		fc = PixelUI.GOLD
	PixelUI.frame(self, Rect2i(0, 0, W, 84), fc, 3 if active else (2 if lit else 1))
	# name plate
	var name_text := tr(c.display_name).to_upper()
	draw_rect(Rect2(2, 85, W - 4, 10), PixelUI.BG)
	draw_string(font, Vector2(0, 93), name_text, HORIZONTAL_ALIGNMENT_CENTER, W, 14, c.color)
	if not c.alive:
		return
	# blame pips: one block per point of blame up to execution
	draw_rect(Rect2(2, 96, W - 4, 15), PixelUI.BG)
	# author: the limit differs (Queen 6, Marshal 5): the pips share the same 28 px
	var n := int(Court.blame_limit(c))
	var pw := floori((28.0 - (n - 1)) / n)
	for i in n:
		var x := 4 + i * (pw + 1)
		var r := Rect2(x, 99, pw, 6)
		draw_rect(r, Color("3a2030"))
		var fill := clampf(c.blame - i, 0.0, 1.0)
		if fill > 0.0:
			draw_rect(Rect2(x, 99, pw * fill, 6), PixelUI.KING_RED)
	draw_string(font, Vector2(34, 106), "%dK" % c.coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PixelUI.GOLD)
	draw_string(font, Vector2(52, 106), "%d" % c.hand.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PixelUI.INK)
	draw_rect(Rect2(48, 99, 3, 5), PixelUI.INK)


## Old soldier: red flash and the dead cross, held a moment; then the cross
## fades in a gold flash and the portrait is back.
func _draw_revive() -> void:
	var t := _revive
	var dead := 1.0
	if t > 1.1:
		dead = clampf(1.0 - (t - 1.1) / 0.35, 0.0, 1.0)
	if t < 0.25:   # the blow
		draw_rect(Rect2(2, 2, 64, 80), Color(PixelUI.KING_RED, 0.7 * (1.0 - t / 0.25)))
	if dead > 0.0:
		var grow := clampf(t / 0.2, 0.0, 1.0)   # the cross is slashed in
		draw_rect(Rect2(2, 2, 64, 80), Color(0, 0, 0, 0.6 * dead))
		var a := Vector2(6, 6); var b := Vector2(62, 78); var c2 := Vector2(62, 6); var d := Vector2(6, 78)
		draw_line(a, a.lerp(b, grow), Color(PixelUI.KING_RED, dead), 3)
		draw_line(c2, c2.lerp(d, grow), Color(PixelUI.KING_RED, dead), 3)
	if t > 1.1 and t < 1.9:   # back: a gold burst
		var k := 1.0 - (t - 1.1) / 0.8
		draw_rect(Rect2(2, 2, 64, 80), Color(PixelUI.GOLD, 0.55 * k))
		PixelUI.frame(self, Rect2i(-2, -2, W + 4, 88), Color(PixelUI.GOLD, k), 2)
