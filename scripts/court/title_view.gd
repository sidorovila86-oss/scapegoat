class_name TitleView
extends Control
## The title picture (art/all.pxo, 320x180) at x3, alive: candles burn, the
## king's eyes smoulder and blood drips from his mouth, feathers sway now and
## then, the Mistress tilts her head, the Marshal, the Bishop and the Queen breathe, glints on the monocle, the mitre and the crown.
## All coordinates are in art pixels of the 320x180 picture.

## Author (2026-11-21, chosen in the visual chat): "blacklight" look - neon courtiers on a
## dithered sunset-to-olive background (m6). false = the old dark-burgundy picture.
const BLACKLIGHT := false
const TEX := preload("res://assets/title/title_blacklight.png") if BLACKLIGHT else preload("res://assets/title/title.png")
## old colour -> neon (the sway zones find figures by colour)
const NEON := {"6ec4ec": Color8(0, 225, 255), "b078e8": Color8(185, 90, 255), "1fa0a0": Color8(40, 110, 255),
	"60c868": Color8(150, 255, 30), "d04880": Color8(255, 40, 170), "e0a030": Color8(255, 200, 0)}
const SWAY := preload("res://shaders/title_sway.gdshader")
const K := 3.0
const DARK := Color8(29, 10, 16)
const GOLD := Color8(224, 160, 48)
const RED := Color8(216, 58, 52)
const WHITE := Color.WHITE

## candle: x, y of the flame's lowest pixel, height of the drawn flame
const CANDLES := [
	[108, 47, 3], [114, 46, 4], [118, 48, 3],      # candelabrum, left
	[202, 58, 4], [208, 59, 3],                     # candelabrum, right
	[112, 89, 2], [122, 95, 3], [206, 98, 3], [215, 104, 3],   # on the table
	[257, 9, 3], [266, 8, 3], [278, 2, 3], [291, 6, 2], [301, 9, 2],   # chandelier
]
const EYES := [Vector2i(157, 42), Vector2i(158, 43), Vector2i(159, 43), Vector2i(160, 44),
	Vector2i(168, 42), Vector2i(167, 43), Vector2i(166, 43), Vector2i(165, 44)]
const EYE_CORE := [Vector2i(158, 43), Vector2i(167, 43)]
const MOUTH := Vector2(157, 58)
const DRIP_END := 72.0
## glint: position, period (s), offset (s)
const GLINTS := [[Vector2i(237, 63), 3.5, 0.4], [Vector2i(81, 19), 4.3, 2.1], [Vector2i(262, 91), 5.1, 3.3]]
## sway zone: rect, colour, motion (amp x, amp y, speed, phase), anchor (x, y, length,
## mode: 0 sway, 1 breath, 2 gust), gust (period s, duration s; mode 2 only)
const ZONES := [
	[Vector4(84, 76, 100, 92), Color8(110, 196, 236), Vector4(1.4, 0, 9.0, 0), Vector4(86, 92, 12, 2), Vector4(5.5, 1.4, 0, 0)],    # Favourite's plume
	[Vector4(243, 40, 258, 52), Color8(224, 160, 48), Vector4(1.4, 0, 9.0, 2.5), Vector4(244, 52, 10, 2), Vector4(6.5, 1.4, 0, 0)], # Treasurer's feather
	[Vector4(278, 44, 314, 70), Color8(96, 200, 104), Vector4(1.4, 0, 2.2, 1.0), Vector4(296, 72, 22, 2), Vector4(7.0, 2.8, 0, 0)], # Mistress tilts her head
	[Vector4(0, 30, 62, 64), Color8(31, 160, 160), Vector4(0, -1, 1.6, 0), Vector4(0, 0, 0, 1), Vector4.ZERO],         # Marshal: head and shoulders
	[Vector4(56, 50, 112, 112), Color8(208, 72, 128), Vector4(0, -1, 1.3, 1.5), Vector4(0, 0, 0, 1), Vector4.ZERO],    # Bishop: body, not the head
	[Vector4(232, 86, 302, 150), Color8(176, 120, 232), Vector4(0, -1, 1.1, 3.0), Vector4(0, 0, 0, 1), Vector4.ZERO],  # Queen breathes
]

var t := 0.0
var _img: Image             ## the picture, to repaint under a candle flame
var _flames := []           ## per candle: [height, lean, timer]
var _embers := []           ## [pos, vel, age, life]
var _ember_timer := 0.0
var _drip_y := -1.0         ## < 0: forming at the mouth
var _drip_v := 0.0
var _drip_wait := 0.5
var _fx: Control


func _ready() -> void:
	size = Vector2(960, 540)
	var pic := TextureRect.new()
	pic.texture = TEX
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(960, 540)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SWAY
	var rects: Array[Vector4] = []
	var cols: Array[Vector4] = []
	var motion: Array[Vector4] = []
	var anchor: Array[Vector4] = []
	var gust: Array[Vector4] = []
	for z in ZONES:
		rects.append(z[0])
		var c: Color = z[1]
		if BLACKLIGHT:
			c = NEON.get(c.to_html(false), c)
		cols.append(Vector4(c.r, c.g, c.b, 1))
		motion.append(z[2])
		anchor.append(z[3])
		gust.append(z[4])
	for i in 8 - ZONES.size():
		for a in [rects, cols, motion, anchor, gust]:
			a.append(Vector4.ZERO)
	mat.set_shader_parameter("count", ZONES.size())
	mat.set_shader_parameter("rects", rects)
	mat.set_shader_parameter("cols", cols)
	mat.set_shader_parameter("motion", motion)
	mat.set_shader_parameter("anchor", anchor)
	mat.set_shader_parameter("gust", gust)
	if BLACKLIGHT:
		mat.set_shader_parameter("dark", Vector3(0.05, 0.045, 0.04))   # fade to near-black, not burgundy
	pic.material = mat
	_img = TEX.get_image()
	add_child(pic)

	_fx = Control.new()
	_fx.scale = Vector2(K, K)
	_fx.size = Vector2(320, 180)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	for c in CANDLES:
		_flames.append([c[2], 0, randf() * 0.1])


func _process(delta: float) -> void:
	t += delta
	for f in _flames:
		f[2] -= delta
		if f[2] <= 0.0:
			f[2] = randf_range(0.06, 0.14)
			f[0] = randi_range(0, 2)        # added to the base height - 1
			f[1] = [-1, 0, 0, 0, 1].pick_random()
	# embers rising from the king's eyes
	_ember_timer -= delta
	if _ember_timer <= 0.0:
		_ember_timer = randf_range(0.12, 0.3)
		var e: Vector2i = EYES.pick_random()
		_embers.append([Vector2(e), Vector2(randf_range(-3, 3), randf_range(-12, -7)), 0.0, randf_range(0.4, 0.8)])
	for e in _embers:
		e[0] += e[1] * delta
		e[2] += delta
	_embers = _embers.filter(func(e): return e[2] < e[3])
	# blood drop from the mouth
	if _drip_wait > 0.0:
		_drip_wait -= delta
	elif _drip_y < 0.0:
		_drip_y = MOUTH.y
		_drip_v = 0.0
	else:
		_drip_v += 60.0 * delta
		_drip_y += _drip_v * delta
		if _drip_y > DRIP_END:
			_drip_y = -1.0
			_drip_wait = randf_range(0.9, 1.8)
	_fx.queue_redraw()


## The dark gap colour by this pixel (the darkest neighbour in its row): the picture
## itself has a static flame here, the animated one is drawn over the gap.
func _bg_at(x: int, y: int) -> Color:
	if _img == null or not BLACKLIGHT:
		return DARK   # the old picture: the gap is always this colour
	var best := Color(1, 1, 1)
	for dx in [-3, -2, 2, 3]:
		var c := _img.get_pixel(clampi(x + dx, 0, 319), y)
		if c.get_luminance() < best.get_luminance():
			best = c
	return best


func _px(p: Vector2i, c: Color) -> void:
	_fx.draw_rect(Rect2(p, Vector2.ONE), c)


func _draw_fx() -> void:
	# candles
	for i in CANDLES.size():
		var x: int = CANDLES[i][0]
		var yb: int = CANDLES[i][1]
		var h: int = CANDLES[i][2]
		for k in h:   # erase the drawn flame with what the picture has there
			_px(Vector2i(x, yb - k), _bg_at(x, yb - k))
		var fh: int = clampi(h - 1 + _flames[i][0], 1, h + 1)
		for k in fh:
			var top := k == fh - 1 and fh > 1
			_px(Vector2i(x + (_flames[i][1] if top else 0), yb - k), RED if top else GOLD)
	# the king's eyes: smoulder, white-hot at the peak
	var glow := 0.5 + 0.5 * sin(t * 3.0) + randf_range(-0.15, 0.15)
	for e in EYES:
		_px(e, RED)
	if glow > 0.7:
		for e in EYE_CORE:
			_px(e, WHITE)
	for e in _embers:
		_px(Vector2i(e[0].round()), WHITE if e[2] < 0.08 else RED)
	# blood drop: swells at the mouth, then falls
	if _drip_wait > 0.0 and _drip_wait < 0.5:
		_px(Vector2i(MOUTH), RED)
	elif _drip_y >= 0.0:
		var y := int(_drip_y)
		_px(Vector2i(int(MOUTH.x), y), RED)
		if _drip_v > 25.0:
			_px(Vector2i(int(MOUTH.x), y - 1), RED)
	# glints
	for g in GLINTS:
		var ph := fmod(t + g[2], g[1])
		if ph < 0.3:
			var p: Vector2i = g[0]
			_px(p, WHITE)
			if ph > 0.1 and ph < 0.2:
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					_px(p + d, WHITE)
