class_name CourtBot
extends RefCounted
## Simple rival behaviour (draft, Claude). Bots don't cheat: they only know
## their own cards, the decree and everyone's blame.

const D := preload("res://scripts/court/court_data.gd")
const S := preload("res://scripts/court/story_data.gd")
const MAX_CARDS_PER_DECREE := 2
const SABOTAGE_BASE := 0.2
const SABOTAGE_PER_BLAME := 0.15   ## close to execution = tempting to push
const HELP_CHANCE := 0.25


static func maybe_delegate(court: Court) -> void:
	var c := court.executor
	if c.is_player or not c.hand.has("delegate"):
		return
	var need := int(court.decree["diff"]) - int(court.decree_skill(c)["value"])
	if need <= 3:
		return
	# Hand it to whoever is worst at it.
	var worst: Courtier = null
	for o in court.targets_for(c, "delegate"):
		if worst == null or o.best_skill(court.decree["skills"]) < worst.best_skill(court.decree["skills"]):
			worst = o
	court.play(c, "delegate", worst)


static func play_all(court: Court) -> void:
	for c in court.alive():
		if not c.is_player:
			_play(court, c)


static func _find(c: Courtier, ids: Array) -> String:
	for e in c.hand:
		if Court.card_id(e) in ids:
			return e
	return ""


static func _try(court: Court, c: Courtier, ids: Array, target: Courtier = null) -> bool:
	var e := _find(c, ids)
	if e == "" or court.can_play(c, e) != "":
		return false
	if D.CARDS[Court.card_id(e)].has("target") and (target == null or not court.targets_for(c, e).has(target)):
		return false
	court.play(c, e, target, "inf3" if Court.card_id(e) == "suggest" else "")
	return true


static func _richest_hand(court: Court, c: Courtier) -> Courtier:
	var best: Courtier = null
	for o in court.alive():
		if o != c and (best == null or court.regular_hand_size(o) > court.regular_hand_size(best)):
			best = o
	return best


## Mistress as a bot, after the reveal (Claude draft): on her own decree she sends
## back the worst minus; on someone else's, sometimes the executor's best plus.
## Returns the owner if it's the player (the table lets them choose), else null.
static func caprice(court: Court) -> Courtier:
	var m := court.get_c("mistress")
	if m == null or m.is_player or not court.caprice_ready(m):
		return null
	var pick: Dictionary = {}
	for p in court.caprice_options(m):
		var v := court.base_value(p)
		if m == court.executor and v < 0 and (pick.is_empty() or v < court.base_value(pick)):
			pick = p
		elif m != court.executor and p["by"] == court.executor and v > 0 and (pick.is_empty() or v > court.base_value(pick)):
			pick = p
	if pick.is_empty() or (m != court.executor and court.rng.randf() < 0.5):
		return null
	var o := court.caprice(m, pick)
	if o.is_player:
		return o
	caprice_answer(court, o)
	return null


## A bot must put another card instead: its best influence on its own decree, else any.
static func caprice_answer(court: Court, o: Courtier) -> void:
	var ch := court.caprice_choices(o)
	if ch.is_empty():
		court.caprice_replace(o, "")
		return
	var e: String = ch[court.rng.randi_range(0, ch.size() - 1)]
	if o == court.executor:
		for id in ["inf9", "inf5", "inf3", "inf2", "inf1"]:
			if ch.has(id):
				e = id
				break
	court.caprice_replace(o, e)


static func _random_other(court: Court, c: Courtier) -> Courtier:
	var others: Array[Courtier] = []
	for o in court.alive():
		if o != c:
			others.append(o)
	return others[court.rng.randi_range(0, others.size() - 1)] if not others.is_empty() else null


## Character (D.PERSONALITY): cunning, greed, vengeance, cowardice, 0..1.
static func _trait(c: Courtier, t: String) -> float:
	return float(D.PERSONALITY.get(c.id, {}).get(t, 0.5))


## Author: bots start playing for their hidden goals only once someone is out
## (executed); before that the court just plays it safe and greedy.
static func _goals_awake(court: Court) -> bool:
	return court.alive().size() < court.courtiers.size()


## How much this courtier wants the current decree to succeed, -1..1, from their
## hidden goal (author: bots play for their goals, visibly).
static func _stance(court: Court, c: Courtier) -> float:
	if not _goals_awake(court):
		return 0.0
	var act: Dictionary = S.ACTS.get(court.act_id, {})
	var flags: Array = act.get("flags", [])
	var meter: String = act.get("meter", "")
	var heir: bool = flags.has("heir") or court.act_id == "coronation" or court.act_id == "wedding"
	match c.id:
		"marshal":
			# wants the city to fall while he lives: sinks what holds it together
			return -0.2 if meter == "mood" else 0.0
		"bishop":
			return 1.0 if meter == "mood" else 0.0   # his flock
		"queen":
			return 1.0 if heir else 0.0              # her daughter crowned
		"mistress":
			return -1.0 if heir else 0.0             # NOT that daughter
		"favourite":
			# secretly the brother's man
			if court.act_id == "trial" or heir:
				return -1.0
			return -0.5 if flags.has("brother") else 0.0
	return 0.0


## The courtier this one hates most (alive, not themself), or null.
static func _enemy(court: Court, c: Courtier) -> Courtier:
	var best: Courtier = null
	var most := 0.4
	for o in court.alive():
		if o != c and float(c.grudge.get(o.id, 0.0)) > most:
			most = float(c.grudge[o.id])
			best = o
	return best


## Money kept in reserve: the greedy hardly spend (Treasurer: rich at the end).
## Author: greed is about getting money, not sitting on it (the Treasurer spends).
static func _reserve(_c: Courtier) -> int:
	return 4


## Author: at very low contentment everyone tries to save the city (no coup!).
static func _city_low(court: Court) -> bool:
	return court.mood <= D.MOOD_PANIC


static func _play(court: Court, c: Courtier) -> void:
	var rng := court.rng
	var used := 0
	var cunning := _trait(c, "cunning")
	var greed := _trait(c, "greed")
	var venge := _trait(c, "vengeance")
	var coward := _trait(c, "cowardice")
	var scared := Court.blame_scaled(c) >= 2.0 - coward   # a coward feels the axe sooner
	# Housekeeping first.
	if Court.blame_scaled(c) >= 0.5 - 0.4 * coward:
		_try(court, c, ["absolution"])
	if Court.blame_scaled(c) >= 1.5 - coward and court.indulgence_seller(c) != null and c.coins >= D.INDULGENCE_PRICE + roundi(greed * 4.0):
		court.buy_indulgence(c)
	if c.coins < 3 + roundi(greed * 6.0) and court.mood > D.MOOD_PANIC + 2 and rng.randf() < 0.3 + 0.5 * greed and _stance(court, c) < 1.0:
		_try(court, c, ["taxes"])
	if court.regular_hand_size(c) <= 2 and rng.randf() < 0.5:
		var rich := _richest_hand(court, c)
		if rich != null and court.regular_hand_size(rich) > court.regular_hand_size(c) + 1:
			_try(court, c, ["swap"], rich)
	_try(court, c, ["confiscate"])

	var ex := court.executor
	var need := int(court.decree["diff"]) - int(court.decree_skill(ex)["value"])
	var enemy := _enemy(court, c)
	if c == ex:
		# My decree: help myself if it's within reach, cover my back if not.
		while need > -2 and need <= 6 and used < MAX_CARDS_PER_DECREE:
			if not _try(court, c, ["inf9", "inf5", "inf3", "inf2", "inf1"]):
				break
			used += 1
			need -= 2
		var saving: bool = _city_low(court) and (court.decree["bad"] as Dictionary).has("mood")   # the whole court is watching
		while need > 0 and (need <= 3 or saving) and court.can_purse(c) == "" and c.coins - court.purse_next_cost(c) >= (0 if saving else _reserve(c)):
			court.pay_purse(c)
			need -= 1
		# a coward covers his back even when it looks fine
		if need > 0 or (scared and need > -3):
			_try(court, c, ["tribunal"])
			var victim := enemy if enemy != null and rng.randf() < venge else _random_other(court, c)
			if not _try(court, c, ["shift_blame"], victim):
				_try(court, c, ["expose"])
		return

	# Someone else's decree.
	var stance := _stance(court, c)
	var bad: Dictionary = court.decree["bad"]
	var city_danger := _city_low(court) or (court.mood + int(bad.get("mood", 0)) <= 1) \
		or (court.war + int(bad.get("war", 0)) >= D.METER_MAX - 1)
	if city_danger and not (c.id == "marshal" and _goals_awake(court) and rng.randf() < 0.3):   # the Marshal sometimes wants exactly that
		if _try(court, c, ["tagalong"]):
			used += 1
		return
	# sabotage: cunning, piling on the weak, revenge, the goal; cowards hold back
	var p_sab := 0.04 + 0.18 * cunning + 0.15 * cunning * ex.blame
	if enemy == ex:
		p_sab += 0.5 * venge
	if stance < 0.0:
		p_sab += 0.5 * -stance
	if scared:
		p_sab *= 1.0 - 0.7 * coward
	if stance > 0.0:
		p_sab = 0.0
	var p_help := 0.1 + 0.2 * greed + 0.7 * maxf(stance, 0.0)
	if enemy == ex:
		p_help = 0.0
	var roll := rng.randf()
	if roll < p_sab:
		if Court.blame_scaled(ex) >= 1.0 - 0.5 * cunning and _try(court, c, ["dirt"]):
			used += 1
		# make a third courtier put a minus on it too
		var third := _random_other(court, c)
		if third != null and third != ex and rng.randf() < 0.4 + 0.6 * cunning:
			_try(court, c, ["suggest"], third)
		var reserve := _reserve(c) + 4
		while court.can_purse(c) == "" and court.purse_next_cost(c) <= 2 and c.coins - court.purse_next_cost(c) >= reserve:
			court.pay_purse(c)
		var hard := Court.blame_scaled(ex) >= 1.0 or enemy == ex or stance < -0.5
		if used < MAX_CARDS_PER_DECREE and _try(court, c, ["inf9", "inf5", "inf3", "inf2", "inf1"] if hard else ["inf1", "inf2", "inf3", "inf5"]):
			used += 1
	elif roll < p_sab + p_help:
		if stance > 0.0:
			# an ally of this decree: no minus, tags along (cards cannot add to a foreign decree yet)
			_try(court, c, ["tagalong"])
			_try(court, c, ["kickback"])
		elif need <= 0 and _try(court, c, ["tagalong", "kickback"]):
			used += 1


## Challenged to a duel: push back with influence (Claude draft).
static func answer_duel(court: Court, c: Courtier) -> void:
	for k in MAX_CARDS_PER_DECREE:
		if not _try(court, c, ["inf9", "inf5", "inf3", "inf2", "inf1"]):
			break


static func buy_buildings(court: Court) -> void:
	for c in court.alive():
		if c.is_player:
			continue
		# buys whenever it can, several if rich (author: bots with coins must buy)
		while c.coins >= D.BUILDING_PRICE:
			var options: Array[Dictionary] = []
			for b in court.buildings:
				if court.can_buy(c, b) == "":
					options.append(b)
			if options.is_empty():
				break
			# the cheap ones next to its houses first (far ones cost more)
			var free := options.filter(func(b: Dictionary) -> bool: return b["owner"] == "")
			if not free.is_empty():
				options.assign(free)
			var near := options.filter(func(b: Dictionary) -> bool: return court.is_adjacent(c, b))
			if not near.is_empty():
				options.assign(near)
			court.buy(c, options[court.rng.randi_range(0, options.size() - 1)])


## A bot places its circle: as many houses as it can, towards the nearest
## building it does not own; an enemy's (grudge) houses are sweeter (Claude).
static func take_area(court: Court, c: Courtier, radius: float) -> int:
	var front := court.house_frontier(c)
	if front.is_empty():
		return 0
	var foe := _enemy(court, c)
	var targets: Array[Vector2] = []
	for b in court.buildings:
		if b["owner"] != c.id:
			targets.append(b["pos"] - Vector2(0, 16))
	var best := -1
	var best_s := -INF
	for i in front:
		var got := court.area_houses(c, i, radius)
		var s := float(got.size()) * 3.0
		var p: Vector2 = court.houses[i]["pos"]
		var near := 999.0
		for t in targets:
			near = minf(near, p.distance_to(t))
		s -= near / 8.0
		if foe != null:
			for j in got:
				if court.houses[j]["owner"] == foe.id:
					s += 2.0 * _trait(c, "vengeance")
		s += court.rng.randf() * 2.0
		if s > best_s:
			best_s = s
			best = i
	return court.take_area(c, best, radius)
