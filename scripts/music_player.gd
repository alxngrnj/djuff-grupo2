extends AudioStreamPlayer


func _ready() -> void:
	start_music()


func start_music() -> void:
	if Global.play_music and stream != null and not playing:
		play()


func set_music_enabled(enabled: bool) -> void:
	if enabled:
		start_music()
	else:
		stop()


func stop_music() -> void:
	stop()
