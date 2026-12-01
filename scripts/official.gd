class_name Official
extends RefCounted
## One member of the small council.

var id: String
var display_name: String
var color: Color
var skills: Dictionary = {}  ## skill id -> 0..20
var traits: Array = []       ## trait ids, see Game.TRAIT_NAMES
var portrait: Texture2D
var trust_you := 0.0         ## the official's trust in you, 0..100
var trust_king := 0.0        ## the king's trust in this official, 0..100
var subordinate := true      ## under you: can receive your decrees


func _init(p_id: String, p_name: String, p_color: Color, p_skills: Dictionary, p_traits: Array) -> void:
	id = p_id
	display_name = p_name
	color = p_color
	skills = p_skills
	traits = p_traits
	portrait = load("res://assets/portraits/%s.png" % p_id)
