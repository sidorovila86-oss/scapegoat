class_name Court
extends RefCounted
## Rules of the card roguelike, no UI. Decrees go around the table one by one:
## the executor is shown, everybody puts cards face down, then all cards are
## revealed and the outcome is counted (see DESIGN.md, "Новое ядро").

const D := preload("res://scripts/court/court_data.gd")
const S := preload("res://scripts/court/story_data.gd")
const CENTER := Vector2(480, 250)
## Rival portraits, clockwise from bottom-left (layout refs/town540.png).
## home building of each seat: beside the portrait, never under it (author)
## author: the homes stay clear of the decree strip (220..740 x 138..222) and
## apart from each other (75 px or more between any two buildings)
const HOME_SPOTS := [Vector2(232, 400), Vector2(262, 122), Vector2(578, 128), Vector2(698, 122), Vector2(746, 396)]
const PLAYER_HOME := Vector2(320, 464)
const SEATS := [Vector2(144, 384), Vector2(144, 116), Vector2(480, 64), Vector2(816, 116), Vector2(816, 384)]
const PLAYER_SEAT := Vector2(392, 450)
const PLAYER_ANCHOR := Vector2(480, 430)

var courtiers: Array[Courtier] = []   ## seat order, player first
var player: Courtier
var buildings: Array[Dictionary] = [] ## {id, name, card, pos, owner, home}
var houses: Array[Dictionary] = []    ## {pos (centre), owner}: set by init_houses
var house_area := 0.0                 ## the player still has to place a circle of this radius
var mood := D.START_MOOD
var war := D.START_WAR
var round_num := 0
var decree_in_round := 0
var decree: Dictionary = {}
var executor: Courtier
var delegated := false
var played: Array[Dictionary] = []    ## {by, card, entry, target, cancelled, value}
var duel_with: Courtier               ## the courtier the executor challenged (Duel), or null
var game_over := ""                   ## "", "executed", "won", "city_fell", "coup"
var game_over_reason := ""
var winner: Courtier
var log_lines: Array[String] = []

var _round_queue: Array[Courtier] = []
var decree_count := 0   ## decrees given this run

# --- the "Heir" story (story_data.gd) ---
var story_queue: Array[String] = []  ## act id of each coming decree: a part's acts interleaved
var story_part := 1                  ## 1 acts, 2 crises, 3 finale, 4 the last decree
var part_sizes := [18, 6, 3, 1]
var tutorial := false                ## the tutorial (TutorialData): scripted decrees, no execution
var tut_step := -1
var caprice_back := ""               ## the card the Caprice just sent back (can't be put again)      ## decrees in each part (a part sets its real count when it starts)
var act_id := ""                     ## act of the current decree
var act_step := 0                    ## its number inside the act, 1..3
var act_steps := {}                  ## act id -> decrees given
var act_wins := {}                   ## act id -> decrees won
var flags := {}                      ## flag -> true good / false bad; unset = fine
var poisoner: Courtier               ## always a bot (author)
var clues := {}                      ## courtier id -> clues pointing at them
var finale_id := ""
var ending_text := ""                ## the finale's outcome
var finale_ok := false               ## the finale's last decree succeeded
var accusation_text := ""            ## who was executed as the poisoner
var accused: Courtier                ## executed by the last decree
var story_done := false
var rng := RandomNumberGenerator.new()


# ------------------------------------------------------------------ setup ---

func start(player_id: String, seed_value := -1, tut := false) -> void:
	tutorial = tut
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	player = Courtier.new(player_id)
	player.is_player = true
	player.seat = PLAYER_SEAT
	player.anchor = PLAYER_ANCHOR
	courtiers.append(player)
	var i := 0
	for id in D.ORDER:
		if id == player_id:
			continue
		var c := Courtier.new(id)
		c.seat = SEATS[i]
		c.anchor = c.seat
		courtiers.append(c)
		i += 1
	for c in courtiers:
		c.coins = D.START_COINS
		for card in D.BASE_DECK:
			for n in D.BASE_DECK[card]:
				c.deck.append(card)
		c.deck.append(c.personal_card)   # v5: Delegate too, it's the Queen's own card
		_shuffle(c.deck)
		var home: String = D.CHARACTERS[c.id]["building"]
		var pos: Vector2 = PLAYER_HOME if c.is_player else HOME_SPOTS[SEATS.find(c.seat)]
		_add_building(home, pos, c.id, c.id)
	# author: the free buildings keep their spots, but which one stands where
	# changes every game (the nearest free building is not always the same)
	var free_ids: Array[String] = []
	var spots: Array[Vector2] = []
	for b in D.BUILDINGS:
		if D.BUILDINGS[b].has("pos"):
			free_ids.append(b)
			spots.append(D.BUILDINGS[b]["pos"])
	_shuffle(spots)
	for k in free_ids.size():
		_add_building(free_ids[k], spots[k], "", "")
	var bots := courtiers.slice(1)
	poisoner = bots[rng.randi_range(0, bots.size() - 1)]
	if tutorial:
		round_num = 1
		next_decree()
		return
	var acts: Array[String] = []
	for id in S.PART1:
		acts.append(id)
	_shuffle(acts)
	acts.resize(6)   # author: 6 of the 8 acts (was 4: no time to build the engine, 2026-11-20)
	_schedule(acts)
	_begin_round()
	next_decree()


func _add_building(id: String, pos: Vector2, owner: String, home: String) -> void:
	var b: Dictionary = D.BUILDINGS[id]
	buildings.append({"id": id, "name": b["name"], "card": b["card"], "income": b["income"],
		"passive": b["passive"], "pos": pos, "owner": owner, "home": home, "used": false})


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func say(text: String) -> void:
	log_lines.append(text)


func get_c(id: String) -> Courtier:
	for c in courtiers:
		if c.id == id:
			return c
	return null


func alive() -> Array[Courtier]:
	var out: Array[Courtier] = []
	for c in courtiers:
		if c.alive:
			out.append(c)
	return out


func owned(c: Courtier) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in buildings:
		if b["owner"] == c.id:
			out.append(b)
	return out


## The building with this id if the courtier owns it, else {}.
func owned_b(c: Courtier, id: String) -> Dictionary:
	for b in buildings:
		if b["id"] == id and b["owner"] == c.id:
			return b
	return {}


func owner_of(id: String) -> Courtier:
	for b in buildings:
		if b["id"] == id and b["owner"] != "":
			return get_c(b["owner"])
	return null


static func card_id(entry: String) -> String:
	return entry.trim_prefix("@")


# ----------------------------------------------------------------- rounds ---

func _begin_round() -> void:
	round_num += 1
	decree_in_round = 0
	if round_num > 1:
		war = mini(war + D.WAR_PER_ROUND, D.METER_MAX)
		say(tr("A new day. The war threat grows."))
	var reshuffle := round_num > 1 and (round_num - 1) % D.RESHUFFLE_EVERY == 0
	if reshuffle:
		say(tr("Everyone shuffles their discard pile back into the deck."))
	for c in alive():
		for k in c.grudge.keys():   # grudges fade: halved each day
			c.grudge[k] = float(c.grudge[k]) * 0.5
		c.smithy_used = false
		c.keep_used = false
		c.caprice_used = false
		if reshuffle:
			c.deck.append_array(c.discard)
			c.discard.clear()
			_shuffle(c.deck)
		# income: each building its own (v5)
		var income := 0
		# author: the Bishop's Cathedral calms the flock, contentment +1 a day
		if c.id == "bishop" and round_num > 1 and not owned_b(c, "cathedral").is_empty():
			mood = mini(mood + 1, D.METER_MAX)
			say(tr("Sunday sermon: contentment +1."))
		for b in owned(c):
			income += int(b["income"])
		c.coins += income
		# cards
		draw(c, D.HAND_DEAL)
		for b in owned(c):
			if b["card"] != "" and not c.hand.has("@" + b["card"]):
				c.hand.append("@" + b["card"])
	CourtBot.buy_buildings(self)
	_round_queue.clear()
	# author: strictly round the table, the circle never breaks between days
	# (the day used to start one seat further on, which looked like skipped turns)
	for c in alive():
		_round_queue.append(c)


func draw(c: Courtier, n: int) -> int:
	var got := 0
	var skipped := 0
	var rich := owned(c).size() >= D.RARE_MIN_BUILDINGS
	while got < n and c.deck.size() > 0 and regular_hand_size(c) < D.HAND_LIMIT:
		var top: String = c.deck.back()
		if not rich and D.CARDS[top].has("rarity"):
			# author: rare cards are dealt only with 3+ buildings; else to the bottom
			if skipped >= c.deck.size():
				break
			c.deck.pop_back()
			c.deck.push_front(top)
			skipped += 1
			continue
		c.hand.append(c.deck.pop_back())
		got += 1
	return got


func regular_hand_size(c: Courtier) -> int:
	var n := 0
	for e in c.hand:
		if not e.begins_with("@"):
			n += 1
	return n


func next_decree() -> void:
	if game_over != "":
		return
	if tutorial:
		_tut_next()
		return
	CourtBot.buy_buildings(self)   # bots spend coins between decrees too
	while true:
		if _round_queue.is_empty():
			_begin_round()
		var c: Courtier = _round_queue.pop_front()
		if c.alive:
			executor = c
			break
	decree_in_round += 1
	decree = _story_decree()
	played.clear()
	caprice_back = ""
	duel_with = null
	delegated = false
	say(tr("Decree for the %s: %s.") % [tr(executor.display_name), tr(decree["name"])])
	CourtBot.maybe_delegate(self)
	CourtBot.play_all(self)


## The tutorial's next step: its executor, decree, your hand and the bots' cards.
func _tut_next() -> void:
	tut_step += 1
	var s: Dictionary = TutorialData.step(tut_step)
	executor = get_c(s["exec"])
	decree = {"id": "tut%d" % tut_step, "name": s["name"], "arc_name": "", "skills": s["skills"],
		"diff": s["diff"], "reward": s["reward"], "ok": s.get("ok", {}), "bad": {}, "chain": false, "last": false,
		"clue": false, "false_clue": false, "ok_text": "", "bad_text": ""}
	played.clear()
	caprice_back = ""
	duel_with = null
	delegated = false
	for c in courtiers:
		c.keep_used = false
		c.smithy_used = false
	player.hand.clear()
	for e in s["hand"]:
		player.hand.append(e)
	player.coins = maxi(player.coins, int(s.get("coins", 0)))
	say(tr("Decree for the %s: %s.") % [tr(executor.display_name), tr(decree["name"])])
	for b in s["bots"]:
		var c := get_c(b[0])
		c.hand.append(b[1])
		play(c, b[1])


func tut_last() -> bool:
	return tutorial and tut_step >= TutorialData.STEPS.size() - 1


func decrees_this_round() -> int:
	return decree_in_round + _round_queue.filter(func(c: Courtier) -> bool: return c.alive).size()


## The executor's skill for the current decree. The Tavern's Mirror may swap it.
func decree_skill(c: Courtier) -> Dictionary:
	var letters: String = decree["skills"]
	var r := {"value": c.best_skill(letters), "letter": c.best_skill_letter(letters), "mirror": null}
	if not owned_b(c, "tavern").is_empty() and c.mirror_of != "":
		var m := get_c(c.mirror_of)
		if m != null and m.best_skill(letters) > r["value"]:
			r = {"value": m.best_skill(letters), "letter": m.best_skill_letter(letters), "mirror": m}
	return r


# ------------------------------------------------------------------ cards ---

## "" if the card can be played now, otherwise why not.
func can_play(c: Courtier, entry: String) -> String:
	var id := card_id(entry)
	var card: Dictionary = D.CARDS[id]
	if not c.hand.has(entry):
		return tr("This card is no longer in your hand.")
	if card.get("executor", false) and c != executor:
		return tr("Only the executor can play this.")
	if duel_with != null and c != executor and c != duel_with:
		return tr("A duel is on: only the duellists play.")
	if id == "duel" and duel_with != null:
		return tr("There is a duel already.")
	if id == "delegate" and delegated:
		return tr("This decree was already handed on.")
	if c.coins < int(card.get("cost", 0)):
		return tr("Not enough coins.")
	if card.has("target") and targets_for(c, entry).is_empty():
		return tr("Nobody to choose.")
	return ""


func targets_for(c: Courtier, entry: String) -> Array[Courtier]:
	var out: Array[Courtier] = []
	var t: String = D.CARDS[card_id(entry)].get("target", "")
	for o in alive():
		if t == "any" or (t == "other" and o != c):
			out.append(o)
		elif t == "placed" and o != c and not _cards_by(o).is_empty():
			out.append(o)   # Duel: only who already put cards on this decree
	return out


## Purse (author): money as influence. One purse per courtier per decree,
## each click adds a point: 1K, 2K, 3K. Returns "" if the next point can be paid.
func purse_of(c: Courtier) -> Dictionary:
	for p in played:
		if p["by"] == c and p["card"] == "purse":
			return p
	return {}


func purse_next_cost(c: Courtier) -> int:
	var p := purse_of(c)
	return (0 if p.is_empty() else int(p["power"])) + 1


func can_purse(c: Courtier) -> String:
	if duel_with != null and c != executor and c != duel_with:
		return tr("A duel is on: only the duellists play.")
	if purse_next_cost(c) > D.PURSE_MAX:
		return tr("The purse is full: up to %d.") % D.PURSE_MAX
	if c.coins < purse_next_cost(c):
		return tr("Not enough coins.")
	return ""


func pay_purse(c: Courtier) -> void:
	var cost := purse_next_cost(c)
	c.coins -= cost
	var p := purse_of(c)
	if p.is_empty():
		played.append({"by": c, "card": "purse", "entry": "@purse", "target": null, "cancelled": false,
			"value": 0, "keep": false, "open": false, "power": 1})
	else:
		p["power"] = int(p["power"]) + 1


## Plays a card from the hand. Returns private info for the player (peeks), or "".
## named: the card named with "Whisper to the king".
func play(c: Courtier, entry: String, target: Courtier = null, named := "") -> String:
	var id := card_id(entry)
	c.hand.erase(entry)
	if not entry.begins_with("@"):
		c.discard.append(id)
	var card: Dictionary = D.CARDS[id]
	c.coins -= int(card.get("cost", 0))
	match id:
		"swap":
			# regular cards change hands, building cards stay with their owners
			var mine: Array[String] = []
			var theirs: Array[String] = []
			for e in c.hand.duplicate():
				if not e.begins_with("@"):
					mine.append(e)
					c.hand.erase(e)
			for e in target.hand.duplicate():
				if not e.begins_with("@"):
					theirs.append(e)
					target.hand.erase(e)
			c.hand.append_array(theirs)
			target.hand.append_array(mine)
			say(tr("The %s swaps hands with the %s.") % [tr(c.display_name), tr(target.display_name)])
			return tr("You swap hands with the %s.") % tr(target.display_name) if c.is_player else ""
		"suggest":
			var nm := tr(D.CARDS[named]["name"]) if named != "" else "?"
			if named == "" or not target.hand.has(named) or can_play(target, named) != "":
				return tr("Whisper to the king: the %s has no \"%s\" to put.") % [tr(target.display_name), nm] if c.is_player else ""
			say(tr("The king's whisper: the %s must put a card on this decree.") % tr(target.display_name))
			play(target, named)
			if c.is_player and not played.is_empty():
				played[played.size() - 1]["peeked"] = true   # you know what they had to put
			if target.is_player:
				return tr("Whisper to the king: you had to put \"%s\".") % nm
			return tr("Whisper to the king: the %s had to put \"%s\".") % [tr(target.display_name), nm] if c.is_player else ""
		"delegate":
			delegated = true
			say(tr("The %s hands the decree to the %s.") % [tr(c.display_name), tr(target.display_name)])
			executor = target
			return ""
		"rumour":
			var theirs := _cards_by(target)
			if theirs.is_empty():
				return tr("Rumour: the %s put nothing on this decree (yet).") % tr(target.display_name)
			var p: Dictionary = theirs[rng.randi_range(0, theirs.size() - 1)]
			if c.is_player:
				p["peeked"] = true   # the table turns this card face up for you (author)
			return tr("Rumour: the %s put \"%s\".") % [tr(target.display_name), tr(D.CARDS[p["card"]]["name"])]
		"whisper":
			# author: the Mistress learns what the courtier holds right now (the hand)
			if target.hand.is_empty():
				return tr("Whisper: the %s holds no cards.") % tr(target.display_name)
			var names: Array[String] = []
			for e in target.hand:
				names.append(tr(D.CARDS[card_id(e)]["name"]))
			return tr("Whisper: the %s holds: %s.") % [tr(target.display_name), ", ".join(names)]
	var keep := false
	if c.id == "favourite" and not c.keep_used and not entry.begins_with("@"):
		keep = true   # "mine stays mine": comes back after the decree
		c.keep_used = true
	played.append({"by": c, "card": id, "entry": entry, "target": target, "cancelled": false, "value": 0,
		"keep": keep, "open": false})
	if id == "duel":
		return _start_duel(c, target)
	return ""


## Author: the duel works at once. Everyone else's cards go back to their owners
## (not to the discard, so it isn't too strong); the challenged may add influence.
func _start_duel(c: Courtier, target: Courtier) -> String:
	duel_with = target
	var back: Array[Dictionary] = []
	for q in played:
		if q["by"] != c and q["by"] != target:
			back.append(q)
	for q in back:
		played.erase(q)
		var o: Courtier = q["by"]
		if q["card"] == "purse":
			var n := int(q["power"])
			o.coins += n * (n + 1) / 2
			continue
		var e: String = q["entry"]
		o.hand.append(e)
		if not e.begins_with("@"):
			o.discard.erase(q["card"])
		o.coins += int(D.CARDS[q["card"]].get("cost", 0))
	say(tr("The %s challenges the %s to a duel!") % [tr(c.display_name), tr(target.display_name)])
	if not target.is_player:
		CourtBot.answer_duel(self, target)
	return tr("Duel with the %s: the other cards went back to their owners.") % tr(target.display_name) if c.is_player else ""


## Who wins the duel: more influence put on the decree (author). Tie: nobody (Claude draft).
func duel_result() -> Dictionary:
	if duel_with == null:
		return {}
	var mine := 0
	var theirs := 0
	for p in played:
		if p["cancelled"] or not String(p["card"]).begins_with("inf"):
			continue
		if p["by"] == executor:
			mine += int(D.CARDS[p["card"]]["power"])
		elif p["by"] == duel_with:
			theirs += int(D.CARDS[p["card"]]["power"])
	var loser: Courtier = null
	if mine > theirs:
		loser = duel_with
	elif theirs > mine:
		loser = executor
	return {"mine": mine, "theirs": theirs, "loser": loser}


func _cards_by(c: Courtier) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in played:
		if p["by"] == c:
			out.append(p)
	return out


func _has(id: String, by: Courtier = null) -> Dictionary:
	for p in played:
		if p["card"] == id and not p["cancelled"] and (by == null or p["by"] == by):
			return p
	return {}


## Face value of a played card before the count (Marshal's Drill included,
## the Smithy's once-a-day +2 is added in resolve()).
func base_value(p: Dictionary) -> int:
	var id: String = p["card"]
	if id == "purse":
		return int(p["power"]) if p["by"] == executor else -int(p["power"])
	if not id.begins_with("inf"):
		return 0
	var by: Courtier = p["by"]
	var v := int(D.CARDS[id]["power"])
	if by.id == "marshal" and "M" in decree["skills"]:
		v *= D.MARSHAL_DRILL_MULT
	return v if by == executor else -v


# ---------------------------------------------------------------- caprice ---

## Mistress's Caprice (author): once a day, after the reveal, one card of another
## courtier goes back to its owner, who must put another one face up.
func caprice_ready(m: Courtier) -> bool:
	return m != null and m.alive and m.id == "mistress" and not m.caprice_used and not caprice_options(m).is_empty()


func caprice_options(m: Courtier) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in played:
		if p["by"] != m and not p["cancelled"] and p["card"] != "purse":
			out.append(p)
	return out


## Sends the card back. Returns its owner (who must now put another card).
func caprice(m: Courtier, p: Dictionary) -> Courtier:
	m.caprice_used = true
	played.erase(p)
	var o: Courtier = p["by"]
	var e: String = p["entry"]
	o.hand.append(e)
	caprice_back = e   # author: it must be ANOTHER card, not this one again
	if not e.begins_with("@"):
		o.discard.erase(p["card"])
	o.coins += int(D.CARDS[p["card"]].get("cost", 0))
	say(tr("Caprice: the Mistress sends the %s's \"%s\" back.") % [tr(o.display_name), tr(D.CARDS[p["card"]]["name"])])
	return o


## Cards the owner may put instead (face up): anything that goes on the decree.
func caprice_choices(o: Courtier) -> Array[String]:
	var out: Array[String] = []
	for e in o.hand:
		if e == caprice_back and o.hand.count(e) <= 1:
			continue
		var card: Dictionary = D.CARDS[card_id(e)]
		if card["kind"] != "instant" and not card.has("target") and can_play(o, e) == "":
			out.append(e)
	return out


func caprice_replace(o: Courtier, entry: String) -> void:
	caprice_back = ""
	if entry == "":
		say(tr("The %s has nothing to put instead.") % tr(o.display_name))
		return
	play(o, entry)
	played[-1]["open"] = true
	say(tr("The %s puts \"%s\" instead, face up.") % [tr(o.display_name), tr(D.CARDS[card_id(entry)]["name"])])


# ------------------------------------------------------------- indulgence ---

## Cathedral (v5): anyone pays its owner 2 coins to remove half a blame.
func indulgence_seller(c: Courtier) -> Courtier:
	if c.blame <= 0.0 or c.coins < D.INDULGENCE_PRICE:
		return null
	var o := owner_of("cathedral")
	if c.id == "bishop" and (o == null or o == c or not o.alive):
		return c   # author (2026-11-20): the Bishop absolves himself, the money goes to the king
	if o == null or o == c or not o.alive:
		return null
	return o


func buy_indulgence(c: Courtier) -> void:
	var o := indulgence_seller(c)
	if o == null:
		return
	c.coins -= D.INDULGENCE_PRICE
	c.blame = maxf(0.0, c.blame - D.INDULGENCE)
	if o == c:
		say(tr("The %s absolves himself for %dK: blame -%s.") % [tr(c.display_name), D.INDULGENCE_PRICE, _num(D.INDULGENCE)])
		return
	o.coins += D.INDULGENCE_PRICE
	say(tr("The %s buys an indulgence from the %s: blame -%s.") % [tr(c.display_name), tr(o.display_name), _num(D.INDULGENCE)])


# ---------------------------------------------------------------- resolve ---

## Reveals all cards and counts the outcome. Returns everything the UI shows.
func resolve() -> Dictionary:
	var lines: Array[String] = []
	# Bribes cancel cards before counting.
	for p in played:
		if p["card"] == "bribe" and not p["cancelled"]:
			for q in played:
				if q["by"] == p["target"] and not q["cancelled"] and q != p:
					q["cancelled"] = true
					break

	var reveals := played.duplicate()
	_shuffle(reveals)
	var cards_total := 0
	var saboteurs: Array[Courtier] = []
	var minus := {}   # courtier -> how much minus they put (Arena: who gave the blame)
	for p in played:
		var v := base_value(p)
		var by: Courtier = p["by"]
		if v != 0 and p["card"] != "purse" and not p["cancelled"] and not by.smithy_used and not owned_b(by, "smithy").is_empty():
			by.smithy_used = true
			v += D.SMITHY_BONUS * signi(v)
			lines.append(tr("Forged blade: the %s's card is 2 stronger.") % tr(by.display_name))
		p["value"] = v
		if p["cancelled"]:
			continue
		cards_total += v
		# author v5: sabotage = only a minus of influence (Dirt is not sabotage)
		if v < 0:
			if not saboteurs.has(by):
				saboteurs.append(by)
			minus[by] = int(minus.get(by, 0)) - v
		# Mirror (Tavern): remember whom you helped.
		if by != executor and D.CARDS[p["card"]]["kind"] == "help":
			by.mirror_of = executor.id
	saboteurs.sort_custom(func(a: Courtier, b: Courtier) -> bool: return minus[a] > minus[b])
	# The executor sees at the reveal who put a minus or dirt on them (bots hold a grudge).
	for p in played:
		if p["cancelled"] or p["by"] == executor:
			continue
		var hurt := 0.0
		if int(p["value"]) < 0:
			hurt = 1.0
		elif p["card"] == "dirt":
			hurt = 0.5
		if hurt > 0.0:
			executor.grudge[p["by"].id] = float(executor.grudge.get(p["by"].id, 0.0)) + hurt
	if executor.id == "marshal" and "M" in decree["skills"] and not _cards_by(executor).is_empty():
		lines.append(tr("Drill: the Marshal's influence counts double on a military decree."))

	var sk := decree_skill(executor)
	var roll := 0 if tutorial else rng.randi_range(-D.ROLL, D.ROLL)   # no luck in the tutorial
	var total: int = sk["value"] + cards_total + roll
	var success: bool = total >= int(decree["diff"])
	var r := {"reveals": reveals, "skill": sk, "cards": cards_total, "roll": roll, "total": total,
		"diff": decree["diff"], "success": success, "executor": executor, "lines": lines,
		"executed": [], "saved": [], "saboteurs": saboteurs}
	var duel := duel_result()
	if not duel.is_empty():
		var dl: Courtier = duel["loser"]
		var dt := tr("Duel: influence %d against %d.") % [duel["mine"], duel["theirs"]] + " "
		dt += tr("The %s loses.") % tr(dl.display_name) if dl != null else tr("A draw.")
		r["duel"] = dl
		lines.append(dt)
	if sk["mirror"] != null:
		lines.append(tr("Mirror: the %s used the skill of the %s, whom they helped.") % [tr(executor.display_name), tr(sk["mirror"].display_name)])

	r["story"] = _story_outcome(success)
	_apply_meters(decree["ok"] if success else decree["bad"], lines)
	var reward: int = decree["reward"]
	if success:
		executor.coins += reward
		lines.append(tr("Success! The %s gets %dK.") % [tr(executor.display_name), reward])
		var t := get_c("treasurer")
		if t != null and t.alive and t != executor:
			t.coins += 1
			lines.append(tr("His cut: the Treasurer gets 1K."))
		for p in played:
			if p["cancelled"] or p["by"] == executor:
				continue
			if p["card"] == "tagalong":
				p["by"].coins += ceili(reward / 2.0)
				lines.append(tr("The %s tagged along: +%dK.") % [tr(p["by"].display_name), ceili(reward / 2.0)])
		var kick := _has("kickback")
		if not kick.is_empty():
			kick["by"].coins += 3
			lines.append(tr("Kickback: the %s pockets 3K.") % tr(kick["by"].display_name))
		# author: a pleased city follows the executor - houses by difficulty
		if (decree["ok"] as Dictionary).has("mood") and not houses.is_empty():
			var rad := area_radius(int(decree["diff"]))
			r["houses"] = rad
			if executor.is_player:
				house_area = rad
				lines.append(tr("The city is pleased: choose where your influence spreads."))
			else:
				var got := CourtBot.take_area(self, executor, rad)
				lines.append(tr("The city is pleased: the %s wins %d houses over.") % [tr(executor.display_name), got])
	else:
		lines.append(tr("Failure!"))
		_blame(saboteurs, lines)
		if not tutorial and rng.randf() < D.KING_TAKES_CHANCE:
			var n := lines.size()
			_king_takes(executor, lines)
			if lines.size() > n:
				r["story"].append(lines[-1])

	# Effects that work either way.
	for p in played:
		if p["cancelled"]:
			continue
		var by: Courtier = p["by"]
		match p["card"]:
			"taxes":
				by.coins += 3
				_apply_meters({"mood": -1}, lines)
				lines.append(tr("Someone squeezed taxes: contentment -1."))
			"absolution":
				by.blame = maxf(0.0, by.blame - D.ABSOLUTION)
				lines.append(tr("Absolution: the %s forgives himself a little.") % tr(by.display_name))
			"confiscate":
				var best: Dictionary = {}
				for q in played:
					if q["by"] != by and not q["cancelled"] and int(q["value"]) < 0 and not q["keep"] \
							and not String(q["entry"]).begins_with("@"):
						if best.is_empty() or int(q["value"]) < int(best["value"]):
							best = q
				if not best.is_empty():
					var o: Courtier = best["by"]
					o.discard.erase(best["card"])
					by.hand.append(best["card"])
					best["confiscated"] = true
					lines.append(tr("Confiscation: the %s takes the %s's \"%s\".") % [tr(by.display_name), tr(o.display_name), tr(D.CARDS[best["card"]]["name"])])
	# Cards that come back to the hand.
	var mercy := not success and not owned_b(executor, "palace").is_empty()
	if mercy:
		lines.append(tr("The king's mercy: the %s's cards come back.") % tr(executor.display_name))
	for p in played:
		var by: Courtier = p["by"]
		var e: String = p["entry"]
		if e.begins_with("@") or p.get("confiscated", false):
			continue
		if p["keep"] or (mercy and by == executor):
			if by.discard.has(p["card"]):
				by.discard.erase(p["card"])
				by.hand.append(e)

	_executions(r, lines)
	if decree.get("last", false):
		_name_the_poisoner(success, r)
	_check_end()
	for l in lines:
		say(l)
	return r


## Blame 3 = the king executes you. Fortress: once per game it doesn't happen.
## Arena: whoever gave you the last blame gets +1 (may chain).
func _executions(r: Dictionary, lines: Array[String]) -> void:
	if tutorial:
		return   # author: no execution in the tutorial
	var again := true
	while again:
		again = false
		for c in alive():
			if c.blame < blame_limit(c):
				continue
			var fort := owned_b(c, "fortress")
			if not fort.is_empty() and not fort["used"]:
				fort["used"] = true
				c.blame = blame_limit(c) - 1.0   # one step from the axe (was 2 of 3)
				r["saved"].append(c)   # author: the table shows a death and a return
				lines.append(tr("Old soldier: the %s escapes the axe this once.") % tr(c.display_name))
				continue
			var arena := not owned_b(c, "arena").is_empty()
			c.alive = false
			for b in owned(c):
				b["owner"] = ""
			_free_houses(c)
			r["executed"].append(c)
			lines.append(tr("The king needs a scapegoat. The %s is executed!") % tr(c.display_name))
			r["story"].append(lines[-1] + " " + tr("Their buildings are free."))
			var g := c.last_blamer
			if arena and g != null and g.alive:
				g.blame += 1.0
				g.last_blamer = c
				lines.append(tr("Not going alone: the %s gets 1 blame.") % tr(g.display_name))
				again = true


func _blame(saboteurs: Array[Courtier], lines: Array[String]) -> void:
	var amount := 1.0
	if not _has("dirt").is_empty():
		amount *= 2.0
		lines.append(tr("Dirt on the executor: double blame."))
	var receivers := {}
	var duel := duel_result()
	if not duel.is_empty() and duel["loser"] != null:
		receivers[duel["loser"]] = amount
		lines.append(tr("The duel decides: the %s takes the blame.") % tr(duel["loser"].display_name))
	elif not _has("tribunal", executor).is_empty() and not saboteurs.is_empty():
		var s: Courtier = saboteurs[rng.randi_range(0, saboteurs.size() - 1)]
		receivers[s] = amount
		lines.append(tr("Tribunal: the %s put a minus and takes all the blame.") % tr(s.display_name))
	elif not _has("expose").is_empty() and not saboteurs.is_empty():
		var each := ceilf(amount / saboteurs.size() * 2.0) / 2.0
		var names: Array[String] = []
		for s in saboteurs:
			receivers[s] = each
			names.append(tr(s.display_name))
		lines.append(tr("Saboteurs exposed: %s share the blame.") % ", ".join(names))
		# author (2026-11-20): a donation to the church - each saboteur pays 1K (what they have)
		var priest: Courtier = _has("expose")["by"]
		for s in saboteurs:
			var pay := mini(1, s.coins)
			if s != priest and pay > 0:
				s.coins -= pay
				priest.coins += pay
				lines.append(tr("Donation: the %s pays the %s %dK.") % [tr(s.display_name), tr(priest.display_name), pay])
	else:
		receivers[executor] = amount
	var shift := _has("shift_blame", executor)
	if not shift.is_empty() and receivers.has(executor):
		var half: float = receivers[executor] / 2.0
		receivers[executor] = half
		var t: Courtier = shift["target"]
		receivers[t] = receivers.get(t, 0.0) + half
		t.grudge[executor.id] = float(t.grudge.get(executor.id, 0.0)) + 1.0
		lines.append(tr("The %s shifts half the blame onto the %s.") % [tr(executor.display_name), tr(t.display_name)])
	for c in receivers:
		var v: float = receivers[c]
		if c.id == "bishop" and c == executor and saboteurs.is_empty():
			v /= 2.0
			lines.append(tr("Humility: nobody put a minus, the Bishop takes half."))
		c.blame += v
		# Arena: who gave it. The executor's blame comes from the biggest minus.
		if c == executor:
			c.last_blamer = saboteurs[0] if not saboteurs.is_empty() else null
		else:
			c.last_blamer = executor
		lines.append(tr("The %s takes %s blame.") % [tr(c.display_name), _num(v)])
		# Arena (author, 2026-11-20): revenge while alive - the biggest minus gets +0.5
		if c == executor and v > 0.0 and not saboteurs.is_empty() and saboteurs[0] != c 				and not owned_b(c, "arena").is_empty():
			var g: Courtier = saboteurs[0]
			g.blame += 0.5
			lines.append(tr("Arena: the %s put the biggest minus and gets 0.5 blame.") % tr(g.display_name))


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _king_takes(c: Courtier, lines: Array[String]) -> void:
	var mine := owned(c)
	if mine.is_empty():
		return
	var pick: Dictionary = mine[rng.randi_range(0, mine.size() - 1)]
	for b in mine:
		if b["home"] != c.id:
			pick = b
			break
	pick["owner"] = ""
	lines.append(tr("The king takes the %s away from the %s.") % [tr(pick["name"]), tr(c.display_name)])


func _apply_meters(m: Dictionary, lines: Array[String]) -> void:
	var names := {"mood": "Contentment", "war": "War threat"}
	for k in m:
		var v: int = m[k]
		var before: int = get(k)
		set(k, clampi(get(k) + v, 0, D.METER_MAX))
		var drop: int = before - int(get(k))
		if k == "mood" and drop > 0:
			var w := owner_of("windmill")
			if w != null and w.alive:
				w.coins += drop
				lines.append(tr("Bread monopoly: the %s earns %d on the hunger.") % [tr(w.display_name), drop])
		lines.append("%s %s%d" % [tr(names[k]), "+" if v > 0 else "", v])


func _check_end() -> void:
	if tutorial:
		return
	var cause := ""
	if mood <= 0:
		cause = tr("The people rose up and stormed the palace.")
	elif war >= D.METER_MAX:
		cause = tr("The enemy army took the city.")
	if cause != "":
		game_over_reason = cause
		var m := get_c("marshal")
		if m.alive:
			game_over = "coup"
			winner = m
		else:
			game_over = "city_fell"
		return
	if not player.alive:
		game_over = "executed"
	elif alive().size() == 1:
		game_over = "won"
		winner = player
	elif story_done:
		# Author: at the end every survivor's hidden goal is revealed; done = won.
		game_over = "run_end"
		winner = player if goal_met(player) else null


# ------------------------------------------------------------------ story ---

## The next decree of the story: acts of part 1, then crises, finale, last decree.
func _story_decree() -> Dictionary:
	decree_count += 1
	while story_queue.is_empty():
		_next_part()
	act_id = story_queue.pop_front()
	act_step = int(act_steps.get(act_id, 0)) + 1
	act_steps[act_id] = act_step
	if act_id == "last":
		var l: Dictionary = S.LAST
		return {"id": "last", "name": l["name"], "arc_name": l["act"], "skills": l["skills"],
			"diff": int(l["diff"]) + int(D.DIFF_BONUS.get(story_part, 0)), "reward": l["reward"], "ok": {}, "bad": {"mood": -2},
			"chain": false, "last": true, "clue": false, "false_clue": false}
	var act: Dictionary = S.ACTS[act_id]
	var d: Dictionary = act["decrees"][act_step - 1]
	var meter: String = act["meter"]
	var good := -1 if meter == "war" else 1
	var big := 2 if story_part == 3 else 1
	# author: a mood decree that succeeds gives contentment +2 (was +1, contentment kept sinking)
	var ok := {meter: good * big * (2 if meter == "mood" else 1)}
	# author: more decrees please the city where it fits the story (the city sees it)
	if int(d.get("mood", 0)) > 0 and meter != "mood":
		ok["mood"] = int(d["mood"]) * big
	return {"id": "%s%d" % [act_id, act_step], "name": d["name"], "arc_name": act["name"],
		"skills": d["skills"], "diff": int(d["diff"]) + int(D.DIFF_BONUS.get(story_part, 0)), "reward": d["reward"],
		"ok": ok, "bad": {meter: -2 * good * big}, "chain": act_step > 1,
		"ok_text": d["ok_text"], "bad_text": d["bad_text"],
		"clue": d["clue"], "false_clue": d["false_clue"], "last": false}


func _act_len(id: String) -> int:
	return 1 if id == "last" else 3


## Author: decrees of a part's acts come mixed, each act keeps its own order.
## An act that joins two threads (the crown: heir + brother; matchmaking:
## neighbour + heir) waits until the acts of those threads are over.
func _schedule(acts: Array[String]) -> void:
	var left := {}
	var deps := {}
	for a in acts:
		left[a] = _act_len(a)
		deps[a] = []
		var fa: Array = S.ACTS[a]["flags"] if S.ACTS.has(a) else []
		if fa.size() < 2:
			continue
		for b in acts:
			var fb: Array = S.ACTS[b]["flags"] if S.ACTS.has(b) else []
			if b != a and fb.size() == 1 and fa.has(fb[0]):
				deps[a].append(b)
	while true:
		var pool: Array[String] = []   # weighted by decrees left: an even mix
		for a in acts:
			if left[a] == 0:
				continue
			var ready := true
			for b in deps[a]:
				if left[b] > 0:
					ready = false
			if ready:
				for k in left[a]:
					pool.append(a)
		if pool.is_empty():
			break
		var pick := pool[rng.randi_range(0, pool.size() - 1)]
		story_queue.append(pick)
		left[pick] -= 1
	if story_part - 1 < part_sizes.size():   # the "last" decree is past the strip
		part_sizes[story_part - 1] = story_queue.size()


## Author (2026-11-20): where we are in the story, for the strip in the top bar.
## Index of the current decree within its part (0-based).
func part_step() -> int:
	if story_part - 1 >= part_sizes.size():
		return 0
	return clampi(int(part_sizes[story_part - 1]) - story_queue.size() - 1, 0, int(part_sizes[story_part - 1]) - 1)


## An act is won with 2 of its 3 decrees (author).
func _close_act(id: String) -> void:
	var won := int(act_wins.get(id, 0)) >= 2
	var act: Dictionary = S.ACTS.get(id, {})
	if act.is_empty():
		return
	var part: int = act["part"]
	for f in act["flags"]:
		if part == 1:
			flags[f] = won
		elif won:
			flags[f] = true   # a won crisis fixes its flag; a lost one leaves it bad
	say(tr("%s: %s.") % [tr(act["name"]), tr("won") if won else tr("lost")])


func bad_flags() -> Array[String]:
	var out: Array[String] = []
	for f in flags:
		if not flags[f]:
			out.append(f)
	return out


func _next_part() -> void:
	story_part += 1
	var bad := bad_flags()
	match story_part:
		2:
			# crises come from bad flags; with at most one bad flag, the wedding too
			var cand: Array[String] = []
			for id in S.CRISES:
				var fl: Array = S.ACTS[id]["flags"]
				if fl.is_empty():
					if bad.size() <= 1:
						cand.append(id)
				elif bad.has(fl[0]):
					cand.append(id)
			_shuffle(cand)
			_schedule(cand.slice(0, 2))
		3:
			finale_id = "coronation"
			if bad.size() >= 2:
				if bad.has("neighbour") and bad.has("brother"):
					finale_id = "army"
				elif bad.has("people") and bad.has("poisoner"):
					finale_id = "fire"
				elif bad.has("brother") and bad.has("heir"):
					finale_id = "trial"
			var fin: Array[String] = [finale_id]
			_schedule(fin)
		_:
			var last: Array[String] = ["last"]
			_schedule(last)


## Story text of this decree's outcome, clues included. Also counts act wins.
func _story_outcome(success: bool) -> Array[String]:
	var out: Array[String] = []
	if tutorial:
		return out
	if decree.get("last", false):
		return out
	if success:
		act_wins[act_id] = int(act_wins.get(act_id, 0)) + 1
	out.append(tr(decree["ok_text"] if success else decree["bad_text"]))
	if act_id == finale_id and act_step == 3:
		ending_text = out[0]
		finale_ok = success
	if success and decree["clue"]:
		_add_clue(poisoner, out)
	elif not success and decree["false_clue"]:
		var others: Array[Courtier] = []
		for c in alive():
			if c != poisoner:
				others.append(c)
		if not others.is_empty():
			_add_clue(others[rng.randi_range(0, others.size() - 1)], out)
	if act_step == _act_len(act_id):
		_close_act(act_id)
	return out


func _add_clue(c: Courtier, out: Array[String]) -> void:
	clues[c.id] = int(clues.get(c.id, 0)) + 1
	out.append(tr("Clue: %s.") % tr(S.TRAITS[c.id]) + " " + tr("It points at the %s.") % tr(c.display_name))


## The last decree (author): success, the real poisoner is executed; failure, the
## one with the most clues is executed, maybe you.
func _name_the_poisoner(success: bool, r: Dictionary) -> void:
	story_done = true
	var lines: Array[String] = r["story"]
	var guilty := poisoner
	if not success:
		var best := -1
		var pool: Array[Courtier] = []
		for c in alive():
			var n: int = clues.get(c.id, 0)
			if n > best:
				best = n
				pool = [c]
			elif n == best:
				pool.append(c)
		guilty = pool[rng.randi_range(0, pool.size() - 1)]
	accused = guilty
	if guilty == poisoner:
		accusation_text = tr("The poisoner was the %s. Executed.") % tr(poisoner.display_name)
	else:
		accusation_text = tr("The clues point at the %s. Executed.") % tr(guilty.display_name) \
			+ " " + tr("The real poisoner was the %s.") % tr(poisoner.display_name)
	if guilty.alive:
		guilty.alive = false
		for b in owned(guilty):
			b["owner"] = ""
		_free_houses(guilty)
		r["executed"].append(guilty)
	lines.append(accusation_text)
	if guilty == player:
		game_over_reason = tr("The clues pointed at you. The king needed a scapegoat.")


## Hidden goals (D.GOALS). finale_ok: the last decree of the finale succeeded.
func goal_met(c: Courtier) -> bool:
	if not c.alive:
		return false
	match c.id:
		"marshal":
			return game_over == "coup"
		"bishop":
			return story_done and mood >= D.BISHOP_GOAL_MOOD
		"treasurer":
			if not story_done:
				return false
			for o in alive():
				if wealth(o) > wealth(c):
					return false
			return true
		"favourite":
			return story_done and ((finale_id == "trial" and not finale_ok) or (finale_id == "coronation" and not finale_ok))
		"mistress":
			return story_done and not (finale_id == "coronation" and finale_ok)
		"queen":
			return story_done and finale_id == "coronation" and finale_ok
	return false


## Coins plus the price of the buildings bought (author: buildings are wealth too).
func wealth(c: Courtier) -> int:
	var w := c.coins
	for b in owned(c):
		if b["home"] != c.id:
			w += D.BUILDING_PRICE
	return w


func player_won() -> bool:
	return winner == player and game_over != ""


# -------------------------------------------------------------- buildings ---

func can_buy(c: Courtier, b: Dictionary) -> String:
	if tutorial and tut_step < TutorialData.BUY_STEP:
		return tr("Not yet.")   # the tutorial shows buying on its last step
	if b["owner"] == c.id:
		return tr("It is yours.")
	if b["owner"] != "" and b["home"] == b["owner"]:
		return tr("A home building is not for sale.")
	var p := price(c, b)
	if c.coins < p:
		if b["owner"] != "":
			return tr("Buying it out costs %dK.") % p
		if p > D.BUILDING_PRICE:
			return tr("Far from your houses: costs %dK (next to them %dK).") % [p, D.BUILDING_PRICE]
		return tr("Costs %dK.") % p
	return ""


## Author (2026-11-20): next to your houses 6K, anywhere else 9K (was: only next to them).
func price(c: Courtier, b: Dictionary) -> int:
	var p := D.BUILDING_PRICE if is_adjacent(c, b) else D.BUILDING_PRICE_FAR
	if b["owner"] != "":
		p += D.BUILDING_BUYOUT   # author: buy out someone else's building, the owner can't refuse
	return p


func is_adjacent(c: Courtier, b: Dictionary) -> bool:
	if not houses.is_empty():
		# author: a building is bought next to your houses (buildings don't count)
		var centre: Vector2 = b["pos"] - Vector2(0, 16)
		for h in houses:
			if h["owner"] == c.id and (h["pos"] as Vector2).distance_to(centre) <= D.HOUSE_REACH:
				return true
		return false
	var mine := owned(c)
	if mine.is_empty():
		return c.anchor.distance_to(b["pos"]) <= D.ADJACENT_DIST
	for m in mine:
		if (m["pos"] as Vector2).distance_to(b["pos"]) <= D.ADJACENT_DIST:
			return true
	return false


func buy(c: Courtier, b: Dictionary) -> void:
	var p := price(c, b)
	c.coins -= p
	if b["owner"] != "":
		var o := get_c(b["owner"])
		o.coins += p
		say(tr("The %s buys the %s out from the %s for %dK.") % [tr(c.display_name), tr(b["name"]), tr(o.display_name), p])
	b["owner"] = c.id
	if b["card"] != "":
		c.hand.append("@" + b["card"])
	say(tr("The %s buys the %s.") % [tr(c.display_name), tr(b["name"])])


# ----------------------------------------------------------------- houses ---
# Author: influence over the ordinary houses of the city.

## The city's house centres (from the city layout). Each courtier starts with
## a few houses round their home building.
func init_houses(points: Array) -> void:
	houses.clear()
	for p in points:
		houses.append({"pos": p, "owner": ""})
	for c in courtiers:
		var home := {}
		for b in buildings:
			if b["home"] == c.id:
				home = b
		if home.is_empty():
			continue
		var centre: Vector2 = home["pos"] - Vector2(0, 16)
		var free: Array = houses.filter(func(h: Dictionary) -> bool: return h["owner"] == "")
		free.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["pos"] as Vector2).distance_to(centre) < (b["pos"] as Vector2).distance_to(centre))
		for i in mini(D.START_HOUSES, free.size()):
			free[i]["owner"] = c.id


func houses_of(c: Courtier) -> int:
	var n := 0
	for h in houses:
		if h["owner"] == c.id:
			n += 1
	return n


## Houses c can take now: anyone's (not c's own), next to c's houses or buildings.
## With nothing at all, the ones nearest to c's seat.
func house_frontier(c: Courtier) -> Array[int]:
	var out: Array[int] = []
	var mine: Array[Vector2] = []
	for h in houses:
		if h["owner"] == c.id:
			mine.append(h["pos"])
	var blds: Array[Vector2] = []
	for b in owned(c):
		blds.append(b["pos"] - Vector2(0, 16))
	for i in houses.size():
		var h: Dictionary = houses[i]
		if h["owner"] == c.id:
			continue
		var p: Vector2 = h["pos"]
		var near := false
		for m in mine:
			if m.distance_to(p) <= D.HOUSE_LINK:
				near = true
				break
		if not near:
			for bp in blds:
				if bp.distance_to(p) <= D.HOUSE_REACH:
					near = true
					break
		if near:
			out.append(i)
	if out.is_empty() and mine.is_empty() and blds.is_empty():
		var best := -1
		for i in houses.size():
			if best < 0 or (houses[i]["pos"] as Vector2).distance_to(c.anchor) < (houses[best]["pos"] as Vector2).distance_to(c.anchor):
				best = i
		if best >= 0:
			out.append(best)
	return out


func area_radius(diff: int) -> float:
	return D.AREA_BASE + maxf(0.0, diff - 12) * D.AREA_PER_DIFF


## Houses a circle at house i would take: free ones in the radius, someone
## else's in the radius / 1.5. Returns house indices.
func area_houses(c: Courtier, i: int, radius: float) -> Array[int]:
	var out: Array[int] = []
	var centre: Vector2 = houses[i]["pos"]
	for j in houses.size():
		var h: Dictionary = houses[j]
		if h["owner"] == c.id:
			continue
		var d := (h["pos"] as Vector2).distance_to(centre)
		var lim := radius if h["owner"] == "" else radius / D.AREA_FOREIGN
		if d <= lim or j == i:
			out.append(j)
	return out


func take_area(c: Courtier, i: int, radius: float) -> int:
	var got := area_houses(c, i, radius)
	for j in got:
		houses[j]["owner"] = c.id
	return got.size()


func _free_houses(c: Courtier) -> void:
	for h in houses:
		if h["owner"] == c.id:
			h["owner"] = ""



## Author: the blame at which the king executes this courtier (Queen 6, Marshal 5, others 3).
static func blame_limit(c: Courtier) -> float:
	return float(D.BLAME_LIMIT.get(c.id, D.BLAME_EXECUTION))


## Blame on the old 0..3 scale, for the bots' fear and the hints.
static func blame_scaled(c: Courtier) -> float:
	return c.blame * D.BLAME_EXECUTION / blame_limit(c)
