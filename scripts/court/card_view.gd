class_name CardView
extends Control
## One card: pixel frame + icon textures (assets/cards), text drawn on top.

signal clicked(view: CardView)
signal hover_changed(view: CardView, on: bool)
signal drag_ended(view: CardView)

const W := 60
const H := 84
const D := preload("res://scripts/court/court_data.gd")
const KIND_COLORS := {
	"help": Color("e8d8b0"), "sabotage": Color("d83a34"), "intrigue": Color("9a88c8"),
	"economy": Color("e0a030"), "instant": Color("6a9ac0"), "influence": Color("e8d8b0"),
}
const TEX_FACE := preload("res://assets/cards/card_face.png")
const NARROW := preload("res://assets/fonts/gothic_narrow.ttf")   ## card titles, 1:1 at 14
const TEX_BACK := preload("res://assets/cards/card_back.png")
const TITLE_INK := Color("4a121c")
## card id -> icon (Claude's placeholder art, the author may redraw)
var ICONS := {
	"inf1": preload("res://assets/cards/icon_influence.png"),
	"inf2": preload("res://assets/cards/icon_influence.png"),
	"inf3": preload("res://assets/cards/icon_influence.png"),
	"inf5": preload("res://assets/cards/icon_influence.png"),
	"purse": preload("res://assets/cards/icon_taxes.png"),
	"inf9": preload("res://assets/cards/icon_influence.png"),
	"bribe": preload("res://assets/cards/icon_bribe.png"),
	"tribunal": preload("res://assets/cards/icon_tribunal.png"),
	"duel": preload("res://assets/cards/icon_duel.png"),
	"absolution": preload("res://assets/cards/icon_absolution.png"),
	"rumour": preload("res://assets/cards/icon_rumour.png"),
	"tagalong": preload("res://assets/cards/icon_tagalong.png"),
	"dirt": preload("res://assets/cards/icon_dirt.png"),
	"expose": preload("res://assets/cards/icon_expose.png"),
	"shift_blame": preload("res://assets/cards/icon_shift_blame.png"),
	"taxes": preload("res://assets/cards/icon_taxes.png"),
	"kickback": preload("res://assets/cards/icon_kickback.png"),
	"whisper": preload("res://assets/cards/icon_whisper.png"),
	"delegate": preload("res://assets/cards/icon_delegate.png"),
	"confiscate": preload("res://assets/cards/icon_confiscate.png"),
	"swap": preload("res://assets/cards/icon_swap.png"),
	"suggest": preload("res://assets/cards/icon_suggest.png"),
}
## author: rare influence glows. epic = purple, legendary = gold.
const RARITY_COLORS := {"epic": Color("b45cf0"), "legendary": Color("ffc93c")}
const RARITY_INK := {"epic": Color("5a1888"), "legendary": Color("8a5200")}
const BACK := Color("2a0c16")
const BACK_EDGE := Color("8a2c2c")

var entry := ""          ## hand entry ("@id" = building card) or card id
var face_up := true
var cancelled := false
var value := 0           ## shown on revealed cards
var show_value := false
var dimmed := false
var hovered := false
var personal_color := Color(0, 0, 0, 0)
var played_by: Courtier = null  ## set on revealed cards

## --- juice (hand cards): springs, drag, flip, shine ---
var spring := false      ## hand card: position/rotation/scale follow home_* on springs
var home_pos := Vector2.ZERO
var home_rot := 0.0
var home_scale := 1.0
var dragging := false
var drag_offset := Vector2.ZERO
var flip := 1.0          ## -1 back .. 1 face; the card is as wide as |flip|
var lift := 0.0          ## 0 on the table .. 1 held high: longer shadow
var shine := -1.0        ## 0..1 a light band runs over the card, <0 off
var _pos := Vector2.ZERO
var _vel := Vector2.ZERO
var _rot := 0.0
var _rvel := 0.0
var _scl := 1.0
var _svel := 0.0
var _press := false
var _press_at := Vector2.ZERO
var _phase := randf() * TAU
var _t := 0.0
var _rare := ""          ## "", "epic", "legendary"
var _was_up := false
var _flare := -1.0       ## 0..1 burst when a rare card turns face up, <0 off
var _next_shine := 1.5
const DRAG_START := 6.0


func setup(e: String, up := true) -> void:
	entry = e
	face_up = up
	size = Vector2(W, H)
	pivot_offset = Vector2(W / 2.0, H / 2.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func() -> void:
		hovered = true
		if spring and not dragging:
			shine = 0.0
			punch(0.06)
			Sfx.play("card_hover", -8.0, 0.15)
		hover_changed.emit(self, true)
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hovered = false
		hover_changed.emit(self, false)
		queue_redraw())


func card_id() -> String:
	return Court.card_id(entry)


func is_building() -> bool:
	return entry.begins_with("@")


func color() -> Color:
	if personal_color.a > 0.0:
		return personal_color
	return KIND_COLORS[D.CARDS[card_id()]["kind"]]


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			if not spring:
				clicked.emit(self)
			else:
				_press = true
				_press_at = CrtCurve.mouse(self)
				punch(-0.08)
		elif _press:
			_press = false
			if dragging:
				dragging = false
				Sfx.play("card_place", -4.0)
				drag_ended.emit(self)
			else:
				clicked.emit(self)
		accept_event()
	var mm := event as InputEventMouseMotion
	if mm and _press and not dragging and CrtCurve.mouse(self).distance_to(_press_at) > DRAG_START:
		dragging = true
		drag_offset = _press_at - global_position
		punch(0.1)
		Sfx.play("card_pick")


## Put the card somewhere and let the springs take it from there.
func place(p: Vector2, rot := 0.0, scl := 1.0) -> void:
	_pos = p
	position = p
	_rot = rot
	rotation = rot
	_scl = scl
	_vel = Vector2.ZERO
	_rvel = 0.0
	_svel = 0.0


## A kick to the scale spring: + pops, - squashes.
func punch(amount: float) -> void:
	_svel += amount * 30.0


## Dealt from the deck: flies in face down, flips over on the way.
func deal(from: Vector2, delay: float) -> void:
	place(from, -0.7, 0.7)
	flip = -1.0
	face_up = false
	visible = false
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		visible = true
		Sfx.play("card_deal", -2.0, 0.12)
		_vel = Vector2(-260, -120)
		_rvel = 3.0)
	tw.tween_interval(0.12)
	tw.tween_property(self, "flip", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: punch(0.12))


func _process(delta: float) -> void:
	_t += delta
	_rare_tick(delta)
	if shine >= 0.0:
		shine += delta / 0.35
		if shine > 1.0:
			shine = -1.0
		queue_redraw()
	var up := flip > 0.0
	if up != face_up and (spring or flip < 1.0):
		face_up = up
		if up:
			Sfx.play("card_flip", -4.0)
		queue_redraw()
	if not spring:
		if flip < 1.0:
			scale.x = absf(flip) * scale.y
		return
	delta = minf(delta, 1.0 / 30.0)
	# position: an underdamped spring, so cards overshoot a little and settle
	var target := home_pos
	if dragging:
		target = CrtCurve.local_mouse(get_parent()) - drag_offset
	var k := 260.0 if dragging else 170.0
	_vel += ((target - _pos) * k - _vel * 17.0) * delta
	_pos += _vel * delta
	position = _pos.round()
	# rotation: home + sway from speed (held cards swing) + slow idle breathing
	var rt := home_rot + sin(_t * 1.4 + _phase) * 0.012
	rt += clampf(_vel.x * 0.0011, -0.35, 0.35)
	if hovered and not dragging:
		rt += clampf((CrtCurve.local_mouse(self).x - W / 2.0) / W, -0.5, 0.5) * 0.14
	_rvel += ((rt - _rot) * 220.0 - _rvel * 16.0) * delta
	_rot += _rvel * delta
	rotation = _rot
	var st := home_scale
	_svel += ((st - _scl) * 320.0 - _svel * 14.0) * delta
	_scl += _svel * delta
	scale = Vector2(_scl * absf(flip), _scl)
	var lt := 1.0 if dragging else (0.5 if hovered else 0.0)
	if absf(lt - lift) > 0.01:
		lift = lerpf(lift, lt, minf(1.0, delta * 12.0))
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var tint := Color(0.55, 0.55, 0.55) if dimmed else Color.WHITE
	if spring or lift > 0.0:
		# shadow on the table: the higher the card, the further it falls
		var off := Vector2(2, 3) + Vector2(4, 8) * lift
		draw_rect(Rect2(off + Vector2(1, 0), Vector2(W - 2, H)), Color(0.04, 0.0, 0.02, 0.5))
		draw_rect(Rect2(off + Vector2(0, 1), Vector2(W, H - 2)), Color(0.04, 0.0, 0.02, 0.5))
	if not face_up:
		draw_texture(TEX_BACK, Vector2.ZERO, tint)
		_draw_shine()
		return
	var card: Dictionary = D.CARDS[card_id()]
	if _rare != "":
		_draw_rare_glow()
	draw_texture(TEX_FACE, Vector2.ZERO, tint)
	if _rare != "":
		_draw_rare_frame()
	elif hovered:
		PixelUI.frame(self, Rect2i(0, 0, W, H), Color("f0c050"), 2)
	# author: no owner's colour stripe under the title on personal cards
	# title on the wide cream plate at the bottom, gothic narrow, up to 2 lines
	_draw_title(tr(card["name"]), TITLE_INK * tint)
	var big := ""
	if show_value and value != 0:
		big = ("+%d" if value > 0 else "%d") % value
	elif card_id() == "purse":
		big = "K"
	elif card["kind"] == "influence":
		big = "±%d" % card["power"]
	elif card.has("power"):
		big = "+%d" % card["power"] if card["power"] > 0 else "%d" % card["power"]
	elif card.has("cost"):
		big = "%dK" % card["cost"]
	var icon: Texture2D = ICONS.get(card_id())
	if icon:
		draw_texture(icon, Vector2(18, 9), tint)
	else:
		# no icon yet: the kind colour as a plain gem
		var c := Vector2(W / 2.0, 21)
		var kc: Color = KIND_COLORS[card["kind"]] if personal_color.a == 0.0 else personal_color
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), kc * tint)
	if big != "":
		var ink: Color = RARITY_INK[_rare] if _rare != "" else PixelUI.INK
		draw_string(PixelUI.FONT, Vector2(3, 47), big, HORIZONTAL_ALIGNMENT_CENTER, W - 6, 14, ink * tint)
	# author: no tag at the bottom (type / "your decree" said nothing new;
	# Shift explains the card, the tutorial explains "at once" cards)
	if played_by != null:
		# revealed card: whose it is (author: shown right at the reveal)
		# author: the card's edge takes the owner's colour, no name band
		var oc: Color = played_by.color
		draw_rect(Rect2(1, 1, W - 2, 1), oc.lightened(0.35)); draw_rect(Rect2(1, H - 2, W - 2, 1), oc.lightened(0.35))
		draw_rect(Rect2(1, 1, 1, H - 2), oc.lightened(0.35)); draw_rect(Rect2(W - 2, 1, 1, H - 2), oc.lightened(0.35))
		draw_rect(Rect2(2, 2, W - 4, 1), oc); draw_rect(Rect2(2, H - 3, W - 4, 1), oc)
		draw_rect(Rect2(2, 2, 1, H - 4), oc); draw_rect(Rect2(W - 3, 2, 1, H - 4), oc)
	elif card.has("target") and big == "":
		draw_string(NARROW, Vector2(3, 47), tr("+ target"), HORIZONTAL_ALIGNMENT_CENTER, W - 6, 14, PixelUI.DIM * tint)
	if cancelled:
		draw_line(Vector2(6, 6), Vector2(W - 6, H - 6), PixelUI.KING_RED, 3)
		draw_line(Vector2(W - 6, 6), Vector2(6, H - 6), PixelUI.KING_RED, 3)
	_draw_shine()
	if _rare != "":
		_draw_rare_sparks()
		_draw_flare()


# ------------------------------------------------------------ rare cards ---
## Epic (purple) and legendary (gold) influence: a breathing glow, a frame,
## sparks running round the edge, a shine now and then, a burst when revealed.
func _rare_tick(delta: float) -> void:
	if entry == "" or not D.CARDS.has(card_id()):
		return
	_rare = D.CARDS[card_id()].get("rarity", "")
	if _rare == "":
		return
	if face_up and not _was_up:
		_flare = 0.0
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null and is_visible_in_tree():
			sfx.play("card_reveal", 0.0, 0.05)
	_was_up = face_up
	if _flare >= 0.0:
		_flare += delta / 0.8
		if _flare > 1.0:
			_flare = -1.0
	if face_up:
		_next_shine -= delta
		if _next_shine <= 0.0 and shine < 0.0:
			shine = 0.0
			_next_shine = 2.2 if _rare == "legendary" else 3.6
		queue_redraw()


func _pulse() -> float:
	return 0.5 + 0.5 * sin(_t * (3.2 if _rare == "legendary" else 2.2))


func _draw_rare_glow() -> void:
	var c: Color = RARITY_COLORS[_rare]
	var reach := 4 if _rare == "legendary" else 3
	for i in range(reach, 0, -1):
		var a := (0.10 + 0.10 * _pulse()) * (1.0 - float(i - 1) / reach)
		draw_rect(Rect2(-i, -i + 1, W + i * 2, H + i * 2 - 2), Color(c, a))
		draw_rect(Rect2(-i + 1, -i, W + i * 2 - 2, H + i * 2), Color(c, a))


func _draw_rare_frame() -> void:
	var c: Color = RARITY_COLORS[_rare]
	var hi := c.lightened(0.5)
	PixelUI.frame(self, Rect2i(0, 0, W, H), c.lerp(hi, _pulse() * (1.0 if hovered else 0.5)), 2)
	# corner gems
	for p in [Vector2(3, 3), Vector2(W - 5, 3), Vector2(3, H - 5), Vector2(W - 5, H - 5)]:
		draw_rect(Rect2(p, Vector2(2, 2)), hi)


## A point on the card's edge, t in 0..1 clockwise from the top-left.
func _edge(t: float) -> Vector2:
	var per := 2.0 * (W + H)
	var d := fposmod(t, 1.0) * per
	if d < W:
		return Vector2(d, 0)
	d -= W
	if d < H:
		return Vector2(W - 1, d)
	d -= H
	if d < W:
		return Vector2(W - 1 - d, H - 1)
	return Vector2(0, H - 1 - (d - W))


func _draw_rare_sparks() -> void:
	var c: Color = RARITY_COLORS[_rare]
	var n := 6 if _rare == "legendary" else 3
	var speed := 0.11 if _rare == "legendary" else 0.07
	for i in n:
		var t := _t * speed + float(i) / n
		var p := _edge(t).floor()
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(c.lightened(0.3), 0.55))
		draw_rect(Rect2(p, Vector2(1, 1)), Color.WHITE)
		# a short tail behind
		for k in range(1, 4):
			var q := _edge(t - k * 0.006).floor()
			draw_rect(Rect2(q, Vector2(1, 1)), Color(c, 0.7 - k * 0.2))
	if _rare == "legendary":
		# twinkling stars over the card, each in its own rhythm
		for i in 5:
			var ph := _t * 1.7 + i * 1.9
			var a := maxf(0.0, sin(ph))
			if a < 0.2:
				continue
			var sd := floori(ph / TAU) * 7 + i * 13
			var pos := Vector2(6 + (sd * 37) % (W - 12), 18 + (sd * 53) % (H - 36)).floor()
			var col := Color(1.0, 0.95, 0.7, a)
			draw_rect(Rect2(pos, Vector2(1, 1)), col)
			if a > 0.7:
				draw_rect(Rect2(pos + Vector2(-1, 0), Vector2(3, 1)), Color(col, a * 0.6))
				draw_rect(Rect2(pos + Vector2(0, -1), Vector2(1, 3)), Color(col, a * 0.6))


## The burst when it turns face up: a ring flies out and rays shoot from the edges.
func _draw_flare() -> void:
	if _flare < 0.0:
		return
	var c: Color = RARITY_COLORS[_rare]
	var e := 1.0 - pow(1.0 - _flare, 3.0)
	var g := roundi(e * (18.0 if _rare == "legendary" else 12.0))
	var a := 1.0 - _flare
	PixelUI.frame(self, Rect2i(-g, -g, W + g * 2, H + g * 2), Color(c.lightened(0.4), a), 2 if _rare == "legendary" else 1)
	var rays := 12 if _rare == "legendary" else 8
	var mid := Vector2(W, H) / 2.0
	for i in rays:
		var dir := Vector2.from_angle(TAU * i / rays + 0.3)
		var p := (mid + dir * Vector2(W, H) * 0.5 * (0.6 + e * 0.9)).floor()
		draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, 1.0, 0.9, a))
	if _flare < 0.15:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, 0.5 * (1.0 - _flare / 0.15)))


## A diagonal band of light running over the card, row by row (pixel look).
func _draw_shine() -> void:
	if shine < 0.0:
		return
	var x := lerpf(-30.0, W + 40.0, shine)
	for y in range(2, H - 2):
		var x0 := clampf(x - y * 0.45, 2.0, W - 2.0)
		var x1 := clampf(x - y * 0.45 + 7.0, 2.0, W - 2.0)
		if x1 > x0:
			draw_rect(Rect2(x0, y, x1 - x0, 1), Color(1.0, 0.85, 0.4, 0.4) if _rare == "legendary" else (Color(0.85, 0.7, 1.0, 0.32) if _rare == "epic" else Color(1.0, 0.95, 0.8, 0.22)))
		var x2 := clampf(x - y * 0.45 + 10.0, 2.0, W - 2.0)
		var x3 := clampf(x - y * 0.45 + 12.0, 2.0, W - 2.0)
		if x3 > x2:
			draw_rect(Rect2(x2, y, x3 - x2, 1), Color(1.0, 0.95, 0.8, 0.12))


## largest font size (down to 4) at which the text fits the plate
## The card name on the bottom plate (y 53..78): one line in the middle, or
## two lines split between words (author: gothic pixel letters on the cards).
func _draw_title(title: String, ink: Color) -> void:
	var width := W - 6.0
	var words := title.split(" ")
	var lines: Array[String] = [title]
	if NARROW.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > width - 8 and words.size() > 1:   # keep a margin
		# the split that leaves the longer line shortest
		var best := ""
		var best_w := INF
		for i in range(1, words.size()):
			var a := " ".join(words.slice(0, i))
			var b := " ".join(words.slice(i))
			var w := maxf(NARROW.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, NARROW.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
			if w < best_w:
				best_w = w
				best = a + "
" + b
		lines.assign(best.split("
"))
	var y0 := 69.0 if lines.size() == 1 else 63.0
	for i in lines.size():
		draw_string(NARROW, Vector2(3, y0 + i * 12), lines[i], HORIZONTAL_ALIGNMENT_CENTER, width, 14, ink)


func _fit(font: Font, text: String, width: float, size_max: int) -> int:
	var fs := size_max
	while fs > 4 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs
