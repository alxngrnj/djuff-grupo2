extends Control

func _ready() -> void:
	if MusicPlayer.stream == null:
		MusicPlayer.stream = preload("res://assets/audio/menu.ogg")
		MusicPlayer.start_music()
