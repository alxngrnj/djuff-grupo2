extends CanvasLayer

const FADE_DURATION := 0.5

var _fade_rect: ColorRect
var _transitioning := false


func _ready() -> void:
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	_transitioning = true

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fade_rect)

	await get_tree().process_frame
	await _fade_to(0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transitioning = false


func change_to_file(path: String, fade_in_after_change: bool = true) -> void:
	if _transitioning:
		return
	if path.is_empty():
		push_error("SceneTransition received an empty scene path.")
		return

	_transitioning = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade_to(1.0)

	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Could not change to scene '%s' (error %d)." % [path, error])
		await _fade_to(0.0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_transitioning = false
		return

	await get_tree().scene_changed
	if fade_in_after_change:
		await _fade_to(0.0)
	else:
		_fade_rect.color.a = 0.0

	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transitioning = false


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade_rect, "color:a", alpha, FADE_DURATION)
	await tween.finished
