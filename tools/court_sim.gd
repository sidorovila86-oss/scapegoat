extends SceneTree
const D := preload("res://scripts/court/court_data.gd")
## Headless check of the card core: the player plays nothing, bots play.
## Run: Godot --headless --path . -s res://tools/court_sim.gd

func _init() -> void:
	var lens := []
	var ends := {}
	var reasons := {}
	var ok := 0
	var total := 0
	var finales := {}
	var bought := 0
	var caught := {}
	for g in 300:
		var c := Court.new()
		c.start(D.PLAYABLE[g % D.PLAYABLE.size()], g)
		var n := 0
		var order: Array[String] = []
		while c.game_over == "" and n < 400:
			order.append(c.decree["id"])
			CourtBot.caprice(c)
			var r := c.resolve()
			total += 1
			if r["success"]:
				ok += 1
			if c.game_over == "":
				c.next_decree()
			n += 1
		for b in c.buildings:
			if b["owner"] != "" and b["owner"] != b["home"]:
				bought += 1
		if g < 4:
			print(" ".join(order))
		lens.append(c.round_num)
		finales[c.finale_id + ":" + c.ending_text.left(20)] = finales.get(c.finale_id + ":" + c.ending_text.left(20), 0) + 1
		if c.story_done:
			var k := "poisoner" if c.accused == c.poisoner else ("player" if c.accused == c.player else "wrong bot")
			caught[k] = caught.get(k, 0) + 1
		ends[c.game_over] = ends.get(c.game_over, 0) + 1
		reasons[c.game_over_reason] = reasons.get(c.game_over_reason, 0) + 1
	lens.sort()
	print("days: median ", lens[lens.size() / 2], " min ", lens[0], " max ", lens[-1])
	print("endings: ", ends)
	print("reasons: ", reasons)
	print("bought buildings held at the end, per run: ", bought / 300.0)
	print("finales: ", finales)
	print("last decree executed: ", caught)
	print("success rate: ", float(ok) / total, "  decrees per run: ", float(total) / 300)
	quit()
