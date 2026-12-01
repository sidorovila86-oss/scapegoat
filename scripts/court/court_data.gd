class_name CourtData
extends RefCounted
## Card-roguelike core: all content and tunable numbers in one place.
## Rules are in DESIGN.md ("Новое ядро"). Numbers marked "draft" are
## placeholders chosen by Claude for the first playable — the author tunes them.

# --- Numbers (draft) ---
const HAND_DEAL := 4            ## cards dealt per round (author)
const HAND_LIMIT := 7
const DECK_SIZE := 20           ## author
const RESHUFFLE_EVERY := 3      ## rounds: discard goes back into the deck
const BLAME_EXECUTION := 3.0    ## blame at which the king executes you
## Author: not everyone dies at 3. The Queen takes full blame now, but the king
## executes his wife only at 6; the Marshal at 5; everyone else at 3.
const BLAME_LIMIT := {"queen": 6.0, "marshal": 5.0}
const START_COINS := 3
const BUILDING_PRICE := 6       ## shown as 6K (author: money in thousands); was 8
const BUILDING_BUYOUT := 6      ## author (2026-11-20): someone else's building costs +6K more (12K near / 15K far), money to the owner
const BUILDING_PRICE_FAR := 9   ## author (2026-11-20): far from your houses costs more instead of being banned
const ADJACENT_DIST := 230.0    ## px on the 960x540 table: "next to your buildings"
## Author: influence over houses. A successful contentment decree lets its
## executor take houses (count by difficulty), next to their houses/buildings,
## even someone else's. A building can be bought only next to your houses.
const START_HOUSES := 4         ## Claude: each starts with a few houses at home
const HOUSE_LINK := 32.0        ## px between house centres that count as neighbours (across a street)
const HOUSE_REACH := 40.0       ## px from a house centre to a building centre: "next to it"
## Author: the city follows you by areas - click a spot by your border, every
## house in the circle is yours; someone else's only in a circle 1.5x smaller.
## The radius grows with the difficulty (numbers: Claude).
const AREA_BASE := 72.0         ## px radius for a difficulty-12 decree: 4 houses at the 18 px grid (author: 4-6 houses)
const AREA_PER_DIFF := 6.0      ## + px per point of difficulty above 12 (18 -> 108 px, 6 houses)
const AREA_FOREIGN := 1.5       ## someone else's houses: radius / 1.5
const KING_TAKES_CHANCE := 0.25 ## chance the king takes a building after a failure
const ROLL := 3                 ## luck: random -ROLL..+ROLL added to every decree
const METER_MAX := 20
const START_MOOD := 12
const START_WAR := 4
const WAR_PER_ROUND := 1
const MARSHAL_DRILL_MULT := 2    ## Drill: his influence on military decrees
const ABSOLUTION := 0.5
const INDULGENCE_PRICE := 2
const INDULGENCE := 0.5
const SMITHY_BONUS := 2
const PURSE_MAX := 3            ## author: money buys up to ±3 per decree; point n costs nK
const RARE_MIN_BUILDINGS := 3   ## author: ±5 / ±9 are dealt only to who owns this many (home too)
## author: later decrees are harder, +2 per story part: acts 12, crises 14, finale 16, last 18
## (authored difficulties already go 12/13/14/15, this adds the rest)
const DIFF_BONUS := {1: 0, 2: 1, 3: 2, 4: 3}
const OLD_SOLDIER_BLAME := 2.0   ## Claude: canvas says "drops to 3", but 3 = execution

const SKILLS := {
	"M": "Military", "E": "Stewardship", "D": "Diplomacy", "I": "Intrigue", "L": "Learning",
}

## Playable on the jam: the trio. Others are rivals only.
const PLAYABLE := ["marshal", "bishop", "favourite", "queen", "treasurer", "mistress"]

## Seat order for rivals around the table (the player always sits at the bottom).
## Hidden goals (author: the player doesn't see them, learns at the end; texts: Claude draft).
## A courtier alive at the end with the goal done wins; checked in Court.goal_met().
const GOALS := {
	"marshal": "Coup: the city falls while he lives, and he takes power.",
	"bishop": "A content flock: contentment 12 or more at the end.",
	"treasurer": "The richest at court: the most money and bought buildings at the end.",
	"favourite": "Secretly the brother's man: the brother takes the throne or flees across the river.",
	"mistress": "The daughter must NOT be crowned: the throne goes to her child by the king.",
	"queen": "Her daughter crowned.",
}
## Author: difficulty 1-5 stars on the select screen. Talked over with Claude:
## how often the seat dies in the sim (wins don't count), how many decisions the
## card and passive need, and whether the goal goes against the story. Nobody 1.
const DIFFICULTY := {"queen": 2, "treasurer": 2, "bishop": 3, "marshal": 4, "mistress": 3, "favourite": 5}
const BISHOP_GOAL_MOOD := 12   ## author: 14 -> 10 -> 12 (balance sims)
## Bot character (author: cunning, greed, vengeance, cowardice, 0..1; hidden from the
## player, read from behaviour). Numbers: Claude draft from the old traits
## (Treasurer greedy, Marshal honest, Bishop coward) and the hidden goals.
const PERSONALITY := {
	"marshal":   {"cunning": 0.3, "greed": 0.2, "vengeance": 0.8, "cowardice": 0.1},
	"bishop":    {"cunning": 0.4, "greed": 0.4, "vengeance": 0.2, "cowardice": 0.9},
	"treasurer": {"cunning": 0.6, "greed": 1.0, "vengeance": 0.4, "cowardice": 0.5},
	"favourite": {"cunning": 0.7, "greed": 0.3, "vengeance": 0.9, "cowardice": 0.2},
	"mistress":  {"cunning": 0.8, "greed": 0.5, "vengeance": 0.6, "cowardice": 0.4},
	"queen":     {"cunning": 0.5, "greed": 0.3, "vengeance": 0.5, "cowardice": 0.3},
}
const MOOD_PANIC := 4        ## author: at or below it every bot saves the city (Marshal: mostly)
const MOB_MOOD := 6          ## author: at or below it angry crowds with torches walk round the table
const ORDER := ["marshal", "bishop", "favourite", "queen", "treasurer", "mistress"]

## Roster v5 (Obsidian "Scapegoat - персонажи и карты"): 1 passive + 1 personal card.
## Everything else lives in buildings.
const CHARACTERS := {
	"marshal": {"name": "Marshal", "color": "1fa0a0", "skills": {"M": 17, "E": 8, "D": 0, "I": 5, "L": 3},
		"card": "tribunal", "building": "fortress",
		"passive": "Drill: on decrees with Military his influence cards count double."},
	"bishop": {"name": "Bishop", "color": "d04880", "skills": {"M": 2, "E": 5, "D": 9, "I": 10, "L": 16},
		"card": "absolution", "building": "cathedral",
		"passive": "Humility: if his decree fails and nobody put a minus, he takes only half the blame. He may absolve himself: 2K for half a blame (the money goes to the king)."},
	"treasurer": {"name": "Treasurer", "color": "e0a030", "skills": {"M": 2, "E": 16, "D": 7, "I": 12, "L": 6},
		"card": "kickback", "building": "townhall",
		"passive": "His cut: +1K whenever someone else gets a decree reward."},
	"favourite": {"name": "Favourite", "color": "6ec4ec", "skills": {"M": 6, "E": 6, "D": 14, "I": 10, "L": 4},
		"card": "duel", "building": "tavern",
		"passive": "Mine stays mine: the first card he puts on a decree each day comes back to his hand."},
	"mistress": {"name": "Mistress", "color": "60c868", "skills": {"M": 1, "E": 5, "D": 12, "I": 15, "L": 7},
		"card": "whisper", "building": "bighouse",
		"passive": "Caprice: once a day, after the reveal, she sends one card of another courtier back; its owner must put another one, face up."},
	"queen": {"name": "Queen", "color": "b078e8", "skills": {"M": 3, "E": 6, "D": 16, "I": 13, "L": 8},
		"card": "delegate", "building": "palace",
		"passive": "The king spares his wife: executed only at 6 blame."},
}

## kind: help / sabotage / intrigue / economy / instant (played at once, face up).
## power: added to the decree at reveal.
## target: needs a courtier. executor: only the executor may play it.
const CARDS := {
	# One card with a face value (author): plus on your own decree, minus on anyone else's.
	"inf1": {"name": "Influence", "kind": "influence", "power": 1, "text": "Your own decree: +1. Someone else's decree: -1."},
	"inf2": {"name": "Influence", "kind": "influence", "power": 2, "text": "Your own decree: +2. Someone else's decree: -2."},
	"inf3": {"name": "Influence", "kind": "influence", "power": 3, "text": "Your own decree: +3. Someone else's decree: -3."},
	# author: rare influence, dealt only to who owns RARE_MIN_BUILDINGS buildings or more
	"inf5": {"name": "Influence", "kind": "influence", "power": 5, "rarity": "epic",
		"text": "Your own decree: +5. Someone else's decree: -5. Dealt only if you own 3 buildings or more."},
	"inf9": {"name": "Influence", "kind": "influence", "power": 9, "rarity": "legendary",
		"text": "Your own decree: +9. Someone else's decree: -9. Dealt only if you own 3 buildings or more."},
	# author: money as influence. Not a card in the deck: the Purse button puts it.
	"purse": {"name": "Purse", "kind": "influence", "power": 0, "text": "Money on the decree, face down like influence: your own decree +1, someone else's -1 per point. The 1st point costs 1K, the 2nd 2K, the 3rd 3K; up to 3. The money goes to the king's treasury."},
	"tagalong": {"name": "Tag along", "kind": "help", "text": "If the decree succeeds, you get half the reward too."},
	"rumour": {"name": "Rumour", "kind": "instant", "target": "other",
		"text": "Works at once. Peek at one hidden card the chosen courtier put on this decree."},
	"bribe": {"name": "Bribe", "kind": "intrigue", "target": "other", "cost": 2,
		"text": "Pay 2K: one card of the chosen courtier on this decree doesn't count."},
	"dirt": {"name": "Dirt", "kind": "sabotage", "text": "If the executor fails, their blame is doubled."},
	"expose": {"name": "Expose saboteurs", "kind": "help",
		"text": "If the decree fails, the blame is split among those who put a minus instead of the executor, and each of them pays you 1K."},
	"shift_blame": {"name": "Shift the blame", "kind": "intrigue", "target": "other", "executor": true,
		"text": "Play it only if you are the executor. On a failure, half of your blame goes to the chosen courtier."},
	"taxes": {"name": "Squeeze taxes", "kind": "economy", "text": "+3K to you, contentment -1."},
	# personal cards
	"tribunal": {"name": "Tribunal", "kind": "intrigue", "executor": true,
		"text": "Play it only if you are the executor. On a failure, if someone put a minus, all the blame goes to one of them."},
	"absolution": {"name": "Absolution", "kind": "economy", "text": "Remove half a blame from yourself."},
	"kickback": {"name": "Kickback", "kind": "economy", "text": "If the decree succeeds, +3K to you."},
	"duel": {"name": "Duel", "kind": "intrigue", "target": "placed", "executor": true,
		"text": "Works at once. Play it only if you are the executor. Challenge a courtier who has already put cards here. Everyone else's cards go back to their hands; only yours and theirs count, and both may add more. On a failure, whoever put less influence takes the blame."},
	"whisper": {"name": "Night whisper", "kind": "instant", "target": "other",
		"text": "Works at once. See every card in the chosen courtier's hand."},
	"delegate": {"name": "Delegate", "kind": "instant", "target": "other", "executor": true,
		"text": "Works at once. Play it only if you are the executor. Hand the decree to another courtier."},
	# building cards (come every day while you own the building, vanish after use)
	"confiscate": {"name": "Confiscation", "kind": "intrigue",
		"text": "After the reveal you take the strongest minus card someone else put on this decree into your hand, instead of their discard."},
	"swap": {"name": "Exchange", "kind": "instant", "target": "other",
		"text": "Works at once. Swap hands with the chosen courtier."},
	"suggest": {"name": "Whisper to the king", "kind": "instant", "target": "other", "name_card": true,
		"text": "Works at once. Name a card. If the chosen courtier holds it, they must put it on this decree."},
}

## One line for the tooltip by the cursor (author: the full text was a wall);
## the full text is read with Shift. Influence cards build theirs from power.
const CARD_SHORT := {
	"tagalong": "Success: half the reward to you.",
	"rumour": "At once: peek at one of their cards.",
	"bribe": "2K: one of their cards doesn't count.",
	"dirt": "Failure: the executor's blame doubles.",
	"expose": "Failure: blame and 1K from each saboteur.",
	"shift_blame": "Failure: half your blame to another.",
	"taxes": "+3K, contentment -1.",
	"tribunal": "Failure: all the blame to one saboteur.",
	"absolution": "Remove half a blame from yourself.",
	"kickback": "Success: +3K to you.",
	"duel": "Only your cards and your rival's count.",
	"whisper": "At once: see their whole hand.",
	"delegate": "At once: hand your decree to another.",
	"confiscate": "Take the strongest minus into your hand.",
	"swap": "At once: swap hands with them.",
	"suggest": "Name a card: they must put it.",
}

## Draft deck (author asked for 20). The personal card is added on top.
## v5: Delegate is the Queen's own card, not in the common deck.
const BASE_DECK := {
	"inf1": 3, "inf2": 4, "inf3": 3, "tagalong": 2, "rumour": 1, "bribe": 1, "dirt": 1,
	"expose": 1, "shift_blame": 1, "taxes": 1,
	"inf5": 2, "inf9": 1,   # author: rare, see RARE_MIN_BUILDINGS
}

## Cards you can name with "Whisper to the king".
const NAMEABLE := ["inf1", "inf2", "inf3", "inf5", "inf9", "tagalong", "rumour", "bribe", "dirt", "expose", "shift_blame", "taxes",
	"tribunal", "absolution", "kickback", "duel", "whisper", "delegate"]

## Buildings v5. income: coins per day. card: comes every day while owned ("" = none).
## passive: works while owned (rules in Court). pos: bottom centre on the table;
## home buildings get their position from the owner's seat (see Court).
const BUILDINGS := {
	"fortress": {"name": "Fortress", "income": 1, "card": "",
		"passive": "Old soldier: once per game the execution is called off, and your blame drops to 1 below the execution mark."},
	"cathedral": {"name": "Cathedral", "income": 1, "card": "",
		"passive": "Selling indulgences: anyone may pay the owner 2K to remove half a blame. Sunday sermon: while the Bishop owns it, contentment +1 each day."},
	"townhall": {"name": "Town hall", "income": 2, "card": "confiscate", "passive": ""},
	"tavern": {"name": "Tavern", "income": 2, "card": "rumour",
		"passive": "Mirror: on your own decree you use the skill of the courtier you last helped, if it's better."},
	"bighouse": {"name": "Mansion", "income": 1, "card": "suggest", "passive": ""},
	"palace": {"name": "Palace", "income": 2, "card": "",
		"passive": "The king's mercy: if your decree fails, all your cards on it come back to your hand."},
	"church": {"name": "Church", "income": 0, "card": "expose", "passive": "", "pos": Vector2(118, 290)},
	"windmill": {"name": "Windmill", "income": 2, "card": "",
		"passive": "Bread monopoly: when contentment drops, +1K per point.", "pos": Vector2(880, 296)},
	"arena": {"name": "Arena", "income": 1, "card": "",
		"passive": "Not going alone: when your decree fails, whoever put the biggest minus on it gets +0.5 blame. If you are executed, whoever gave you the last blame gets +1 blame.", "pos": Vector2(546, 398)},
	"smithy": {"name": "Smithy", "income": 1, "card": "",
		"passive": "Forged blade: once a day your first influence card is 2 stronger.", "pos": Vector2(652, 392)},
	"market": {"name": "Market", "income": 3, "card": "swap", "passive": "", "pos": Vector2(302, 372)},
}
