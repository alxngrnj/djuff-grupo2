extends Control

const CYAN := Color("00f5e1")
const PINK := Color("ff326c")
const FONT = preload("res://assets/fonts/CyberpunkCraftpixPixel.otf")
var _leaving := false
var _buttons: Array[Button] = []

func _ready() -> void:
	resized.connect(queue_redraw)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	center.add_child(stack)
	_add_label(stack, "GAME OVER", 58, PINK)
	_add_label(stack, "SISTEMA OFFLINE", 20, Color("a6a9c8"))
	var space := Control.new()
	space.custom_minimum_size.y = 12
	stack.add_child(space)
	_add_button(stack, "TENTAR NOVAMENTE", CYAN, "res://scenes/world.tscn")
	_add_button(stack, "MENU PRINCIPAL", PINK, Global.SCENE_MAIN_MENU)
	_buttons[0].grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("080b17"))
	for y in range(0, int(size.y), 5):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.1, 0.5, 0.6, 0.07))
	for x in range(0, int(size.x), 48):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.1, 0.5, 0.6, 0.06))
	draw_line(Vector2(24, 24), Vector2(size.x - 24, 24), CYAN, 2)
	draw_line(Vector2(24, size.y - 24), Vector2(size.x - 24, size.y - 24), PINK, 2)
	for i in range(8):
		var x := 24.0 + i * 15.0
		draw_line(Vector2(x, 32), Vector2(x + 8, 44), CYAN, 3)
		draw_line(Vector2(size.x - x, size.y - 32), Vector2(size.x - x - 8, size.y - 44), PINK, 3)

func _add_label(parent: VBoxContainer, value: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)

func _style(color: Color, active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, 0.19 if active else 0.05)
	style.border_color = color
	style.set_border_width_all(2 if active else 1)
	style.border_width_left = 5
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style

func _add_button(parent: VBoxContainer, value: String, color: Color, path: String) -> void:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(310, 48)
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(color, false))
	button.add_theme_stylebox_override("hover", _style(color, true))
	button.add_theme_stylebox_override("pressed", _style(color, true))
	button.add_theme_stylebox_override("focus", _style(color, true))
	parent.add_child(button)
	_buttons.append(button)
	button.pressed.connect(_go.bind(path))

func _go(path: String) -> void:
	if _leaving:
		return
	_leaving = true
	for button in _buttons:
		button.disabled = true
	PlayerData.reset_after_defeat()
	Global.reset_progress()
	await SceneTransition.change_to_file(path)
	_leaving = false
	for button in _buttons:
		button.disabled = false
