extends Node2D
## Script da cena do mundo: abre o menu do personagem (Tab / botão Select).

const CHARACTER_MENU_PATH := "res://scenes/character_menu/character_menu.tscn"
const CAMPFIRE_SCENE_PATH := "res://scenes/CenaFogueira/Fogueira.tscn"

<<<<<<< Updated upstream
var _menu_open: bool = false
var _transitioning_to_campfire := false
=======
## Quantos pixels a personagem precisa andar após derrotar o último inimigo
## para disparar a cutscene rumo a fogueira.
@export var distancia_para_cutscene: float = 420.0

var _menu_open: bool = false
var _transitioning_to_campfire := false
var _enemy_queue: Array = []
var _next_enemy_index: int = 1

var _todos_inimigos_derrotados: bool = false
var _distancia_percorrida: float = 0.0
var _ultima_pos_player: Vector2 = Vector2.ZERO

var camera: Camera2D
var friends: Array[CharacterBody2D] = []
var friend_names: Array[String] = ["Kai", "Astra", "bram"]
var friend_sprite_folders: Array[String] = ["1", "3", "11"]
var friend_offsets: Array[Vector2] = [
	Vector2(-28, 18),
	Vector2(28, 18),
	Vector2(0, 38)
]

var friend_following: Array[bool] = [false, false, false]

@export var follow_start_distance: float = 55.0
@export var follow_stop_distance: float = 18.0
@onready var player: CharacterBody2D = $player
>>>>>>> Stashed changes


func _unhandled_input(event: InputEvent) -> void:
	if _menu_open or BattleLauncher.in_battle:
		return
	if event.is_action_pressed("character_menu"):
		get_viewport().set_input_as_handled()
		_open_menu()


func _open_menu() -> void:
	_menu_open = true
	process_mode = Node.PROCESS_MODE_DISABLED # congela o mundo
	var packed: PackedScene = load(CHARACTER_MENU_PATH)
	var menu = packed.instantiate() # sem tipo: usamos o sinal `closed` por nome
	get_tree().root.add_child(menu)
	await menu.closed
	process_mode = Node.PROCESS_MODE_INHERIT
	_menu_open = false

var camera: Camera2D

func _ready():
	for enemy in get_tree().get_nodes_in_group("overworld_enemy"):
		enemy.defeated.connect(_on_enemy_defeated)

	camera = $TileMap/player/Camera2D

	var camada: TileMapLayer = $ground
	var used: Rect2i = camada.get_used_rect()

	var cliff: TileMapLayer = $TileMap/cliff
	if cliff.get_used_rect().has_area():
		used = used.merge(cliff.get_used_rect())

	var tam = camada.tile_set.tile_size
	var map_rect := Rect2(
		Vector2(used.position) * Vector2(tam),
		Vector2(used.size) * Vector2(tam)
	)
	camera.position = Vector2.ZERO
	camera.enabled = true
	camera.limit_left = map_rect.position.x
	camera.limit_top = map_rect.position.y
	camera.limit_right = map_rect.end.x
	camera.limit_bottom = map_rect.end.y
	_create_world_boundaries(map_rect)

func _create_world_boundaries(map_rect: Rect2) -> void:
	var bounds: StaticBody2D = $WorldBounds
	var thickness := 32.0
	var walls := [
		[Vector2(map_rect.get_center().x, map_rect.position.y - thickness / 2.0),
			Vector2(map_rect.size.x + thickness * 2.0, thickness)],
		[Vector2(map_rect.get_center().x, map_rect.end.y + thickness / 2.0),
			Vector2(map_rect.size.x + thickness * 2.0, thickness)],
		[Vector2(map_rect.position.x - thickness / 2.0, map_rect.get_center().y),
			Vector2(thickness, map_rect.size.y)],
		[Vector2(map_rect.end.x + thickness / 2.0, map_rect.get_center().y),
			Vector2(thickness, map_rect.size.y)]
	]
	for wall in walls:
		var shape_node := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = wall[1]
		shape_node.position = wall[0]
		shape_node.shape = shape
		bounds.add_child(shape_node)

func _on_enemy_defeated() -> void:
	if _transitioning_to_campfire:
		return
	call_deferred("_check_remaining_enemies")

func _check_remaining_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("overworld_enemy"):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			return

	if not _transitioning_to_campfire:
		_transitioning_to_campfire = true
		await SceneTransition.change_to_file(CAMPFIRE_SCENE_PATH, false)
