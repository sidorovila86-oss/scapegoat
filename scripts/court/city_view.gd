class_name CityView
extends Control
## The city under the table, by the author's plan refs/city_ref/00_city_plan.png:
## an uneven, angular wall of LONG straight stretches between towers (author:
## short stretches read as a round wall), filling the whole table; a square
## free ground in the middle is kept for the decree and the pile: an uneven
## precinct, as if a castle stood there (author: not a cut-out square, and
## don't draw the castle); crooked streets, gates. Every street is connected
## (author: no street may end in nowhere): a street running round just inside
## the wall picks up the lanes, and a lane that still ends loose is carried on
## to it. Streets are dirt with a texture, as in He Is Coming.
## Building rules (author): a building never stands on a street, and no building
## hides under a courtier's portrait or the game's UI. check_layout() lists
## every breach; it runs on every build and warns in the console.

signal building_hovered(b: Dictionary)   ## {} when nothing is under the mouse
signal house_clicked(i: int)
signal building_clicked(b: Dictionary)

const C := Vector2(480, 250)
const CORNERS := [Vector2(22, 250), Vector2(70, 118), Vector2(250, 46), Vector2(470, 38),
	Vector2(700, 50), Vector2(900, 108), Vector2(942, 240), Vector2(914, 402), Vector2(760, 480),
	Vector2(540, 506), Vector2(300, 494), Vector2(110, 430)]
## gates: the main one bottom left, small ones at both tips
const GATES := [Vector2(205, 462), Vector2(22, 250), Vector2(942, 240)]
## the free ground in the middle (decree, pile of played cards): an uneven
## precinct with a crooked street round it, as if a castle stood there
const HOLE := [Vector2(412, 170), Vector2(468, 156), Vector2(542, 164), Vector2(604, 158),
	Vector2(634, 198), Vector2(626, 262), Vector2(640, 304), Vector2(588, 332), Vector2(512, 324),
	Vector2(440, 336), Vector2(400, 300), Vector2(392, 232)]
## where the game's own UI lies over the table (no buildings there)
const UI_ZONES := [Rect2(0, 0, 960, 24), Rect2(425, 406, 380, 134), Rect2(838, 466, 122, 74),
	Rect2(280, 146, 400, 170), Rect2(424, 316, 112, 28)]   # the centre: decree strip, cards, story page; the turn button
## streets: [width, points]. Crooked on purpose (author: asymmetric, not round)
const ROADS := [
	# the crooked street round the precinct
	[6, [Vector2(412, 170), Vector2(468, 156), Vector2(542, 164), Vector2(604, 158), Vector2(634, 198),
		Vector2(626, 262), Vector2(640, 304), Vector2(588, 332), Vector2(512, 324), Vector2(440, 336),
		Vector2(400, 300), Vector2(392, 232), Vector2(412, 170)]],
	# from the main gate
	[9, [Vector2(205, 462), Vector2(262, 424), Vector2(344, 384), Vector2(378, 344), Vector2(413, 312)]],
	# across: from the tips to the square
	[7, [Vector2(22, 250), Vector2(92, 226), Vector2(196, 236), Vector2(300, 254), Vector2(398, 248)]],
	[7, [Vector2(942, 240), Vector2(876, 232), Vector2(800, 238), Vector2(704, 248), Vector2(626, 246)]],
	# lanes
	[5, [Vector2(512, 160), Vector2(506, 118), Vector2(470, 84), Vector2(464, 42)]],
	[5, [Vector2(398, 190), Vector2(330, 160), Vector2(290, 112), Vector2(250, 76)]],
	[5, [Vector2(626, 190), Vector2(668, 158), Vector2(676, 108), Vector2(720, 70)]],
	[5, [Vector2(626, 300), Vector2(690, 318), Vector2(782, 300), Vector2(860, 318), Vector2(914, 330)]],
	[5, [Vector2(196, 236), Vector2(150, 180), Vector2(96, 150)]],
	[5, [Vector2(300, 254), Vector2(250, 316), Vector2(160, 330), Vector2(70, 320)]],
	[5, [Vector2(800, 238), Vector2(820, 196), Vector2(870, 150)]],
	[5, [Vector2(512, 328), Vector2(512, 400), Vector2(560, 470), Vector2(640, 490)]],
	[5, [Vector2(690, 318), Vector2(700, 410), Vector2(780, 452)]],
]
## author: three kinds of ordinary house, mixed over the city
const HOUSE_TEXES := [preload("res://assets/city/house.png"),
	preload("res://assets/city/house_2.png"), preload("res://assets/city/house_3.png")]
const PERSON_TEX := preload("res://assets/city/person.png")
const D := preload("res://scripts/court/court_data.gd")
const DISTRICT_RADIUS := 85.0
const MASK_STEP := 1              ## road mask resolution, art px
const WALL_STREET := 16           ## the street along the wall, px inside it
const SNAP_REACH := 24.0          ## a street end this close to a street joins it exactly

const GROUND := Color("200c13")
const ROAD := Color("4e3226")
const WALL := Color("8a7e70")
const NEUTRAL := Color("515c4f")
const NEUTRAL_HI := Color("8a9480")
const TREE := Color("2c5a2c")
const TREE_HI := Color("3c7139")
const RIVER := Color("2c4a70")

var court: Court
var buyable := {}            ## building id -> true: pulse outline
var house_pick := {}         ## house index -> true: the player may take it now (pulses)
var house_area := 0.0        ## radius of the circle being placed (preview under the mouse)
var _pick_hover := -1
static var _house_cache: Array = []   ## house centres: the layout never changes
var _houses: Array[Vector2] = []
var _trees: Array[Vector2] = []
var _gates: Array[Vector2] = []
var _road_mask := PackedByteArray()   ## 1 = street, at MASK_STEP px
var _roads: Array = []               ## ROADS + the wall street + links, [width, PackedVector2Array]
var _road_tex: ImageTexture
var _out_roads: Array = []
var _textures := {}
const RUINED_TEX := preload("res://assets/city/b_fortress_ruined.png")
## Pixel wall with towers (pixel-art lesson session, author approved):
## art/claude_wall/draw_wall_any_angle.py, drawn white once, tinted like the city.
const TOWER_TEX := preload("res://assets/city/tower_big.png")
static var _wall_tex: ImageTexture = null
var _fort_fallen := false   ## the ruin is drawn only after the fall is shown
var _collapse := -1.0   ## author: the fortress falls when the Old soldier is used
var _dust: Array = []   ## [pos, vel, life]
var _hover := {}
var _t := 0.0
var _walkers: Array = []     ## [Folk]
var _folk_layer: Control
var _redraw_cd := 0.0        ## the static city redraws a few times a second
var _rng := RandomNumberGenerator.new()


func setup(c: Court) -> void:
	court = c
	size = Vector2(960, 540)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.seed = 7
	# people get their own layer: the static city redraws rarely (performance)
	_folk_layer = Control.new()
	_folk_layer.size = size
	_folk_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_folk_layer.draw.connect(_draw_folk)
	add_child(_folk_layer)
	for b in court.buildings:
		if not _textures.has(b["id"]):
			_textures[b["id"]] = load("res://assets/city/b_%s.png" % b["id"])
	_build()


func _build() -> void:
	_gates.clear()
	for g in GATES:
		_gates.append(g)
	_make_roads()
	_build_road_mask()
	_make_road_texture()
	_out_roads.clear()
	for m in _gates:
		var dir := (m - C).normalized()
		var pts := PackedVector2Array([m])
		var p := m
		for s in 12:
			p += dir * 40 + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-8, 8))
			pts.append(p)
		_out_roads.append(pts)
	# forests outside the wall
	_trees.clear()
	for f in 18:
		var center := Vector2.ZERO
		while true:
			center = Vector2(_rng.randf_range(10, 950), _rng.randf_range(24, 530))
			if not inside(center, -30):
				break
		var r := _rng.randf_range(20, 46)
		for k in int(r * 2.0):
			var a := _rng.randf() * TAU
			var rr := r * sqrt(_rng.randf())
			var p := (center + Vector2(cos(a), sin(a) * 0.7) * rr).floor()
			if not inside(p, -6) and p.y > 22:
				_trees.append(p)
	# houses inside: a staggered grid, skipping roads, the square and buildings
	_houses.clear()
	for gy in 30:
		for gx in 70:
			# author: the new 16 px houses must not overlap - a 16x16 sprite on an 18x16 staggered grid
			var p := Vector2(40 + gx * 18 + (9 if gy % 2 else 0), 70 + gy * 16)
			var cen := p + Vector2(8, 8)
			if not inside(cen, 12):
				continue
			if not _house_free(p) or _near_building(cen) or _under_portrait(cen):
				continue
			if _rng.randf() > 0.8:
				continue
			_houses.append(p)
	if _house_cache.is_empty():
		for h in _houses:
			_house_cache.append(h + Vector2(8, 8))
	if court.houses.is_empty():
		court.init_houses(_house_cache)
	_build_nav()
	for problem in check_layout():
		push_warning("City layout: " + problem)
	_walkers.clear()
	for i in _walker_target():
		_walkers.append(_new_walker(true))


## ROADS, plus the street along the wall, plus a link for every lane end that
## touches nothing (to the nearest point of the wall street). Every end that
## meets a street is snapped onto that street's middle line, so nothing pokes
## past a junction (author: stubs looked crooked) and nothing stops short of it.
func _make_roads() -> void:
	_roads.clear()
	for r in ROADS:
		_roads.append([r[0], PackedVector2Array(r[1])])
	var ring: PackedVector2Array = Geometry2D.offset_polygon(PackedVector2Array(CORNERS), -WALL_STREET, Geometry2D.JOIN_MITER)[0]
	ring.append(ring[0])
	_roads.append([5, ring])
	var n := _roads.size() - 1
	for i in n:
		var pts: PackedVector2Array = _roads[i][1]
		if pts[0] == pts[pts.size() - 1]:
			continue   # a closed loop has no ends
		for end in [0, pts.size() - 1]:
			var e: Vector2 = pts[end]
			var at_gate := false
			for g in GATES:
				if e.distance_to(g) < 6.0:
					at_gate = true
			if at_gate:
				continue
			var snap := _snap_point(i, e)
			if snap.x > -1.0:
				pts[end] = snap
				continue
			var q := _closest_on(ring, e)
			if end == 0:
				pts.insert(0, q)
			else:
				pts.append(q)
		_roads[i][1] = pts


## The nearest point on another street within reach of e, or (-9, -9).
func _snap_point(i: int, e: Vector2) -> Vector2:
	var best := Vector2(-9, -9)
	var best_d := SNAP_REACH
	for j in _roads.size():
		if j == i:
			continue
		var q := _closest_on(_roads[j][1], e)
		if q.distance_to(e) < best_d:
			best_d = q.distance_to(e)
			best = q
	return best


## A street end is fine at a gate, or where it meets another street.
func _road_end_ok(i: int, e: Vector2) -> bool:
	for g in GATES:
		if e.distance_to(g) < 6.0:
			return true
	if Geometry2D.is_point_in_polygon(e, PackedVector2Array(HOLE)) or _closest_on(PackedVector2Array(HOLE), e).distance_to(e) < 4.0:
		return true
	for j in _roads.size():
		if j == i:
			continue
		var other: PackedVector2Array = _roads[j][1]
		if _closest_on(other, e).distance_to(e) <= (_roads[i][0] + _roads[j][0]) / 2.0:
			return true
	return false


func _closest_on(line: PackedVector2Array, p: Vector2) -> Vector2:
	var best := line[0]
	for k in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])
		if q.distance_to(p) < best.distance_to(p):
			best = q
	return best


## Dirt, as in He Is Coming (author: real earth, not a flat line, lumps big
## enough to read at this scale, not perfectly even): browns in 2px lumps,
## clods and stones, a dark rim where the street meets the ground.
func _make_road_texture() -> void:
	var img := Image.create(960, 540, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.07
	var rim := Color("341d16")
	var dark := Color("452b20")
	var mid := Color("573828")
	var light := Color("6a4632")
	var stone := Color("80583f")
	for y in 540:
		for x in 960:
			if _road_mask[y * 960 + x] == 0:
				continue
			var edge := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= 960 or q.y >= 540 or _road_mask[q.y * 960 + q.x] == 0:
					edge = true
					break
			var c := mid
			if edge:
				c = rim
			else:
				var bx := x / 2
				var by := y / 2
				var v := noise.get_noise_2d(bx, by) + (_hash(bx, by) - 512) / 2600.0
				if v < -0.22:
					c = dark
				elif v > 0.24:
					c = light
				var h := _hash(bx / 2 + 7, by)   # 4x2 lumps
				if h < 20:
					c = stone
				elif h < 48:
					c = dark
			img.set_pixel(x, y, c)
	_road_tex = ImageTexture.create_from_image(img)


func _hash(x: int, y: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663)
	return (h ^ (h >> 13)) & 1023


func _build_road_mask() -> void:
	var w := 960 / MASK_STEP
	var h := 540 / MASK_STEP
	_road_mask.resize(w * h)
	_road_mask.fill(0)
	var edge := FastNoiseLite.new()
	edge.seed = 11
	edge.frequency = 0.12
	for r in _roads:
		var half: float = r[0] / 2.0 + 0.5
		var pts: Array = r[1]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * half
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * half
			for my in range(int(lo.y / MASK_STEP), int(hi.y / MASK_STEP) + 1):
				for mx in range(int(lo.x / MASK_STEP), int(hi.x / MASK_STEP) + 1):
					if mx < 0 or my < 0 or mx >= w or my >= h:
						continue
					var c := Vector2(mx, my) * MASK_STEP + Vector2.ONE * (MASK_STEP / 2.0)
					var d := c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b))
					# the edge wanders by a pixel or so; 2x2 clods stick out of it
					var lim := half + edge.get_noise_2d(mx, my) * 1.4
					if d <= lim or (d <= lim + 2.0 and _hash(mx / 2, my / 2) < 90):
						_road_mask[my * w + mx] = 1


func inside(p: Vector2, margin := 0.0) -> bool:
	if not Geometry2D.is_point_in_polygon(p, PackedVector2Array(CORNERS)):
		return false
	for i in CORNERS.size():
		var q := Geometry2D.get_closest_point_to_segment(p, CORNERS[i], CORNERS[(i + 1) % CORNERS.size()])
		if p.distance_to(q) < margin:
			return false
	return true


func _on_road(p: Vector2) -> bool:
	if Geometry2D.is_point_in_polygon(p, PackedVector2Array(HOLE)):   # the precinct in the middle
		return true
	var mx := int(p.x / MASK_STEP)
	var my := int(p.y / MASK_STEP)
	if mx < 0 or my < 0 or mx >= 960 / MASK_STEP or my >= 540 / MASK_STEP:
		return false
	return _road_mask[my * (960 / MASK_STEP) + mx] == 1


## Every breach of the building rules: on a street, under a portrait or the UI,
## outside the wall, on the square. Empty = all good.
func check_layout() -> Array[String]:
	var out: Array[String] = []
	var seats: Array[Rect2] = []
	for c in court.courtiers:
		seats.append(Rect2(c.seat - Vector2(34, 42), Vector2(68, 112)).grow(3))
	for b in court.buildings:
		var r := building_rect(b)
		var bad := []
		for y in range(int(r.position.y), int(r.end.y), 2):
			for x in range(int(r.position.x), int(r.end.x), 2):
				if _road_mask_at(Vector2(x, y)):
					bad.append("street")
					break
			if not bad.is_empty():
				break
		for sr in seats:
			if sr.intersects(r):
				bad.append("portrait")
		for z in UI_ZONES:
			if z.intersects(r):
				bad.append("UI")
		var rp := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		if not Geometry2D.intersect_polygons(rp, PackedVector2Array(HOLE)).is_empty():
			bad.append("centre")
		for corner in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
			if not inside(corner, 6):
				bad.append("wall")
				break
		if not bad.is_empty():
			out.append("%s at %s: %s" % [b["id"], b["pos"], ", ".join(bad)])
	for i in _roads.size():
		var pts: PackedVector2Array = _roads[i][1]
		if pts[0] == pts[pts.size() - 1]:
			continue   # a closed loop
		for e in [pts[0], pts[pts.size() - 1]]:
			if not _road_end_ok(i, e):
				out.append("street %d ends in nowhere at %s" % [i, e])
	return out


## A house (16x16 sprite at p) touches no street and not the centre: 9 samples
## over its footprint, a pixel of margin.
func _house_free(p: Vector2) -> bool:
	for dy in [1, 8, 15]:
		for dx in [1, 8, 15]:
			if _on_road(p + Vector2(dx, dy)):
				return false
	return true


func _road_mask_at(p: Vector2) -> bool:
	var mx := int(p.x / MASK_STEP)
	var my := int(p.y / MASK_STEP)
	if mx < 0 or my < 0 or mx >= 960 / MASK_STEP or my >= 540 / MASK_STEP:
		return false
	return _road_mask[my * (960 / MASK_STEP) + mx] == 1


## Author: influence must be visible - no houses hidden under the portraits.
func _under_portrait(p: Vector2) -> bool:
	var seats: Array = Court.SEATS.duplicate()
	seats.append(Court.PLAYER_SEAT)
	for st in seats:
		if Rect2(st - Vector2(40, 48), Vector2(80, 122)).has_point(p):
			return true
	return false


func _near_building(p: Vector2) -> bool:
	for b in court.buildings:
		var bp: Vector2 = b["pos"]
		if Rect2(bp.x - 20, bp.y - 40, 40, 46).has_point(p):
			return true
	return false


func building_rect(b: Dictionary) -> Rect2:
	var tex: Texture2D = _textures[b["id"]]
	var bp: Vector2 = b["pos"]
	return Rect2((bp.x - tex.get_width() / 2.0), bp.y - tex.get_height(), tex.get_width(), tex.get_height()).grow(2)


func owner_color(id: String) -> Color:
	if id == "":
		return NEUTRAL_HI
	return court.get_c(id).color


## Which of the three houses stands here: fixed by the spot (no flicker), mixed.
func _house_tex(i: int) -> Texture2D:
	var h := _houses[i]
	return HOUSE_TEXES[_hash(int(h.x), int(h.y)) % HOUSE_TEXES.size()]


## Author: a house has the colour of whoever holds influence over it.
func _house_color(i: int) -> Color:
	if i >= court.houses.size() or court.houses[i]["owner"] == "":
		return NEUTRAL
	return owner_color(court.houses[i]["owner"])


## House centres for a court without a city on screen (the balance sim).
static func house_points(c: Court) -> Array:
	if _house_cache.is_empty():
		var v := CityView.new()
		v.setup(c)
		v.free()
	return _house_cache


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm and not house_pick.is_empty():
		var hv := -1
		for i in house_pick:
			if Rect2(_houses[i], Vector2(16, 16)).has_point(mm.position):
				hv = i
		_pick_hover = hv
	if mm:
		var found := {}
		for b in court.buildings:
			if building_rect(b).has_point(mm.position):
				found = b
		if found != _hover:
			_hover = found
			queue_redraw()
			building_hovered.emit(found)
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not house_pick.is_empty():
		for i in house_pick:
			if Rect2(_houses[i], Vector2(16, 16)).has_point(mb.position):
				house_clicked.emit(i)
				return
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _hover.is_empty():
		building_clicked.emit(_hover)


# ------------------------------------------------------------ townsfolk ---
# Author: people should live in the city, not just wander: leave home, go to
# church, the tavern, the market, come back and disappear indoors; now and then
# something happens in town and a crowd gathers; at night most stay home, some
# sit late in the tavern, in the morning everyone goes out again (the day/night
# is only in their routine, nothing is drawn). Must stay cheap (author):
# - a person only ever walks home -> place -> the same way back;
# - every home->place path is found once (A* on a grid, roads cheaper) and
#   cached; at most PATHS_PER_FRAME new searches per frame, others wait at home;
# - the grid does not depend on the layout, so it survives the author's redraw.
# Numbers are a draft (Claude). Cost check: tools/folk_perf.gd.

const WALKERS_PER_POP := 15      ## people per point of Contentment (+ BASE_FOLK); Population is gone (author)
const BASE_FOLK := 20
const CELL := 4                  ## path grid cell, art px
const PATHS_PER_FRAME := 2
const SQUARE_SPOTS := 10         ## fixed spots on the square, so paths can be cached
const AT_HOME := Vector2(4, 14)  ## seconds indoors at home (day)
const AT_PLACE := Vector2(5, 15) ## seconds inside a building
const DAY_LEN := 150.0           ## seconds of one town day (morning..night)
## where people like to go: building id (or "square") -> weight
const VISITS := {"church": 4, "cathedral": 4, "tavern": 5, "market": 5, "square": 4, "arena": 2,
	"smithy": 2, "windmill": 2, "townhall": 2, "palace": 1, "fortress": 1, "bighouse": 1}
## town events: where the crowd gathers and for how long (no effect on the game)
const EVENTS := [
	{"name": "service", "to": ["church", "cathedral"], "time": 30.0},
	{"name": "market day", "to": ["market"], "time": 35.0},
	{"name": "tavern night", "to": ["tavern"], "time": 30.0},
	{"name": "tournament", "to": ["arena"], "time": 30.0},
	{"name": "herald", "to": ["square"], "time": 25.0},
]
const EVENT_EVERY := Vector2(25, 50)   ## seconds between town events (daytime only)

## Author: at low contentment the townsfolk gather in angry crowds, some with
## torches, some with pitchforks, and march round the table: a hint without words.
## The lower contentment, the more often and the bigger the crowd. Pure look.
const MOB_COLOR := Color("c8a890")
const MOB_SPEED := Vector2(7.0, 9.0)   ## px/s: a walk, like the townsfolk (author: no running)
const MOB_GAP := 6.0                   ## px between ranks along the street
var _mobs: Array = []            ## {d, speed, life, left, people: [[offset, kind, phase]]}
var _mob_cd := 6.0
var _ring := PackedVector2Array()  ## the street loop round the middle (built once, on the roads)
var _ring_cum := PackedFloat32Array()


## The loop the crowd walks: the square spots round the middle, joined by
## road paths (author: only along the streets, not through houses).
func _make_ring() -> void:
	_ring = PackedVector2Array()
	_ring_cum = PackedFloat32Array()
	# waypoints on a wide ring round the table (clear of the decree and cards),
	# each moved onto the nearest street
	var spots: Array = []
	for k in 12:
		var ang := TAU * k / 12.0
		var want := Vector2(480, 268) + Vector2(cos(ang) * 290.0, sin(ang) * 170.0)
		var best := Vector2.INF
		for r in range(0, 48, 4):
			for t in 16:
				var q := want + Vector2.from_angle(TAU * t / 16.0) * r
				var cl := _cell(q)
				if _on_road(q) and not _astar.is_point_solid(cl) and (best == Vector2.INF or q.distance_to(want) < best.distance_to(want)):
					best = q
			if best != Vector2.INF:
				break
		if best != Vector2.INF:
			spots.append(best)
	if spots.size() < 3:
		return
	# for this search only, the inner streets are closed: the crowd goes round, not across
	var closed: Array[Vector2i] = []
	for y in 540 / CELL:
		for x in 960 / CELL:
			var c := Vector2(x * CELL + CELL / 2.0, y * CELL + CELL / 2.0)
			var e := (c - Vector2(480, 268)) / Vector2(235.0, 128.0)
			if e.length() < 1.0 and not _astar.is_point_solid(Vector2i(x, y)):
				_astar.set_point_solid(Vector2i(x, y))
				closed.append(Vector2i(x, y))
	for k in spots.size():
		var a: Vector2 = spots[k]
		var b: Vector2 = spots[(k + 1) % spots.size()]
		var seg := _astar.get_point_path(_cell(a), _cell(b))
		for q in seg:
			var pt := q + Vector2(CELL / 2.0, CELL / 2.0)
			if _ring.is_empty() or _ring[_ring.size() - 1].distance_to(pt) > 0.5:
				_ring.append(pt)
	for cl in closed:
		_astar.set_point_solid(cl, false)
	if _ring.size() < 3:
		_ring = PackedVector2Array()
		return
	var total := 0.0
	_ring_cum.append(0.0)
	for k in range(1, _ring.size() + 1):
		total += _ring[k - 1].distance_to(_ring[k % _ring.size()])
		_ring_cum.append(total)


## Point and walking direction at distance d along the loop.
func _ring_at(d: float) -> Array:
	var total: float = _ring_cum[_ring_cum.size() - 1]
	d = fposmod(d, total)
	var k := _ring_cum.bsearch(d) - 1
	k = clampi(k, 0, _ring.size() - 1)
	var a := _ring[k]
	var b := _ring[(k + 1) % _ring.size()]
	var seg: float = _ring_cum[k + 1] - _ring_cum[k]
	var t := (d - _ring_cum[k]) / maxf(seg, 0.001)
	return [a.lerp(b, t), (b - a).normalized()]


func _update_mobs(delta: float) -> void:
	for k in range(_mobs.size() - 1, -1, -1):
		var m: Dictionary = _mobs[k]
		m["d"] += m["speed"] * delta
		m["left"] -= delta
		if m["left"] <= 0.0:
			_mobs.remove_at(k)
	if court == null or court.mood > D.MOB_MOOD:
		return
	var anger := float(D.MOB_MOOD - court.mood + 1)   # 1 .. 7
	_mob_cd -= delta * anger
	if _mob_cd > 0.0 or _mobs.size() >= 3:
		return
	if _ring.is_empty():
		_make_ring()
		if _ring.is_empty():
			return
	_mob_cd = _rng.randf_range(14.0, 24.0)
	var n := 6 + roundi(anger * 2.2) + _rng.randi_range(0, 3)
	var people := []
	for i in n:
		var kind := 0                     # 0 fist, 1 torch, 2 pitchfork
		var r := _rng.randf()
		if r < 0.4:
			kind = 1
		elif r < 0.7:
			kind = 2
		# a column on the street, two abreast, a little ragged
		people.append([Vector2((i / 2) * MOB_GAP + _rng.randf_range(-1.5, 1.5), (i % 2) * 4.0 - 2.0 + _rng.randf_range(-1.0, 1.0)), kind, _rng.randf() * TAU])
	var life := _rng.randf_range(30.0, 45.0)
	var total: float = _ring_cum[_ring_cum.size() - 1]
	_mobs.append({"d": _rng.randf() * total, "speed": _rng.randf_range(MOB_SPEED.x, MOB_SPEED.y) * (1 if _rng.randf() < 0.5 else -1),
		"life": life, "left": life, "people": people})


func _draw_mobs() -> void:
	var ci := _folk_layer
	for m: Dictionary in _mobs:
		var age: float = m["life"] - m["left"]
		var fade := clampf(minf(age, m["left"]) / 2.0, 0.0, 1.0)
		var back := -signf(m["speed"])
		for p in m["people"]:
			var off: Vector2 = p[0]
			var kind: int = p[1]
			var ph: float = p[2]
			var at: Array = _ring_at(float(m["d"]) + back * off.x)
			var dir: Vector2 = at[1]
			var side := Vector2(-dir.y, dir.x)
			# a walking bob, not a run
			var pos: Vector2 = ((at[0] as Vector2) + side * off.y + Vector2(0, -absf(sin(_t * 5.0 + ph)))).floor()
			ci.draw_texture(PERSON_TEX, pos - Vector2(2, 3), Color(MOB_COLOR, fade))
			var hand := pos + Vector2(2, -3)
			if kind == 1:
				# torch: a stick and a flickering flame with a soft glow
				ci.draw_rect(Rect2(hand, Vector2(1, 4)), Color(Color("6a4028"), fade))
				var fl := 0.5 + 0.5 * sin(_t * 17.0 + ph * 3.0)
				ci.draw_rect(Rect2(hand + Vector2(-3, -4), Vector2(7, 6)), Color(1.0, 0.55, 0.15, 0.12 * fade))
				ci.draw_rect(Rect2(hand + Vector2(-1, -2), Vector2(3, 3)), Color(1.0, 0.45, 0.1, 0.8 * fade))
				ci.draw_rect(Rect2(hand + Vector2(0, -3 + roundi(fl)), Vector2(1, 2)), Color(1.0, 0.9, 0.4, fade))
			elif kind == 2:
				# pitchfork: a shaft and three prongs
				ci.draw_rect(Rect2(hand + Vector2(0, -3), Vector2(1, 7)), Color(Color("7a5a38"), fade))
				ci.draw_rect(Rect2(hand + Vector2(-1, -4), Vector2(3, 1)), Color(Color("9a9a9a"), fade))
				for x in [-1, 0, 1]:
					ci.draw_rect(Rect2(hand + Vector2(x, -6), Vector2(1, 2)), Color(Color("b8b8b8"), fade))
			else:
				# a raised fist, shaken now and then
				ci.draw_rect(Rect2(hand + Vector2(0, -1 - roundi(absf(sin(_t * 3.0 + ph)))), Vector2(1, 2)), Color(MOB_COLOR, fade))


## One townsperson. A class, not a Dictionary: typed fields keep the update cheap.
class Folk:
	var home := Vector2.ZERO
	var pos := Vector2.ZERO
	var state := 0               ## IN / WALK / LOITER
	var out := false             ## false: at or going home, true: at or going to a place
	var place := ""
	var wake := 0.0              ## IN / LOITER: town time when they move next
	var path := PackedVector2Array()
	var i := 0
	var back := false
	var speed := 10.0
	var spot := Vector2.ZERO

const IN := 0
const WALK := 1
const LOITER := 2

var _astar := AStarGrid2D.new()
var _places := {}                ## place id -> Array[Vector2] (door, or square spots)
var _path_cache := {}            ## "hx,hy,place,spot" -> PackedVector2Array home->place
var _paths_left := 0
var _path_stats := {"searched": 0, "cached": 0, "waited": 0}
var _event := {}                 ## {name, to: [ids], left: seconds}
var _event_cd := 15.0
var _phase := ""


func _build_nav() -> void:
	_astar.region = Rect2i(0, 0, 960 / CELL, 540 / CELL)
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	var poly := PackedVector2Array(CORNERS)
	# author: nobody walks over the middle where the decree and the cards lie
	var keep_out: PackedVector2Array = Geometry2D.offset_polygon(PackedVector2Array(HOLE), -5.0)[0]
	for y in 540 / CELL:
		for x in 960 / CELL:
			var c := Vector2(x * CELL + CELL / 2.0, y * CELL + CELL / 2.0)
			if not Geometry2D.is_point_in_polygon(c, poly) or not inside(c, 6) \
					or Geometry2D.is_point_in_polygon(c, keep_out):
				_astar.set_point_solid(Vector2i(x, y))
			elif not _on_road(c):
				_astar.set_point_weight_scale(Vector2i(x, y), 4.0)
	_places.clear()
	# "the square" = spots on the street round the middle, not in it
	var sq: Array[Vector2] = []
	var rim := PackedVector2Array(HOLE)
	for k in SQUARE_SPOTS:
		var i := k * HOLE.size() / SQUARE_SPOTS
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % rim.size()]
		sq.append(a.lerp(b, _rng.randf_range(0.2, 0.8)))
	_places["square"] = sq
	for b in court.buildings:
		var r := building_rect(b)
		_places[b["id"]] = [Vector2(r.get_center().x, r.end.y + 2)]
	_path_cache.clear()
	_ring = PackedVector2Array()   # the crowd's loop is rebuilt on the new streets


func _walker_target() -> int:
	return BASE_FOLK + clampi(court.mood, 0, D.METER_MAX) * WALKERS_PER_POP


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, 960 / CELL - 1), clampi(int(p.y / CELL), 0, 540 / CELL - 1))


## Time of day from the town clock: "morning", "day", "evening", "night".
func _day_phase() -> String:
	var f := fmod(_t, DAY_LEN) / DAY_LEN
	if f < 0.12:
		return "morning"
	if f < 0.6:
		return "day"
	if f < 0.75:
		return "evening"
	return "night"


func _pick_place(phase: String) -> String:
	if phase == "night":
		return "tavern" if _places.has("tavern") else ""
	if not _event.is_empty() and _rng.randf() < 0.6:
		var to: Array = (_event["to"] as Array).filter(func(id): return _places.has(id))
		if not to.is_empty():
			return to[_rng.randi_range(0, to.size() - 1)]
	var total := 0.0
	var weights := {}
	for id in VISITS:
		if _places.has(id):
			var wgt: float = VISITS[id]
			if phase == "evening":
				wgt *= 5.0 if id == "tavern" else (1.0 if id == "square" else 0.3)
			weights[id] = wgt
			total += wgt
	var roll := _rng.randf() * total
	for id in weights:
		roll -= weights[id]
		if roll <= 0.0:
			return id
	return "square"


## Chance that someone at home goes out when they are done resting.
func _out_chance(phase: String) -> float:
	match phase:
		"morning":
			return 0.95
		"day":
			return 0.7
		"evening":
			return 0.2
	return 0.04


func _home_time(phase: String) -> float:
	if phase == "night":
		return _rng.randf_range(10.0, 30.0)
	return _rng.randf_range(AT_HOME.x, AT_HOME.y)


## A person lives in one house. States: IN (indoors, hidden), WALK, LOITER
## (standing in a crowd or on the square, visible).
func _new_walker(anywhere: bool) -> Folk:
	var f := Folk.new()
	f.home = C
	if not _houses.is_empty():
		f.home = _houses[_rng.randi_range(0, _houses.size() - 1)] + Vector2(8, 15)
	f.pos = f.home
	f.wake = _t + (_rng.randf_range(0.0, AT_HOME.y) if anywhere else _rng.randf_range(0.5, 3.0))
	f.speed = _rng.randf_range(9.0, 15.0)
	return f


func _home_path(home: Vector2, place: String, spot: int) -> PackedVector2Array:
	var hc := _cell(home)
	var key := "%d,%d,%s,%d" % [hc.x, hc.y, place, spot]
	if _path_cache.has(key):
		_path_stats["cached"] += 1
		return _path_cache[key]
	if _paths_left <= 0:
		_path_stats["waited"] += 1
		return PackedVector2Array()
	_paths_left -= 1
	_path_stats["searched"] += 1
	var to: Vector2 = _places[place][spot]
	var path := _astar.get_point_path(hc, _cell(to))
	for k in path.size():
		path[k] += Vector2(CELL / 2.0, CELL / 2.0)
	path.append(to)
	_path_cache[key] = path
	return path


func _go_out(w: Folk, phase: String) -> void:
	var place := _pick_place(phase)
	if place == "":
		w.wake = _t + _home_time(phase)
		return
	var spot := _rng.randi_range(0, (_places[place] as Array).size() - 1)
	var path := _home_path(w.home, place, spot)
	if path.size() < 2:
		w.wake = _t + _rng.randf_range(0.2, 1.0)   # no path this frame: try again soon
		return
	w.place = place
	w.out = true
	w.path = path
	w.i = 0
	w.back = false
	w.state = WALK


func _go_home(w: Folk) -> void:
	w.out = false
	w.back = true
	w.i = w.path.size() - 1
	w.state = WALK


func _in_event(place: String) -> bool:
	return not _event.is_empty() and (_event["to"] as Array).has(place)


func _arrive(w: Folk) -> void:
	var phase := _day_phase()
	if not w.out:
		w.state = IN
		w.pos = w.home
		w.wake = _t + _home_time(phase)
		return
	if _in_event(w.place) or w.place == "square":
		w.state = LOITER
		w.spot = w.pos
		w.wake = _t + _rng.randf_range(6.0, 14.0)
		var a := _rng.randf() * TAU
		w.pos += Vector2(cos(a) * 16.0, sin(a) * 9.0) * sqrt(_rng.randf())
	else:
		w.state = IN
		var stay := _rng.randf_range(AT_PLACE.x, AT_PLACE.y)
		if w.place == "tavern" and (phase == "evening" or phase == "night"):
			stay *= _rng.randf_range(2.0, 5.0)   # some leave early, some very late
		w.wake = _t + stay


func _step_walker(w: Folk, delta: float, phase: String) -> void:
	if w.state == WALK:
		var step := -1 if w.back else 1
		var left := w.speed * delta
		var n := w.path.size()
		while left > 0.0 and w.i >= 0 and w.i < n:
			var to := w.path[w.i] - w.pos
			var d := to.length()
			if d <= left:
				w.pos = w.path[w.i]
				left -= d
				w.i += step
			else:
				w.pos += to * (left / d)
				left = 0.0
		if w.i < 0 or w.i >= n:
			_arrive(w)
	elif w.wake <= _t:
		if w.state == LOITER:
			if _in_event(w.place) and phase == "day":
				# keep standing in the crowd, shuffle a little
				w.wake = _t + _rng.randf_range(2.0, 5.0)
				var a := _rng.randf() * TAU
				w.pos = w.spot + Vector2(cos(a) * 16.0, sin(a) * 9.0) * sqrt(_rng.randf())
			else:
				_go_home(w)
		elif w.out:
			_go_home(w)
		elif _rng.randf() < _out_chance(phase):
			_go_out(w, phase)
		else:
			w.wake = _t + _home_time(phase)


func _update_day(phase: String) -> void:
	if phase == _phase:
		return
	_phase = phase
	match phase:
		"morning":
			# everyone wakes up at their own time
			for w: Folk in _walkers:
				if w.state == IN and not w.out:
					w.wake = _t + _rng.randf_range(0.0, DAY_LEN * 0.15)
		"evening":
			_event = {}


func _update_event(delta: float, phase: String) -> void:
	if not _event.is_empty():
		_event["left"] -= delta
		if _event["left"] <= 0.0:
			_event = {}
			_event_cd = _rng.randf_range(EVENT_EVERY.x, EVENT_EVERY.y)
		return
	if phase != "day":
		return
	_event_cd -= delta
	if _event_cd > 0.0:
		return
	var e: Dictionary = EVENTS[_rng.randi_range(0, EVENTS.size() - 1)]
	if (e["to"] as Array).filter(func(id): return _places.has(id)).is_empty():
		_event_cd = 5.0
		return
	_event = {"name": e["name"], "to": e["to"], "left": e["time"]}
	for w: Folk in _walkers:
		if w.state == IN and not w.out and _rng.randf() < 0.5:
			w.wake = minf(w.wake, _t + _rng.randf_range(0.0, 4.0))


func _process(delta: float) -> void:
	_t += delta
	_paths_left = PATHS_PER_FRAME
	var phase := _day_phase()
	_update_day(phase)
	_update_event(delta, phase)
	# the crowd follows Contentment: one person moves in or out at a time
	var want := _walker_target()
	if _walkers.size() < want and _rng.randf() < delta * 6.0:
		_walkers.append(_new_walker(false))
	elif _walkers.size() > want and _rng.randf() < delta * 6.0:
		for k in _walkers.size():
			var f: Folk = _walkers[k]
			if f.state == IN and not f.out:
				_walkers.remove_at(k)
				break
	for w: Folk in _walkers:
		_step_walker(w, delta, phase)
	_update_mobs(delta)
	_update_collapse(delta)
	_folk_layer.queue_redraw()
	# the city itself: every frame only while something pulses, else 4 times a second
	_redraw_cd -= delta
	if not buyable.is_empty() or not house_pick.is_empty() or _redraw_cd <= 0.0 or _collapse >= 0.0:
		_redraw_cd = 0.25
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), PixelUI.BG)
	# river at the bottom right
	var river := PackedVector2Array([Vector2(660, 548), Vector2(735, 501), Vector2(825, 488), Vector2(892, 458), Vector2(968, 428)])
	draw_polyline(river, RIVER, 6)
	for r in _out_roads:
		draw_polyline(r, Color("3a2218"), 3)
	for t in _trees:
		var c := TREE if int(t.x + t.y) % 3 else TREE_HI
		draw_rect(Rect2(t.x + 1, t.y, 1, 1), c)
		draw_rect(Rect2(t.x, t.y + 1, 3, 1), c)
		draw_rect(Rect2(t.x - 1, t.y + 2, 5, 1), c)
	# inside the wall
	draw_colored_polygon(PackedVector2Array(CORNERS), GROUND)
	draw_texture(_road_tex, Vector2.ZERO)
	for i in _houses.size():
		var h := _houses[i]
		var hc := _house_color(i)
		if house_pick.has(i):
			# author: no square - the house itself blinks into your colour
			var k := 0.5 + 0.5 * sin(_t * 6.0)
			hc = hc.lerp(court.player.color.lightened(0.2), k)
		draw_texture(_house_tex(i), h, hc)
	# the circle under the mouse: what you would take (author)
	if not house_pick.is_empty() and house_pick.has(_pick_hover):
		var got := court.area_houses(court.player, _pick_hover, house_area)
		for j in got:
			draw_texture(_house_tex(j), _houses[j], court.player.color.lightened(0.35))
		var cen := _houses[_pick_hover] + Vector2(8, 8)
		draw_arc(cen, house_area, 0, TAU, 40, Color(court.player.color, 0.9), 1.0)
		draw_arc(cen, house_area / D.AREA_FOREIGN, 0, TAU, 32, Color(court.player.color, 0.5), 1.0)
	# buildings
	for b in court.buildings:
		var tex: Texture2D = _textures[b["id"]]
		var r := building_rect(b)
		var col := owner_color(b["owner"])
		var shake := Vector2.ZERO
		if b["id"] == "fortress" and b["used"]:
			if _fort_fallen:
				tex = RUINED_TEX
			elif _collapse >= 0.0:
				shake = Vector2(randf_range(-2, 2), randf_range(-1, 1))   # still standing, trembling
		if buyable.has(b["id"]):
			var a := 0.5 + 0.5 * sin(_t * 6.0)
			PixelUI.frame(self, Rect2i(r.grow(2)), Color(PixelUI.GOLD, a))
		if b == _hover:
			PixelUI.frame(self, Rect2i(r.grow(1)), PixelUI.INK)
		draw_texture(tex, r.position + Vector2(2, 2) + shake, col)
	for p in _dust:
		draw_rect(Rect2((p[0] as Vector2).floor(), Vector2(2, 2)), Color("8a7e70", clampf(p[2], 0.0, 1.0)))
	# wall + towers at the gates
	if _wall_tex == null:
		_wall_tex = ImageTexture.create_from_image(_make_wall_image())
	draw_texture(_wall_tex, Vector2.ZERO, WALL)
	var towers: Array = CORNERS.duplicate()
	towers.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for c in towers:
		draw_texture(TOWER_TEX, Vector2(c.x - 7, c.y - TOWER_TEX.get_height() + 3), WALL)


func _draw_folk() -> void:
	var folk_col := Color("b0a890")
	for w: Folk in _walkers:
		if w.state != IN:
			_folk_layer.draw_texture(PERSON_TEX, (w.pos - Vector2(2, 3)).floor(), folk_col)
	_draw_mobs()


func _ellipse(center: Vector2, radius: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, col)


## Old soldier used: the fortress trembles, then falls into ruins in a cloud of dust.
func collapse_fortress() -> void:
	_collapse = 0.0


func _update_collapse(delta: float) -> void:
	if _collapse < 0.0:
		return
	var was := _collapse
	_collapse += delta
	if was < 0.6 and _collapse >= 0.6:
		_fort_fallen = true
		for b in court.buildings:
			if b["id"] == "fortress":
				var r := building_rect(b)
				for i in 26:
					var p := Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y + r.size.y * 0.3, r.end.y))
					_dust.append([p, Vector2(randf_range(-18, 18), randf_range(-22, -4)), randf_range(0.6, 1.2)])
		var sfx := get_node_or_null("/root/Sfx")
		if sfx:
			sfx.play("card_burn")
	for p in _dust:
		p[0] += p[1] * delta
		p[1] *= 0.92
		p[2] -= delta
	_dust = _dust.filter(func(p: Array) -> bool: return p[2] > 0.0)
	if _collapse > 2.0 and _dust.is_empty():
		_collapse = -1.0



## The wall at any angle (rule from draw_wall_any_angle.py). White + grey,
## tinted by draw_texture. Shallow runs: crenels, top, a face with loopholes;
## steep runs: the wall seen from the side.
static func _make_wall_image() -> Image:
	var img := Image.create(960, 540, false, Image.FORMAT_RGBA8)
	var w := Color.WHITE
	var g := Color("999999")
	var put := func(x: int, y: int, c: Color) -> void:
		if x >= 0 and y >= 0 and x < 960 and y < 540:
			img.set_pixel(x, y, c)
	for i in CORNERS.size():
		var a: Vector2 = CORNERS[i]
		var b: Vector2 = CORNERS[(i + 1) % CORNERS.size()]
		if absf(b.x - a.x) >= absf(b.y - a.y):
			if b.x < a.x:
				var t := a; a = b; b = t
			var k := (b.y - a.y) / (b.x - a.x)
			var face := w if k > -0.15 else g
			var n := 0
			for x in range(int(a.x), int(b.x) + 1):
				var y := roundi(a.y + k * (x - a.x)) - 6
				if n % 4 < 2:
					put.call(x, y, w)
				put.call(x, y + 1, w)
				put.call(x, y + 2, w)
				put.call(x, y + 3, g)
				for d in [4, 5, 6]:
					if n % 12 == 5 and d < 6:
						put.call(x, y + d, Color(0, 0, 0, 0))   # loophole
					else:
						put.call(x, y + d, face)
				n += 1
		else:
			if b.y < a.y:
				var t := a; a = b; b = t
			var k := (b.x - a.x) / (b.y - a.y)
			var n := 0
			for y in range(int(a.y), int(b.y) + 1):
				var x := roundi(a.x + k * (y - a.y)) - 3
				var row := ".WGGGWG" if n % 4 < 2 else "..GGG.G"
				for j in row.length():
					if row[j] != ".":
						put.call(x + j, y - 6, w if row[j] == "W" else g)
				if absf(k) > 0.25:   # a little of the front face shows when the wall leans
					if k < 0:
						put.call(x, y - 5, w)
					else:
						put.call(x + 6, y - 5, g)
				n += 1
	return img
