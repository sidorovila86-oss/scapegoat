extends Node
## Sound effects (autoload "Sfx"). Sounds are synthesized by tools/make_sfx.py.
## Sfx.play("card_flip") — a small pool of players, slight random pitch so
## repeated sounds don't machine-gun. Every button in the game clicks by itself.

const SOUNDS := {
	"card_deal": preload("res://assets/sfx/card_deal.wav"),
	"card_flip": preload("res://assets/sfx/card_flip.wav"),
	"card_hover": preload("res://assets/sfx/card_hover.wav"),
	"card_pick": preload("res://assets/sfx/card_pick.wav"),
	"card_place": preload("res://assets/sfx/card_place.wav"),
	"card_land": preload("res://assets/sfx/card_land.wav"),
	"card_whoosh": preload("res://assets/sfx/card_whoosh.wav"),
	"card_burn": preload("res://assets/sfx/card_burn.wav"),
	"card_reveal": preload("res://assets/sfx/card_reveal.wav"),
	"button": preload("res://assets/sfx/button.wav"),
}
const POOL := 12

var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


func play(name: String, volume_db := 0.0, pitch_var := 0.08) -> void:
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = SOUNDS[name]
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(func() -> void: play("button", -3.0))
