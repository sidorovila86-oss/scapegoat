class_name City
extends Control
## The city on the right: a scoreboard of influence, not a place to manage.
## Houses are white sprites tinted in the owner's colour; little people walk
## the roads. Districts are fixed for now (who gains houses is not designed yet).

const TILE := 16
const TW := 20
const TH := 12
const HOUSE_TEX := preload("res://assets/city/house.png")
const PERSON_TEX := preload("res://assets/city/person.png")
const WALKERS := 28
const FLASH_TIME := 0.5

## District centres (tile coords). Owners: official ids or "king".
const DISTRICTS := {
	"king": Vector2i(10, 0),
	"marshal": Vector2i(1, 10),
	"bishop": Vector2i(6, 5),
	"treasurer": Vector2i(12, 7),
	"favourite": Vector2i(17, 3),
	"mistress": Vector2i(17, 10),
	"queen": Vector2i(2, 1),
}
const DISTRICT_RADIUS_SQ := 7

var _colors := {}            ## owner id -> Color
var _owner := {}             ## Vector2i tile -> owner id ("none" if nobody)
var _houses: Array[Vector2i] = []
var _roads := {}             ## Vector2i -> true
var _walkers: Array = []     ## [{pos, target, tile, speed, phase}]
var _flash := {}             ## owner id -> seconds left
var _flash_good := {}        ## owner id -> bool
var _rng := RandomNumberGenerator.new()


func setup(game: Game) -> void:
	size = Vector2(TW * TILE, TH * TILE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colors = {"king": PixelUI.KING_RED, "none": PixelUI.DIM}
	for o in game.officials:
		_colors[o.id] = o.color
	_rng.seed = 7
	_build_layout()
	_spawn_walkers()
	queue_redraw()


## Visual reaction to an outcome in an official's district.
func flash(owner_id: String, good: bool) -> void:
	_flash[owner_id] = FLASH_TIME
	_flash_good[owner_id] = good


func _build_layout() -> void:
	_roads.clear()
	_houses.clear()
	_owner.clear()
	for x in TW:
		_roads[Vector2i(x, 3)] = true
		_roads[Vector2i(x, 8)] = true
	for y in TH:
		_roads[Vector2i(4, y)] = true
		_roads[Vector2i(10, y)] = true
		_roads[Vector2i(15, y)] = true
	var square := {}
	for x in range(9, 12):
		for y in range(4, 7):
			square[Vector2i(x, y)] = true
			_roads[Vector2i(x, y)] = true
	for y in TH:
		for x in TW:
			var t := Vector2i(x, y)
			if _roads.has(t) or _rng.randf() < 0.12:
				continue
			_houses.append(t)
			_owner[t] = _district_of(t)


func _district_of(t: Vector2i) -> String:
	var best := "none"
	var best_d := DISTRICT_RADIUS_SQ + 1
	for id in DISTRICTS:
		var d: int = (DISTRICTS[id] - t).length_squared()
		if d < best_d:
			best_d = d
			best = id
	return best


func _spawn_walkers() -> void:
	_walkers.clear()
	var road_tiles := _roads.keys()
	for i in WALKERS:
		var t: Vector2i = road_tiles[_rng.randi_range(0, road_tiles.size() - 1)]
		var w := {
			"tile": t, "pos": _spot(t), "speed": _rng.randf_range(6.0, 12.0),
			"phase": _rng.randf() * TAU, "from": t,
		}
		w["target_tile"] = _next_tile(t, t)
		w["target"] = _spot(w["target_tile"])
		_walkers.append(w)


func _spot(t: Vector2i) -> Vector2:
	return Vector2(t * TILE) + Vector2(_rng.randi_range(3, 10), _rng.randi_range(4, 10))


func _next_tile(t: Vector2i, came_from: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = t + d
		if _roads.has(n) and n != came_from:
			options.append(n)
	if options.is_empty():
		return came_from
	return options[_rng.randi_range(0, options.size() - 1)]


func _process(delta: float) -> void:
	for w in _walkers:
		var to: Vector2 = w["target"] - w["pos"]
		var step: float = w["speed"] * delta
		if to.length() <= step:
			w["pos"] = w["target"]
			var prev: Vector2i = w["tile"]
			w["tile"] = w["target_tile"]
			w["target_tile"] = _next_tile(w["tile"], prev)
			w["target"] = _spot(w["target_tile"])
		else:
			w["pos"] += to.normalized() * step
		w["phase"] += delta * 10.0
	for id in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PixelUI.BG)
	for t in _roads:
		draw_rect(Rect2(Vector2(t * TILE), Vector2(TILE, TILE)), PixelUI.BG_LIGHT)
	for t in _houses:
		var id: String = _owner[t]
		var c: Color = _colors.get(id, PixelUI.DIM)
		var pos := Vector2(t * TILE)
		if _flash.has(id):
			var k: float = _flash[id] / FLASH_TIME
			c = c.lerp(Color.WHITE if _flash_good[id] else PixelUI.KING_RED, k * 0.8)
			pos.y -= roundf(k * 2.0) if _flash_good[id] else 0.0
		draw_texture(HOUSE_TEX, pos, c)
	for w in _walkers:
		var t: Vector2i = w["tile"]
		var id := _district_of(t)
		var c: Color = _colors[id] if id != "none" else Color("9696a8")
		var bob := 1.0 if sin(w["phase"]) > 0.0 else 0.0
		var p: Vector2 = w["pos"]
		draw_texture(PERSON_TEX, Vector2(roundf(p.x), roundf(p.y) - bob), c)
