extends VFlowContainer

@export var gameplay_scene:PackedScene
@export var settings_scene:PackedScene
@onready var selectsfx: AudioStreamPlayer = $SelectSfx
func _ready() -> void:
	get_children()[0].grab_focus()
	
	if !OS.has_feature("pc"):
		$Quit.hide()

func _on_quit_pressed() -> void:
	selectsfx.play()
	get_tree().quit()

func _on_settings_pressed() -> void:
	selectsfx.play()
	SceneTransition.change_to_file(settings_scene.resource_path)

func _on_start_pressed() -> void:
	selectsfx.play()
	Global.reset_progress()
	SceneTransition.change_to_file("res://scenes/cutscenes/lab_intro.tscn")
