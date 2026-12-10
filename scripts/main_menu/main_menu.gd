extends Control

func _ready() -> void:
	MusicPlayer.stream = preload("res://assets/audio/menu.ogg")
	MusicPlayer.start_music()
