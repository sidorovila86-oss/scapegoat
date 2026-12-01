extends SceneTree
## Tries combinations of balance levers headless and prints the best ones.
## Target: random dies ~day 10, best_chance ~day 20, shift_blame lives 40+.
## Run: Godot --headless --path . -s res://tools/sweep.gd

const Bots := preload("res://tools/bots.gd")
const GAMES := 120
const MAX_DAYS := 80


func _init() -> void:
	var rows := []
	for fail in [-15.0, -20.0, -25.0]:
		for blame in [-6.0, -3.0]:
			for damp in [0.5, 0.25]:
				for coup in [0.05, 0.08]:
					for succ in [10.0, 14.0]:
						Cfg.KING_TRUST_FAIL = fail
						Cfg.FAVOUR_BLAME_SMALL = blame
						Cfg.EDGE_DAMPING = damp
						Cfg.COUP_CHANCE_START = coup
						Cfg.COUP_CHANCE_STEP = coup
						Cfg.KING_TRUST_SUCCESS = succ
						var r: Dictionary = Bots.run(GAMES, MAX_DAYS)
						var rnd: float = r["random"]["days"]
						var best: float = r["best_chance"]["days"]
						var shift: float = r["shift_blame"]["days"]
						var score := absf(rnd - 10.0) / 10.0 + absf(best - 20.0) / 20.0 \
							+ maxf(0.0, 40.0 - shift) / 40.0 + (0.5 if shift < best * 1.5 else 0.0)
						rows.append([score, "fail %5.1f blame %4.1f damp %.2f coup %.2f succ %4.1f | random %5.1f best %5.1f shift %5.1f | shift: exec %d coup %d" % [
							fail, blame, damp, coup, succ, rnd, best, shift,
							r["shift_blame"]["execution"], r["shift_blame"]["coup"]]])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	for i in 12:
		print("%.3f  %s" % [rows[i][0], rows[i][1]])
	quit()
