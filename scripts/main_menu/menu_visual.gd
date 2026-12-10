extends Control

const CYAN := Color("45f5e7")
const PINK := Color("ff397d")
const FONT = preload("res://assets/fonts/CyberpunkCraftpixPixel.otf")
const FIRE_SMOKE_LAYER = preload("res://scenes/cutscenes/fire_smoke_layer.tscn")
var elapsed := 0.0
var overlay: Control

@onready var title_1: Label = $HBoxContainer/VBoxContainer/Title1
@onready var title_2: Label = $HBoxContainer/VBoxContainer/Title2

class FocusCorners extends Control:
	func _draw() -> void:
		var color := Color("45f5e7")
		var corner_length := 14.0
		var line_width := 2.0
		var bottom_right := size - Vector2.ONE
		draw_line(Vector2(1, 1), Vector2(corner_length, 1), color, line_width)
		draw_line(Vector2(1, 1), Vector2(1, corner_length), color, line_width)
		draw_line(bottom_right - Vector2(corner_length - 1, 0), bottom_right, color, line_width)
		draw_line(bottom_right - Vector2(0, corner_length - 1), bottom_right, color, line_width)

func _ready() -> void:
	MusicPlayer.stream = preload("res://assets/audio/menu.ogg")
	MusicPlayer.start_music()
	
	# Keep the original animated city and car scene untouched.
	title_1.add_theme_color_override("font_color", CYAN)
	title_2.add_theme_color_override("font_color", Color("f2faff"))
	title_1.z_index = 1
	title_2.z_index = 1
	for label: Label in [title_1, title_2]:
		label.add_theme_color_override("font_shadow_color", PINK)
		label.add_theme_constant_override("shadow_offset_x", 3)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in $MenuOptions.get_children():
		if child is Button:
			_style_button(child)
	# Draw decorative elements in a separate non-interactive layer above the city.
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	move_child(overlay, 1)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	resized.connect(_layout)
	_layout()
	call_deferred("_setup_title_sparks")
	var intro := create_tween().set_parallel(true)
	for item: Control in [title_1, title_2, $MenuOptions]:
		item.modulate.a = 0.0
		intro.tween_property(item, "modulate:a", 1.0, 0.45)

func _setup_title_sparks() -> void:
	var fire_layer := FIRE_SMOKE_LAYER.instantiate()
	var sparks := fire_layer.get_node_or_null("Sparks") as GPUParticles2D
	if sparks == null:
		fire_layer.free()
		push_error("FireSmokeLayer scene is missing Sparks.")
		return

	fire_layer.remove_child(sparks)
	fire_layer.free()

	var source_material := sparks.process_material as ParticleProcessMaterial
	if source_material == null:
		sparks.free()
		push_error("FireSmokeLayer Sparks requires a ParticleProcessMaterial.")
		return

	var particle_material := source_material.duplicate() as ParticleProcessMaterial
	if particle_material == null:
		sparks.free()
		push_error("Could not duplicate the FireSmokeLayer Sparks material.")
		return

	particle_material.direction = Vector3(-1, 0, 0)
	particle_material.spread = 0.0
	particle_material.gravity = Vector3.ZERO
	particle_material.initial_velocity_min *= 1.5
	particle_material.initial_velocity_max *= 1.5
	particle_material.emission_box_extents = Vector3(6, title_2.size.y / 2.0, 0)
	sparks.process_material = particle_material
	sparks.lifetime = 2.6
	sparks.amount *= 2
	sparks.position = Vector2(title_2.size.x, title_2.size.y / 2.0)
	var particle_reach := particle_material.initial_velocity_max * sparks.lifetime
	particle_reach += particle_material.gravity.length() * sparks.lifetime * sparks.lifetime / 2.0
	particle_reach += particle_material.emission_box_extents.length() + 20.0
	sparks.visibility_rect = Rect2(
		Vector2(-particle_reach, -particle_reach),
		Vector2(particle_reach * 2.0, particle_reach * 2.0)
	)
	sparks.z_index = -1
	sparks.show_behind_parent = true
	title_2.add_child(sparks)
	sparks.emitting = true

func _layout() -> void:
	var first: Label = title_1
	var second: Label = title_2
	var first_font := first.get_theme_font("font")
	var second_font := second.get_theme_font("font")
	var first_font_size := first.get_theme_font_size("font_size")
	var second_font_size := second.get_theme_font_size("font_size")
	var gap := 14.0
	var w1 := ceilf(first_font.get_string_size(first.text, HORIZONTAL_ALIGNMENT_LEFT, -1, first_font_size).x) + 4.0
	var w2 := ceilf(second_font.get_string_size(second.text, HORIZONTAL_ALIGNMENT_LEFT, -1, second_font_size).x) + 4.0
	var width := maxf(size.x, 1.0)
	_place(first, 0.5 - (w2 + gap) / (2.0 * width), 0.10, w1, 72)
	_place(second, 0.5 + (w1 + gap) / (2.0 * width), 0.10, w2, 72)
	_place($MenuOptions, 0.5, 0.5, 300, 164, true)

func _place(item: Control, x: float, y: float, w: float, h: float, center_y := false) -> void:
	item.anchor_left = x
	item.anchor_right = x
	item.anchor_top = y
	item.anchor_bottom = y
	item.offset_left = -w / 2.0
	item.offset_right = w / 2.0
	item.offset_top = -h / 2.0 if center_y else 0.0
	item.offset_bottom = h / 2.0 if center_y else h

func _style_button(button: Button) -> void:
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 22)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_color_override("font_color", CYAN)
	button.add_theme_color_override("font_hover_color", Color("f2faff"))
	button.add_theme_color_override("font_focus_color", Color("f2faff"))
	button.add_theme_color_override("font_pressed_color", Color("f2faff"))
	button.add_theme_stylebox_override("normal", _panel(Color.TRANSPARENT))
	button.add_theme_stylebox_override("hover", _panel(Color(0.30, 0.035, 0.12, 0.88)))
	button.add_theme_stylebox_override("pressed", _panel(Color(0.38, 0.045, 0.16, 0.95)))
	button.add_theme_stylebox_override("focus", _panel(Color(0.30, 0.035, 0.12, 0.65)))
	button.mouse_entered.connect(func(): button.grab_focus())
	var focus_corners := FocusCorners.new()
	focus_corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_corners.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_corners.hide()
	button.add_child(focus_corners)
	button.focus_entered.connect(func(): focus_corners.show())
	button.focus_exited.connect(func(): focus_corners.hide())
	focus_corners.resized.connect(func(): focus_corners.queue_redraw())

func _panel(bg: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.content_margin_left = 16
	style.content_margin_right = 12
	return style

func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(overlay):
		overlay.queue_redraw()

func _draw_overlay() -> void:
	var s := overlay.size
	if s.x <= 0 or s.y <= 0:
		return
	overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.05, 0.13, 0.20))
	for i in range(22):
		var x := fposmod(float(i*137)-elapsed*(8.0+float(i%4)), s.x)
		var y := fposmod(float(i*83)+sin(elapsed+float(i))*7.0, s.y*0.73)
		var alpha := 0.15+0.15*(sin(elapsed*1.4+float(i))+1.0)
		overlay.draw_rect(Rect2(x,y,2,2), Color(CYAN,alpha))
