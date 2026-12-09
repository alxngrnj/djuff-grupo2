extends Node2D

@export_enum("Day", "Night") var time_of_day: String = "Day"

const ASSET_ROOT := "res://assets/cutscene/free-scrolling-city-backgrounds-pixel-art/1 Backgrounds/"
const LAYER_COUNT := 5
const BACKGROUND_SET_COUNT := 8
const LAYER_SCROLL_SPEEDS := [8.0, 14.0, 26.0, 46.0, 72.0]


func _ready() -> void:
	if time_of_day not in ["Day", "Night"]:
		push_error("Unsupported time of day: %s" % time_of_day)
		return

	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		push_error("Cannot create scrolling background with an empty viewport.")
		return

	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = viewport_size / 2.0
	add_child(camera)
	camera.make_current()

	for layer_index in range(LAYER_COUNT):
		var layer_textures: Array[Texture2D] = []
		var source_size := Vector2i.ZERO
		for set_index in range(BACKGROUND_SET_COUNT):
			var texture_path := "%s%d/%s/%d.png" % [
				ASSET_ROOT,
				set_index + 1,
				time_of_day,
				layer_index + 1
			]
			var layer_texture := load(texture_path) as Texture2D
			if layer_texture == null:
				push_error("Could not load background layer: %s" % texture_path)
				return

			var texture_size := Vector2i(layer_texture.get_width(), layer_texture.get_height())
			if set_index == 0:
				source_size = texture_size
			elif texture_size != source_size:
				push_error("Panorama textures must have matching dimensions: %s" % texture_path)
				return

			layer_textures.append(layer_texture)

		var scale_factor := maxf(
			viewport_size.x / source_size.x,
			viewport_size.y / source_size.y
		)
		var rendered_width := source_size.x * scale_factor

		var parallax := Parallax2D.new()
		parallax.name = "Layer%d" % (layer_index + 1)
		parallax.repeat_size = Vector2(rendered_width * BACKGROUND_SET_COUNT, 0.0)
		parallax.repeat_times = 2
		parallax.autoscroll = Vector2(-LAYER_SCROLL_SPEEDS[layer_index], 0.0)
		parallax.z_index = layer_index
		add_child(parallax)

		for set_index in range(BACKGROUND_SET_COUNT):
			var sprite := Sprite2D.new()
			sprite.name = "Background%d" % (set_index + 1)
			sprite.texture = layer_textures[set_index]
			sprite.position = Vector2(
				(set_index + 0.5) * rendered_width,
				viewport_size.y / 2.0
			)
			sprite.scale = Vector2.ONE * scale_factor
			parallax.add_child(sprite)
