extends Node
## Global sound: Audio.sfx("name"), Audio.music("menu" | "game").
## Every button in every scene automatically gets hover/click sounds.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC := {
	"menu": "res://assets/audio/music/menu.ogg",
	"game": "res://assets/audio/music/game.ogg",
}
const SFX_VOLUME_DB := -6.0
const MUSIC_VOLUME_DB := -14.0

var _cache := {}
var _player: AudioStreamPlayer
var _current := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep playing while paused
	_player = AudioStreamPlayer.new()
	_player.volume_db = MUSIC_VOLUME_DB
	add_child(_player)
	get_tree().node_added.connect(_on_node_added)


func sfx(sfx_name: String, pitch := 1.0) -> void:
	var stream: AudioStream = _cache.get(sfx_name)
	if stream == null:
		stream = load(SFX_DIR + sfx_name + ".wav")
		_cache[sfx_name] = stream
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = SFX_VOLUME_DB
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Switches the looping background track; does nothing if it is already playing.
func music(track: String) -> void:
	if track == _current:
		return
	_current = track
	var stream: AudioStream = load(MUSIC[track])
	stream.loop = true
	_player.stream = stream
	_player.play()


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.mouse_entered.connect(sfx.bind("hover"))
		n.focus_entered.connect(sfx.bind("hover"))
		n.pressed.connect(sfx.bind("click"))
