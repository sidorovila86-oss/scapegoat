class_name Cfg
extends RefCounted
## All tunable numbers in one place. Rules themselves are in DESIGN.md.
## Balance numbers are `static var` so tools/sweep.gd can try variants;
## the values here are the chosen ones.

# --- Start values ---
const TRUST_START_MIN := 20     ## officials' trust in you
const TRUST_START_MAX := 50
static var KING_FAVOUR_START_MIN := 55
static var KING_FAVOUR_START_MAX := 65
static var KING_TRUST_START_MIN := 15   ## the king's trust in each official
static var KING_TRUST_START_MAX := 40

# --- Thresholds ---
const HIGH_TRUST := 50          ## high/low boundary for credit and blame
const REVEAL_SKILLS := 70       ## official's trust in you needed to see skills
const REVEAL_TRAITS := 85       ## ...and to see traits
const SETUP_BELOW := 40         ## chance below this = "knowingly bad" decree (open question)

# --- Success chance ---
const CHANCE_PER_POINT := 5     ## +5% per skill point above difficulty
const CHANCE_MIN := 5
const CHANCE_MAX := 95

# --- Trust changes (base values before Crusader Kings edge damping) ---
static var OFFICIAL_TRUST_FAIR_SUCCESS := 10.0
static var OFFICIAL_TRUST_FAIR_FAIL := 4.0
static var OFFICIAL_TRUST_SETUP := -12.0
static var KING_TRUST_SUCCESS := 14.0
static var KING_TRUST_FAIL := -25.0
static var FAVOUR_CREDIT := 16.0       ## loyal official gives you the credit
static var FAVOUR_BLAME_SMALL := -6.0  ## part of the blame always reaches you
static var FAVOUR_BLAME_BIG := -24.0   ## disloyal official blames you and the king believes
## Chosen by tools/sweep.gd (2026-11-17). 1.0 = exact formula from DESIGN.md (growth * (100 - v) / 100, fall * v / 100).
## 0.0 = no damping at all. Values in between soften it.
static var EDGE_DAMPING := 0.25

# --- Losing ---
const EXECUTION_AT := 10
const EXECUTION_CHANCE := 0.70
const EXECUTION_AT_HARD := 5
const EXECUTION_CHANCE_HARD := 0.85
## Coup: while the king trusts one of your people more than you, the chance
## starts here and grows every step; it resets when nobody is above you.
static var COUP_CHANCE_START := 0.08
static var COUP_CHANCE_STEP := 0.08

# --- Traits ---
const HONEST_BLAME_MULT := 0.5
const AMBITIOUS_KING_MULT := 1.5
const COWARD_MILITARY_PENALTY := 15


## Crusader Kings style change: weaker near the edges of the 0..100 scale.
static func shift(value: float, base: float) -> float:
	var room: float = (100.0 - value) / 100.0 if base > 0.0 else value / 100.0
	var factor := 1.0 - EDGE_DAMPING * (1.0 - room)
	return clampf(value + base * factor, 0.0, 100.0)
