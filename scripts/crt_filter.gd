extends Node

const CRT_SHADER := preload("res://assets/shaders/crt_filter.gdshader")
const CRT_LAYER := 110

var _filter: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var layer := CanvasLayer.new()
	layer.layer = CRT_LAYER
	add_child(layer)

	_filter = ColorRect.new()
	_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = CRT_SHADER
	_filter.material = material
	layer.add_child(_filter)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_filter.visible = not _filter.visible
		get_viewport().set_input_as_handled()
