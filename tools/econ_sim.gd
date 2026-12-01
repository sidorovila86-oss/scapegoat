extends SceneTree
const D := preload("res://scripts/court/court_data.gd")
## Economy timing (no window, all seats bots): buildings and money of the living
## at the start of each story part. Answers "when can you have 3 buildings?"
## Run: Godot --headless --path . -s res://tools/econ_sim.gd

const GAMES := 600


func _init() -> void:
	var at := {}   # part -> [seats, sum buildings, sum coins, seats with 3+, seats with buildings+coins/price >= 3]
	var days := 0.0
	var rich := [0.0, 0.0, 0.0]   # crises start, seats with 6K+: count, free buildings, any adjacent
	var decrees := 0.0
	for g in GAMES:
		var c := Court.new()
		var pid: String = D.PLAYABLE[g % D.PLAYABLE.size()]
		c.start(pid, g)
		c.init_houses(CityView.house_points(c))
		c.player.is_player = false
		var seen := {}
		var n := 0
		while c.game_over == "" and n < 400:
			if not seen.has(c.story_part):
				seen[c.story_part] = true
				var a: Array = at.get(c.story_part, [0.0, 0.0, 0.0, 0.0, 0.0])
				for o in c.alive():
					var b := c.owned(o).size()
					a[0] += 1; a[1] += b; a[2] += o.coins
					if b >= 3: a[3] += 1
					if b + o.coins / D.BUILDING_PRICE >= 3: a[4] += 1
					if c.story_part == 2 and o.coins >= D.BUILDING_PRICE:
						var free := 0
						var near := 0
						for bb in c.buildings:
							if bb["owner"] == "":
								free += 1
								if c.is_adjacent(o, bb):
									near += 1
						rich[0] += 1; rich[1] += free; rich[2] += 1 if near > 0 else 0
				at[c.story_part] = a
			CourtBot.caprice(c)
			c.resolve()
			if c.game_over == "":
				c.next_decree()
			n += 1
		days += c.round_num
		decrees += n
	print("days/game %.1f   decrees/game %.1f" % [days / GAMES, decrees / GAMES])
	print("part   reached  buildings  coins   3+ buildings   could have 3")
	for p in [1, 2, 3, 4]:
		var a: Array = at.get(p, [0.0, 0.0, 0.0, 0.0, 0.0])
		print("%d      %4d     %4.2f      %4.1f    %3d%%           %3d%%" % [p, a[0], a[1] / maxf(a[0], 1), a[2] / maxf(a[0], 1),
			roundi(100 * a[3] / maxf(a[0], 1)), roundi(100 * a[4] / maxf(a[0], 1))])
	print("crises start, seats with 6K+: %d   free buildings on the map %.1f   one is next to their houses %d%%" % [rich[0], rich[1] / maxf(rich[0], 1), roundi(100 * rich[2] / maxf(rich[0], 1))])
	quit()
