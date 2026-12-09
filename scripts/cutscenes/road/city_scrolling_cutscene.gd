extends Control

@export var road_marker_speed := 720.0
@export var car_shake_strength := 1.0
@export var car_shake_speed := 40.0

const SKY_TEXTURE_PATH := "res://assets/cutscene/City Landscape/Sky.png"
const CAR_TEXTURE_PATH := "res://assets/cutscene/movie_car_9_33__33__33__33.png"
const DESIGN_VIEWPORT_SIZE := Vector2(1152.0, 648.0)

@onready var sky: TextureRect = $Sky
@onready var road_viewport: SubViewport = $RoadLayer/RoadViewport

var road_camera: Camera2D
var road_root: Node2D
var lane_markers: Node2D
var car: Sprite2D
var car_base_position := Vector2.ZERO
var scale_factor := 1.0
var elapsed := 0.0


func _ready() -> void:
	var sky_texture := _load_texture(SKY_TEXTURE_PATH)
	if sky_texture == null:
		return
	sky.texture = sky_texture

	var car_texture := _load_texture(CAR_TEXTURE_PATH)
	if car_texture == null:
		return

	road_viewport.transparent_bg = true
	road_camera = _create_camera(road_viewport)
	_create_road(car_texture)

	get_viewport().size_changed.connect(_update_layout)
	_update_layout()


func _process(delta: float) -> void:
	if road_root == null or lane_markers == null or car == null:
		return

	elapsed += delta

	lane_markers.position.x -= road_marker_speed * delta
	if lane_markers.position.x <= -160.0:
		lane_markers.position.x += 160.0

	var shake := sin(elapsed * car_shake_speed) * car_shake_strength
	car.position = car_base_position + Vector2(0.0, shake * 1.5)


func _create_camera(viewport: SubViewport) -> Camera2D:
	var new_camera := Camera2D.new()
	new_camera.name = "RoadCamera"
	viewport.add_child(new_camera)
	new_camera.make_current()
	return new_camera


func _create_road(car_atlas: Texture2D) -> void:
	road_root = Node2D.new()
	road_root.name = "Road"
	road_viewport.add_child(road_root)

	var asphalt := ColorRect.new()
	asphalt.name = "Asphalt"
	asphalt.position = Vector2(0.0, 496.0)
	asphalt.size = Vector2(1152.0, 193.0)
	asphalt.color = Color(0.12, 0.13, 0.15, 1.0)
	road_root.add_child(asphalt)

	var road_edge := Line2D.new()
	road_edge.name = "RoadEdgeTop"
	road_edge.position = Vector2(0.0, 40.0)
	road_edge.points = PackedVector2Array([
		Vector2(0.0, 455.0),
		Vector2(642.019, 455.0),
		Vector2(1152.0, 455.0)
	])
	road_edge.width = 7.0
	road_edge.default_color = Color(0.92, 0.92, 0.88, 1.0)
	road_root.add_child(road_edge)

	lane_markers = Node2D.new()
	lane_markers.name = "LaneMarkers"
	road_root.add_child(lane_markers)
	for index in range(8):
		var marker := ColorRect.new()
		marker.name = "Marker%d" % (index + 1)
		marker.position = Vector2(-40.0 + index * 160.0, 573.0)
		marker.size = Vector2(120.0, 14.0)
		marker.color = Color(1.0, 0.82, 0.05, 1.0)
		lane_markers.add_child(marker)

	var car_texture := AtlasTexture.new()
	car_texture.atlas = car_atlas
	car_texture.region = Rect2(0.0, 99.89441, 112.0, 27.10559)
	car = Sprite2D.new()
	car.name = "Car"
	car.texture = car_texture
	car.position = Vector2(232.0, 512.0)
	car.scale = Vector2(3.2, 3.2)
	car.flip_h = true
	car.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	road_root.add_child(car)
	car_base_position = car.position


func _update_layout() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var road_size := Vector2i(roundi(viewport_size.x), roundi(viewport_size.y))
	road_viewport.size = road_size
	scale_factor = viewport_size.y / DESIGN_VIEWPORT_SIZE.y

	if road_camera != null:
		road_camera.position = Vector2(road_size) / 2.0
	if road_root != null:
		road_root.scale = Vector2.ONE * scale_factor


func _load_texture(path: String) -> Texture2D:
	var texture := load(path) as Texture2D
	if texture == null:
		push_error("Could not load cutscene texture: %s" % path)
	return texture
