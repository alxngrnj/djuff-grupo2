extends Control

func _on_back_pressed() -> void:
	SceneTransition.change_to_file("res://scenes/main_menu/main_menu.tscn")
