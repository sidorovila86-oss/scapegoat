class_name Game
extends RefCounted
## Core rules: decrees, success chance, trust, credit and blame, losing.
## No UI here. You never carry out a decree yourself — you only hand it on.

const SKILL_NAMES := {
	"military": "Military",
	"economy": "Stewardship",
	"diplomacy": "Diplomacy",
	"intrigue": "Intrigue",
	"learning": "Learning",
}
const TRAIT_NAMES := {
	"honest": "Honest: takes the blame instead of passing it on",
	"greedy": "Greedy: part of the money sticks to their hands",
	"ambitious": "Ambitious: wins the king's trust faster",
	"coward": "Coward: fails military decrees more often",
}

var officials: Array[Official] = []  ## everyone in the tree except the king and you
var king_favour := 50.0  ## the king's trust in you, 0..100
var day := 0
var decree: Decree
var game_over := ""      ## "", "execution" or "coup"
var usurper: Official

var _deck: Array = []
var _coup_chance := 0.0
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = -1) -> void:
	if seed_value < 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	# Under you: they receive your decrees.
	_add("marshal", "Marshal", Color("1fa0a0"),
		{"military": 17, "economy": 8, "diplomacy": 0, "intrigue": 5, "learning": 3}, ["honest"])
	_add("bishop", "Bishop", Color("d04880"),
		{"military": 2, "economy": 5, "diplomacy": 9, "intrigue": 10, "learning": 16}, ["coward"])
	_add("treasurer", "Treasurer", Color("e0a030"),
		{"military": 2, "economy": 16, "diplomacy": 7, "intrigue": 12, "learning": 6}, ["greedy"])
	_add("favourite", "Favourite", Color("6ec4ec"),
		{"military": 6, "economy": 6, "diplomacy": 14, "intrigue": 10, "learning": 4}, ["ambitious"])
	_add("mistress", "Mistress", Color("60c868"),
		{"military": 1, "economy": 5, "diplomacy": 12, "intrigue": 15, "learning": 7}, ["greedy"])
	# A side branch next to the king: visible, but not yours to command.
	_add("queen", "Queen", Color("b078e8"),
		{"military": 3, "economy": 6, "diplomacy": 16, "intrigue": 13, "learning": 8}, ["ambitious"], false)
	king_favour = _rng.randi_range(Cfg.KING_FAVOUR_START_MIN, Cfg.KING_FAVOUR_START_MAX)
	next_decree()


func _add(id: String, title: String, color: Color, skills: Dictionary, traits: Array, under_you := true) -> void:
	var o := Official.new(id, title, color, skills, traits)
	o.subordinate = under_you
	o.trust_you = _rng.randi_range(Cfg.TRUST_START_MIN, Cfg.TRUST_START_MAX)
	o.trust_king = _rng.randi_range(Cfg.KING_TRUST_START_MIN, Cfg.KING_TRUST_START_MAX)
	officials.append(o)


func next_decree() -> void:
	if _deck.is_empty():
		_deck = Decree.all()
		for i in range(_deck.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = _deck[i]
			_deck[i] = _deck[j]
			_deck[j] = tmp
	decree = _deck.pop_back()
	day += 1


func chance(o: Official, d: Decree) -> int:
	var total := 0.0
	for s in d.skills:
		total += o.skills.get(s, 0)
	var skill := total / d.skills.size()
	var c := 50.0 + (skill - d.difficulty) * Cfg.CHANCE_PER_POINT
	if o.traits.has("coward") and d.skills.has("military"):
		c -= Cfg.COWARD_MILITARY_PENALTY
	return clampi(roundi(c), Cfg.CHANCE_MIN, Cfg.CHANCE_MAX)


## The official understands when a task is beyond them.
func is_setup(o: Official, d: Decree) -> bool:
	return chance(o, d) < Cfg.SETUP_BELOW


## Hand the current decree to an official. Returns everything the UI needs.
func assign(o: Official) -> Dictionary:
	var c := chance(o, decree)
	var setup := c < Cfg.SETUP_BELOW
	var success := _rng.randi_range(1, 100) <= c
	var lines: Array[String] = []
	var r := {
		"official": o, "decree": decree, "chance": c, "setup": setup, "success": success,
		"lines": lines,
		"trust_you_before": o.trust_you, "trust_king_before": o.trust_king,
		"favour_before": king_favour,
	}

	# Credit and blame depend on the official's trust in you BEFORE this decree.
	var loyal := o.trust_you >= Cfg.HIGH_TRUST
	var favour_base := 0.0
	if success:
		if loyal:
			favour_base = Cfg.FAVOUR_CREDIT
			lines.append(tr("The %s tells the king it was all your wisdom.") % tr(o.display_name))
		else:
			lines.append(tr("The %s takes all the credit.") % tr(o.display_name))
	else:
		if loyal:
			favour_base = Cfg.FAVOUR_BLAME_SMALL
			lines.append(tr("The %s takes the blame. A little still sticks to you.") % tr(o.display_name))
		elif o.trust_king < Cfg.HIGH_TRUST:
			favour_base = Cfg.FAVOUR_BLAME_SMALL
			lines.append(tr("The %s blames you, but the king doesn't believe it.") % tr(o.display_name))
		else:
			favour_base = Cfg.FAVOUR_BLAME_BIG
			lines.append(tr("The %s blames you, and the king believes every word.") % tr(o.display_name))
		if o.traits.has("honest"):
			favour_base *= Cfg.HONEST_BLAME_MULT

	# The official's trust in you: the table in DESIGN.md.
	var trust_base: float
	if setup:
		trust_base = Cfg.OFFICIAL_TRUST_SETUP
		lines.append(tr("The %s knows you set them up.") % tr(o.display_name))
	elif success:
		trust_base = Cfg.OFFICIAL_TRUST_FAIR_SUCCESS
	else:
		trust_base = Cfg.OFFICIAL_TRUST_FAIR_FAIL
		lines.append(tr("It was a fair task. The %s blames only themself.") % tr(o.display_name))

	var king_base: float = Cfg.KING_TRUST_SUCCESS if success else Cfg.KING_TRUST_FAIL
	if success and o.traits.has("ambitious"):
		king_base *= Cfg.AMBITIOUS_KING_MULT

	o.trust_you = Cfg.shift(o.trust_you, trust_base)
	o.trust_king = Cfg.shift(o.trust_king, king_base)
	king_favour = Cfg.shift(king_favour, favour_base)
	_check_loss(r)
	return r


func _check_loss(r: Dictionary) -> void:
	var roll := _rng.randf()
	if king_favour <= Cfg.EXECUTION_AT_HARD:
		if roll < Cfg.EXECUTION_CHANCE_HARD:
			game_over = "execution"
	elif king_favour <= Cfg.EXECUTION_AT:
		if roll < Cfg.EXECUTION_CHANCE:
			game_over = "execution"
	if game_over != "":
		return

	# Pushed out from below: the king trusts one of your people more than you.
	var rival: Official = null
	for o in officials:
		if o.subordinate and o.trust_king > king_favour and (rival == null or o.trust_king > rival.trust_king):
			rival = o
	if rival != null:
		_coup_chance = Cfg.COUP_CHANCE_START if _coup_chance == 0.0 else _coup_chance + Cfg.COUP_CHANCE_STEP
		r["rival"] = rival
		if _rng.randf() < _coup_chance:
			game_over = "coup"
			usurper = rival
	else:
		_coup_chance = 0.0
	r["coup_chance"] = _coup_chance


func subordinates() -> Array[Official]:
	var out: Array[Official] = []
	for o in officials:
		if o.subordinate:
			out.append(o)
	return out


## Danger for the UI: chance of execution next step, if any.
func execution_risk() -> float:
	if king_favour <= Cfg.EXECUTION_AT_HARD:
		return Cfg.EXECUTION_CHANCE_HARD
	if king_favour <= Cfg.EXECUTION_AT:
		return Cfg.EXECUTION_CHANCE
	return 0.0
