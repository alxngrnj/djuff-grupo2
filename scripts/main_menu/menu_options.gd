extends VFlowContainer

@export var gameplay_scene:PackedScene
@export var settings_scene:PackedScene

func _ready() -> void:
	get_children()[0].grab_focus()
	
	if !OS.has_feature("pc"):
		$Quit.hide()

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_settings_pressed() -> void:
	SceneTransition.change_to_file(settings_scene.resource_path)

func _on_start_pressed() -> void:
	Global.reset_progress()
	SceneTransition.change_to_file("res://scenes/cutscenes/lab_intro.tscn")
