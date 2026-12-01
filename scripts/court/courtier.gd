class_name Courtier
extends RefCounted
## One courtier at the table: you or a rival bot.

var id: String
var display_name: String
var color: Color
var skills: Dictionary          ## "M"/"E"/"D"/"I"/"L" -> 0..20
var portrait: Texture2D
var personal_card: String
var is_player := false
var alive := true
var blame := 0.0
var coins := 0
var deck: Array[String] = []
var hand: Array[String] = []
var discard: Array[String] = []
var mirror_of := ""              ## who they helped last (Tavern: Mirror)
var smithy_used := false         ## Smithy: forged blade used today
var keep_used := false           ## Favourite: "mine stays mine" used today
var caprice_used := false        ## Mistress: caprice used today
var grudge := {}                ## bots: courtier id -> how much they hurt me (halves each day)
var last_blamer: Courtier        ## who gave them their last blame (Arena)
var seat := Vector2.ZERO         ## portrait centre on the table
var anchor := Vector2.ZERO       ## where their district starts (on the wall)


func _init(char_id: String) -> void:
	id = char_id
	var c: Dictionary = CourtData.CHARACTERS[char_id]
	display_name = c["name"]
	color = Color(c["color"])
	skills = c["skills"].duplicate()
	personal_card = c["card"]
	portrait = load("res://assets/portraits/%s.png" % char_id)


func best_skill(letters: String) -> int:
	var best := 0
	for s in letters:
		best = maxi(best, int(skills.get(s, 0)))
	return best


func best_skill_letter(letters: String) -> String:
	var best := letters[0]
	for s in letters:
		if int(skills.get(s, 0)) > int(skills.get(best, 0)):
			best = s
	return best
