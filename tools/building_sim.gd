extends SceneTree
const D := preload("res://scripts/court/court_data.gd")
## Building power check (no window): every seat is a bot; the "player" seat gets
## one free building at the start. Compares its survival and wins per building.
## Run: Godot --headless --path . -s res://tools/building_sim.gd

const GAMES := 600
const TRY := ["", "church", "arena", "smithy", "windmill", "market"]


func _init() -> void:
	print("building     survive   won    | won per character: ", " ".join(D.PLAYABLE))
	for bid in TRY:
		var alive := 0.0
		var won := 0.0
		var per := {}
		for g in GAMES:
			var c := Court.new()
			var pid: String = D.PLAYABLE[g % D.PLAYABLE.size()]
			c.start(pid, g)
			c.init_houses(CityView.house_points(c))
			c.player.is_player = false
			for b in c.buildings:
				if b["id"] == bid:
					b["owner"] = pid
			var n := 0
			while c.game_over == "" and n < 400:
				CourtBot.caprice(c)
				c.resolve()
				if c.game_over == "":
					c.next_decree()
				n += 1
			if c.player.alive:
				alive += 1
			if c.player_won():
				won += 1
				per[pid] = per.get(pid, 0.0) + 1
		var s := ""
		for id in D.PLAYABLE:
			s += " %3d%%" % roundi(100.0 * per.get(id, 0.0) / (GAMES / D.PLAYABLE.size()))
		print("%-10s   %3d%%     %3d%%   |%s" % [bid if bid != "" else "(none)", roundi(100 * alive / GAMES), roundi(100 * won / GAMES), s])
	quit()
