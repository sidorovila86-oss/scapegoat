extends RefCounted
## Simple players for balance checks (tools/sim.gd, tools/sweep.gd).

const STRATEGIES := ["random", "best_chance", "shift_blame"]


static func pick(game: Game, strategy: String, salt: int) -> Official:
	var os := game.subordinates()
	match strategy:
		"random":
			return os[(game.day * 7 + salt) % os.size()]
		"best_chance":
			var best: Official = os[0]
			for o in os:
				if game.chance(o, game.decree) > game.chance(best, game.decree):
					best = o
			return best
		_:
			# Shift the blame: sink whoever the king trusts more than you;
			# otherwise best chance among those who won't climb above you.
			var top: Official = null
			for o in os:
				if o.trust_king > game.king_favour and (top == null or o.trust_king > top.trust_king):
					top = o
			if top != null:
				# Hand the rival something they will likely fail; else keep them away.
				var worst: Decree = game.decree
				if game.chance(top, worst) < Cfg.SETUP_BELOW:
					return top
			var pick_o: Official = os[0]
			var pick_score := -1e9
			for o in os:
				if o == top:
					continue
				var margin := game.king_favour - o.trust_king
				var sc := game.chance(o, game.decree) + (0.0 if margin > 15.0 else -30.0)
				if sc > pick_score:
					pick_score = sc
					pick_o = o
			return pick_o


## Plays `games` games, returns {strategy: {days, execution, coup, alive}}.
static func run(games: int, max_days: int) -> Dictionary:
	var out := {}
	for strategy in STRATEGIES:
		var days := 0
		var res := {"execution": 0, "coup": 0, "": 0}
		for g in games:
			var game := Game.new(g + 1)
			while game.game_over == "" and game.day < max_days:
				game.assign(pick(game, strategy, g))
				if game.game_over == "":
					game.next_decree()
			days += game.day
			res[game.game_over] += 1
		out[strategy] = {"days": float(days) / games, "execution": res["execution"], "coup": res["coup"], "alive": res[""]}
	return out
