class_name TutorialData
extends RefCounted
## The tutorial (author, 2026-11-24): a short story before the poisoning, always as
## the Treasurer. Cards come in one by one: Influence (+ on yours, - on others'),
## your personal card, a building's card, special common cards, money.
## No execution, no luck (roll 0), no Caprice, no bot purchases. Ends in the menu.
## Author: as little text as possible - new cards just come one by one, one short line each.
## Author (2026-11-27, first playtest): a friend who does not play card games got lost.
## Now the tutorial says exactly what to do: a plate above the hand ("guide"), only that
## card can be played, Done works only when it is time, buildings blink only when it
## says "buy". A contentment step shows taking houses (they were too small to notice).
## Skills of the Treasurer: M2 E16 D7 I12 L6.

const CHARACTER := "treasurer"
## author: buttons and buying show up only when the tutorial gets to them
const PURSE_STEP := 6
const BUY_STEP := 6

const PROLOGUE := "Three days before the great feast. The king wants everything perfect, and every courtier wants the credit. You are the Treasurer."

const END := "The feast begins. The king raises his cup... and drinks the poison. That is where the real game starts.\n\nTutorial complete. Choose a courtier and play.\n\nYour goal: survive to the end and fulfil your courtier's secret goal."

## Each step: executor, decree (name, skills, diff, reward, "ok" = success effects),
## the player's hand, the bots' cards (put before you play), coins (at least),
## the hint at the start and after the reveal ("" = none), lighting up `focus`.
## "guide": what to do, one by one: "do" = a hand entry, "purse", "buy" or "done";
## "target" = the only courtier a targeted card may go to; "text" = the plate.
const STEPS := [
	{
		"exec": "treasurer", "name": "Buy wine for the feast.", "skills": "E", "diff": 18, "reward": 2,
		"hand": ["inf2", "inf1", "inf1"], "bots": [],
		"hint": "Your decree. Put cards and press Done.",
		"focus": "decree",
		"after": "",
		"guide": [
			{"do": "inf2", "text": "Put Influence +2 on your decree."},
			{"do": "done", "text": "Press Done."},
		],
	},
	{
		"exec": "bishop", "name": "Bless the feast hall.", "skills": "L", "diff": 17, "reward": 2,
		"hand": ["inf2", "inf1"], "bots": [["bishop", "inf1"]],
		"hint": "Someone else's decree: here your cards are a minus.",
		"focus": "hand",
		"after": "A failed decree = blame for its executor.",
		"guide": [
			{"do": "inf2", "text": "Put Influence +2: for the Bishop it is a minus."},
			{"do": "done", "text": "Press Done."},
		],
	},
	{
		"exec": "treasurer", "name": "Count the silver for the feast.", "skills": "E", "diff": 16, "reward": 2,
		"hand": ["inf2", "inf1", "kickback"], "bots": [["marshal", "inf3"]],
		"hint": "New card: your own.",
		"focus": "hand", "new": ["kickback"],
		"after": "",
		"guide": [
			{"do": "kickback", "text": "Put Kickback: +3K to you if the decree succeeds."},
			{"do": "inf2", "text": "Now Influence +2."},
			{"do": "inf1", "text": "And Influence +1."},
			{"do": "done", "text": "Press Done."},
		],
	},
	{
		"exec": "treasurer", "name": "Lock the wine cellar.", "skills": "E", "diff": 17, "reward": 2,
		"hand": ["@confiscate", "inf3", "inf1"], "bots": [["mistress", "inf2"]],
		"hint": "New card: from your Town hall.",
		"focus": "hand", "new": ["@confiscate"],
		"after": "",
		"guide": [
			{"do": "@confiscate", "text": "Put Confiscation: you take the minus someone put here."},
			{"do": "inf3", "text": "Now Influence +3."},
			{"do": "done", "text": "Press Done."},
		],
	},
	{
		"exec": "queen", "name": "Seat the guests by rank.", "skills": "D", "diff": 18, "reward": 2,
		"hand": ["tagalong", "rumour", "inf1"], "bots": [["queen", "inf2"]],
		"hint": "New cards.",
		"focus": "hand", "new": ["tagalong", "rumour"],
		"after": "",
		"guide": [
			{"do": "tagalong", "text": "Put Tag along: half the reward is yours if it succeeds."},
			{"do": "rumour", "target": "queen", "text": "Put Rumour and click the Queen: you see her card."},
			{"do": "done", "text": "Press Done."},
		],
	},
	{
		"exec": "treasurer", "name": "Hand out bread at the gates.", "skills": "E", "diff": 17, "reward": 2,
		"ok": {"mood": 1},
		"hand": ["inf2", "inf1"], "bots": [],
		"hint": "A decree for the city: success wins you houses.",
		"focus": "decree",
		"after": "",
		"guide": [
			{"do": "inf2", "text": "Put Influence +2."},
			{"do": "inf1", "text": "And Influence +1."},
			{"do": "done", "text": "Press Done."},
		],
	},
	{
		"exec": "treasurer", "name": "Pay the musicians and the cooks.", "skills": "EI", "diff": 20, "reward": 3,
		"hand": ["inf2", "inf1"], "bots": [], "coins": 9,
		"hint": "Coins work too: the Purse.",
		"focus": "purse",
		"hint2": "And coins buy buildings.", "focus2": "building",
		"after": "",
		"guide": [
			{"do": "inf2", "text": "Put Influence +2."},
			{"do": "inf1", "text": "And Influence +1."},
			{"do": "purse", "text": "Press the Purse: one more point for 1K."},
			{"do": "buy", "text": "Click a blinking building to buy it."},
			{"do": "done", "text": "Press Done."},
		],
	},
]

## Plates outside the steps' guides.
const TAKE_HOUSES := "Press Take houses."
const PICK_HOUSE := "Click a blinking house by your border."
const PICK_TARGET := "Now click the courtier under the arrow."
const HOUSES_HINT := "The city is pleased: these houses can follow you. Click one - the houses around it become yours."


static func step(i: int) -> Dictionary:
	return STEPS[clampi(i, 0, STEPS.size() - 1)]
