extends CanvasLayer

const SCENE_OPTIONS := [
	{"label": "MENU", "path": "res://scenes/main_menu/main_menu.tscn", "final_id": 0},
	{"label": "LAB", "path": "res://scenes/gameplay/lab.tscn", "final_id": 0},
	{"label": "EXPLORAcaO", "path": "res://scenes/world.tscn", "final_id": 0},
	{"label": "FOGUEIRA", "path": "res://scenes/CenaFogueira/Fogueira.tscn", "final_id": 0},
	{"label": "FINAL1", "path": "res://scenes/finais/final_1.tscn", "final_id": 1},
	{"label": "FINAL2", "path": "res://scenes/finais/final_2.tscn", "final_id": 2},
	{"label": "FINAL3", "path": "res://scenes/finais/final_3a.tscn", "final_id": 3}
]

var _overlay: Control
var _scene_buttons: Array[Button] = []
var _was_paused := false
var _changing_scene := false


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_overlay()


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		get_viewport().set_input_as_handled()
		if _changing_scene:
			return
		if _overlay.visible:
			_close_overlay()
		else:
			_open_overlay()


func _create_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.hide()
	add_child(_overlay)

	var background := ColorRect.new()
	background.color = Color(0.015, 0.02, 0.035, 0.92)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.075, 0.12, 1.0)
	panel_style.border_color = Color(0.25, 0.72, 0.86, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)

	var title := Label.new()
	title.text = "SCENEFLOW"
	title.add_theme_color_override("font_color", Color(0.42, 0.88, 0.93))
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var instructions := Label.new()
	instructions.text = "F2 para fechar | selecione uma cena"
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(instructions)

	for option in SCENE_OPTIONS:
		var button := Button.new()
		button.text = option["label"]
		button.custom_minimum_size = Vector2(380, 42)
		button.pressed.connect(_select_scene.bind(option["path"], option["final_id"]))
		content.add_child(button)
		_scene_buttons.append(button)

	var close_button := Button.new()
	close_button.text = "Fechar (F2)"
	close_button.pressed.connect(_close_overlay)
	content.add_child(close_button)


func _open_overlay() -> void:
	_was_paused = get_tree().paused
	_overlay.show()
	get_tree().paused = true
	if not _scene_buttons.is_empty():
		_scene_buttons[0].grab_focus()


func _close_overlay() -> void:
	_overlay.hide()
	get_tree().paused = _was_paused


func _select_scene(scene_path: String, final_id: int) -> void:
	if _changing_scene:
		return

	_changing_scene = true
	_overlay.hide()
	if final_id == 0:
		Global.reset_progress()
	else:
		Global.final_id = final_id
		Global.fogueira_concluida = true
	get_tree().paused = false

	await SceneTransition.change_to_file(scene_path)
	_changing_scene = false
