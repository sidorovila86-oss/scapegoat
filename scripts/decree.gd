class_name Decree
extends RefCounted
## A royal decree: what the king wants, which skills it needs, how hard it is.

var text: String
var skills: Array    ## 1-2 skill ids
var difficulty: int  ## 0..20, compared against the executor's skill


func _init(p_text: String, p_skills: Array, p_difficulty: int) -> void:
	text = p_text
	skills = p_skills
	difficulty = p_difficulty


## Placeholder list. The author will rewrite the texts.
static func all() -> Array:
	return [
		Decree.new("Decree 1", ["military"], 14),
		Decree.new("Decree 2", ["military"], 8),
		Decree.new("Decree 3", ["military"], 7),
		Decree.new("Decree 4", ["economy"], 9),
		Decree.new("Decree 5", ["economy"], 15),
		Decree.new("Decree 6", ["economy"], 7),
		Decree.new("Decree 7", ["diplomacy"], 10),
		Decree.new("Decree 8", ["diplomacy"], 14),
		Decree.new("Decree 9", ["intrigue"], 12),
		Decree.new("Decree 10", ["intrigue"], 9),
		Decree.new("Decree 11", ["intrigue"], 13),
		Decree.new("Decree 12", ["learning"], 18),
		Decree.new("Decree 13", ["learning"], 6),
		Decree.new("Decree 14", ["learning"], 11),
		Decree.new("Decree 15", ["economy", "intrigue"], 15),
		Decree.new("Decree 16", ["military", "diplomacy"], 12),
		Decree.new("Decree 17", ["diplomacy", "learning"], 16),
		Decree.new("Decree 18", ["economy", "diplomacy"], 13),
		Decree.new("Decree 19", ["military", "economy"], 10),
		Decree.new("Decree 20", ["intrigue", "learning"], 14),
	]
