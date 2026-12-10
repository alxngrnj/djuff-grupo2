extends Control

const INTRO_CUTSCENE := "res://scenes/cutscenes/intro_cutscene.tscn"

@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _transition_started := false


func _ready() -> void:
	animation_player.animation_finished.connect(_on_animation_finished)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name != &"fade" or _transition_started:
		return

	_transition_started = true
	await SceneTransition.change_to_file(INTRO_CUTSCENE)
