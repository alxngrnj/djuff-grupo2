extends Button

func _on_pressed() -> void:
	SceneTransition.change_to_file(Global.SCENE_MAIN_MENU)
