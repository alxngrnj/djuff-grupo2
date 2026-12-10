extends Control

const CYAN := Color("45f5e7")
const PINK := Color("ff397d")
const FONT = preload("res://assets/fonts/CyberpunkCraftpixPixel.otf")
var elapsed := 0.0
var overlay: Control

func _ready() -> void:
	MusicPlayer.stream = preload("res://assets/audio/menu.ogg")
	MusicPlayer.start_music()
	
	# Keep the original animated city and car scene untouched.
	$Title.text = "CRAFTING"
	$Title2.text = "ANARCHY"
	$Title.add_theme_color_override("font_color", CYAN)
	$Title2.add_theme_color_override("font_color", Color("f2faff"))
	for label: Label in [$Title, $Title2]:
		label.add_theme_color_override("font_shadow_color", PINK)
		label.add_theme_constant_override("shadow_offset_x", 3)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Title.add_theme_font_size_override("font_size", 56)
	$Title2.add_theme_font_size_override("font_size", 56)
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
	var intro := create_tween().set_parallel(true)
	for item: Control in [$Title, $Title2, $MenuOptions]:
		item.modulate.a = 0.0
		intro.tween_property(item, "modulate:a", 1.0, 0.45)

func _layout() -> void:
	var first: Label = $Title
	var second: Label = $Title2
	var font_size := 56
	var first_font := first.get_theme_font("font")
	var second_font := second.get_theme_font("font")
	var gap := 14.0
	var w1 := ceilf(first_font.get_string_size(first.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 4.0
	var w2 := ceilf(second_font.get_string_size(second.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 4.0
	var total := w1 + gap + w2
	var factor := minf(1.0, size.x * 0.9 / total)
	font_size = maxi(1, int(font_size * factor))
	first.add_theme_font_size_override("font_size", font_size)
	second.add_theme_font_size_override("font_size", font_size)
	w1 = ceilf(first_font.get_string_size(first.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 4.0
	w2 = ceilf(second_font.get_string_size(second.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 4.0
	var width := maxf(size.x, 1.0)
	_place(first, 0.5 - (w2 + gap) / (2.0 * width), 0.10, w1, 72)
	_place(second, 0.5 + (w1 + gap) / (2.0 * width), 0.10, w2, 72)
	_place($MenuOptions, 0.81, 0.34, 300, 164)

func _place(item: Control, x: float, y: float, w: float, h: float) -> void:
	item.anchor_left = x
	item.anchor_right = x
	item.anchor_top = y
	item.anchor_bottom = y
	item.offset_left = -w / 2.0
	item.offset_right = w / 2.0
	item.offset_top = 0
	item.offset_bottom = h

func _style_button(button: Button) -> void:
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 22)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_color_override("font_color", CYAN)
	button.add_theme_color_override("font_hover_color", Color("f2faff"))
	button.add_theme_color_override("font_focus_color", Color("f2faff"))
	button.add_theme_color_override("font_pressed_color", Color("f2faff"))
	button.add_theme_stylebox_override("normal", _panel(Color.TRANSPARENT))
	button.add_theme_stylebox_override("hover", _panel(Color(0.48, 0.19, 0.52, 0.60)))
	button.add_theme_stylebox_override("pressed", _panel(Color(0.48, 0.19, 0.52, 0.80)))
	button.add_theme_stylebox_override("focus", _panel(Color(0.48, 0.19, 0.52, 0.45)))
	button.mouse_entered.connect(func(): button.grab_focus())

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
