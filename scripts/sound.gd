## Music & sound effect player and manager
extends Node

const MUSIC_TRACKS := {
	"menu": [
		"res://assets/audio/musicas/tela_inicial(A).mp3",
		"res://assets/audio/musicas/tela_inicial(B).mp3",
	],
	"world": [
		"res://assets/audio/musicas/mapa_mundo(A).mp3",
		"res://assets/audio/musicas/mapa_mundo(B).mp3",
	],
	"battle": [
		"res://assets/audio/musicas/batalha_normal(A).mp3",
		"res://assets/audio/musicas/batalha_normal(B).mp3",
	],
	"indoor": [
		"res://assets/audio/musicas/area_interna(A).mp3",
		"res://assets/audio/musicas/area_interna(B).mp3",
	],
	"outdoor": [
		"res://assets/audio/musicas/area_externa(A).mp3",
		"res://assets/audio/musicas/area_externa(B).mp3",
	],
}

const SFX_TRACKS := {
	"encounter": "res://assets/audio/sfx/encounter.wav",
	"jump": "res://assets/audio/sfx/jump.wav",
	"slash": "res://assets/audio/sfx/slash.wav",
	"ranged": "res://assets/audio/sfx/ranged.wav",
	"support": "res://assets/audio/sfx/support.wav",
}

var _music_player: AudioStreamPlayer
var _last_track_indices: Dictionary = {}

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "BackgroundMusic"
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_player)

## Play a given audio stream instance, respecting the player's setting for playing sound effects.
## Returns true if the sfx played, otherwise returns false.
func play_sfx(sfx) -> bool:
	if Global.play_sfx:
		if sfx != null and sfx.has_method("play"):
			sfx.play()
			return true
		else:
			print_debug("Failed to play sound effect %s, doesn't have play() method" % sfx)
			return false
	else:
		return false

## Plays one of the short effects used by encounters and battle actions.
func play_sfx_file(effect: String) -> bool:
	if not Global.play_sfx:
		return false
	if not SFX_TRACKS.has(effect):
		push_warning("Unknown sound effect: %s" % effect)
		return false

	var stream := load(SFX_TRACKS[effect]) as AudioStream
	if stream == null:
		push_error("Could not load sound effect: %s" % SFX_TRACKS[effect])
		return false

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	return true

## Selects the next A/B track for a game context and loops it while music is enabled.
func play_music_context(context: String) -> bool:
	if not MUSIC_TRACKS.has(context):
		push_warning("Unknown music context: %s" % context)
		return false

	var tracks: Array = MUSIC_TRACKS[context]
	if tracks.is_empty():
		return false

	var track_index: int = (int(_last_track_indices.get(context, -1)) + 1) % tracks.size()
	_last_track_indices[context] = track_index
	var track_path: String = tracks[track_index]
	var stream := load(track_path) as AudioStream
	if stream == null:
		push_error("Could not load music track: %s" % track_path)
		return false

	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true

	_music_player.stop()
	_music_player.stream = stream
	if Global.play_music:
		_music_player.play()
	return true

## Applies the music option immediately without changing the selected track.
func set_music_enabled(enabled: bool) -> void:
	if _music_player == null:
		return
	if enabled and _music_player.stream != null:
		_music_player.play()
	else:
		_music_player.stop()

## Play a given audio stream instance, respecting the player's setting for playing.
## Returns true if the music track played, otherwise returns false.
func play_music(music) -> bool:
	if Global.play_music:
		if music != null and music.has_method("play"):
			music.play()
			return true
		else:
			print_debug("Failed to play music %s, doesn't have play() method" % music)
			return false
	else:
		return false
