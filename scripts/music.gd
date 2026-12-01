extends Node
## Music (autoload "Music", author 2026-11-27): one looping track at a time,
## crossfading when it changes. Music.play("feast").
## Tracks (credits in CREDITS.md and the settings panel):
##  feast  - title and select: "Medieval: King's Feast", RandomMind, CC0
##  bard   - the game: "[Chiptune] Medieval: The Bard's Tale", RandomMind, CC0
##  throne - the finale and the end: "Throne Room", Of Far Different Nature, CC-BY 4.0

const TRACKS := {
	"feast": "res://assets/music/kings_feast.wav",
	"bard": "res://assets/music/bards_tale.wav",
	"throne": "res://assets/music/throne_room.mp3",
}
const VOLUME_DB := -9.0   ## under the card sounds
const FADE := 1.2

var current := ""
var _players: Array[AudioStreamPlayer] = []
var _on := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)


func play(id: String) -> void:
	if id == current or not TRACKS.has(id):
		return
	current = id
	var old := _players[_on]
	_on = 1 - _on
	var p := _players[_on]
	p.stream = load(TRACKS[id])
	p.volume_db = -40.0
	p.play()
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "volume_db", VOLUME_DB, FADE)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, FADE)
		tw.chain().tween_callback(old.stop)
