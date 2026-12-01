extends SceneTree
## Balance check without UI with the current cfg.gd numbers.
## Run: Godot --headless --path . -s res://tools/sim.gd

const Bots := preload("res://tools/bots.gd")
const GAMES := 400
const MAX_DAYS := 150


func _init() -> void:
	var r: Dictionary = Bots.run(GAMES, MAX_DAYS)
	for s in Bots.STRATEGIES:
		var x: Dictionary = r[s]
		print("%-12s avg days %5.1f | executed %3d | replaced %3d | alive at %d: %3d" % [
			s, x["days"], x["execution"], x["coup"], MAX_DAYS, x["alive"]])
	quit()
