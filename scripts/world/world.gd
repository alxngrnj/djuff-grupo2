extends Node2D
## Script da cena do mundo: abre o menu do personagem (Tab / botão Select),
## controla a fila de inimigos e dispara a cutscene para a fogueira após o último.

const CHARACTER_MENU_PATH := "res://scenes/character_menu/character_menu.tscn"
const CAMPFIRE_SCENE_PATH := "res://scenes/CenaFogueira/Fogueira.tscn"

## Quantos pixels a personagem precisa andar após derrotar o último inimigo
## para disparar a cutscene rumo à fogueira.
@export var distancia_para_cutscene: float = 140.0

var _menu_open: bool = false
var _transitioning_to_campfire := false
var _enemy_queue: Array = []
var _next_enemy_index: int = 1

var _todos_inimigos_derrotados: bool = false
var _distancia_percorrida: float = 0.0
var _ultima_pos_player: Vector2 = Vector2.ZERO

var camera: Camera2D
@onready var player: Node2D = $player


func _unhandled_input(event: InputEvent) -> void:
	if _menu_open or BattleLauncher.in_battle or _transitioning_to_campfire:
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


func _ready() -> void:
	# Inimigos em ordem (1, 2, 3 = ordem em que aparecem na lista de nós da cena).
	# Só o primeiro fica ativo; cada vitória libera o próximo.
	_enemy_queue = get_tree().get_nodes_in_group("overworld_enemy")
	_enemy_queue.sort_custom(func(a, b): return a.get_index() < b.get_index())
	for enemy in _enemy_queue:
		enemy.defeated.connect(_on_enemy_defeated)
	for i in range(1, _enemy_queue.size()):
		_set_enemy_active(_enemy_queue[i], false)

	camera = $player/Camera2D

	var camada: TileMapLayer = $ground
	var used: Rect2i = camada.get_used_rect()

	var cliff: TileMapLayer = $cliff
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


func _set_enemy_active(enemy: Node, active: bool) -> void:
	if not is_instance_valid(enemy):
		return
	enemy.visible = active
	enemy.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _on_enemy_defeated() -> void:
	if _transitioning_to_campfire:
		return
	# Libera o próximo inimigo da sequência.
	if _next_enemy_index < _enemy_queue.size():
		_set_enemy_active(_enemy_queue[_next_enemy_index], true)
		_next_enemy_index += 1
	call_deferred("_check_remaining_enemies")


func _check_remaining_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("overworld_enemy"):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			return

	# Todos os inimigos foram derrotados: libera a contagem de distância andada
	# após o jogador voltar para a floresta e ver o item coletado.
	if not _todos_inimigos_derrotados:
		_todos_inimigos_derrotados = true
		_distancia_percorrida = 0.0
		if is_instance_valid(player):
			_ultima_pos_player = player.global_position


func _physics_process(_delta: float) -> void:
	if not _todos_inimigos_derrotados or _transitioning_to_campfire or _menu_open or BattleLauncher.in_battle:
		return
	if not is_instance_valid(player):
		return

	var deslocamento := player.global_position.distance_to(_ultima_pos_player)
	if deslocamento > 0.1:
		_distancia_percorrida += deslocamento
		_ultima_pos_player = player.global_position

	if _distancia_percorrida >= distancia_para_cutscene:
		_iniciar_cutscene_fogueira()


func _iniciar_cutscene_fogueira() -> void:
	if _transitioning_to_campfire:
		return
	_transitioning_to_campfire = true

	# Trava o movimento do jogador durante a cutscene
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
		if "velocity" in player:
			player.velocity = Vector2.ZERO

	# Cria barras cinematográficas e fala de transição
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)

	var top_bar := ColorRect.new()
	top_bar.color = Color.BLACK
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 0.0
	layer.add_child(top_bar)

	var bottom_bar := ColorRect.new()
	bottom_bar.color = Color.BLACK
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_top = 0.0
	layer.add_child(bottom_bar)

	var fala_label := Label.new()
	fala_label.text = "Lena: Conseguimos limpar a área... Vamos acender uma fogueira e descansar."
	fala_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fala_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fala_label.add_theme_font_size_override("font_size", 20)
	fala_label.add_theme_color_override("font_color", Color.WHITE)
	fala_label.add_theme_color_override("font_outline_color", Color.BLACK)
	fala_label.add_theme_constant_override("outline_size", 6)
	fala_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fala_label.offset_top = -95.0
	fala_label.offset_bottom = -20.0
	fala_label.modulate.a = 0.0
	layer.add_child(fala_label)

	var tween := create_tween()
	tween.tween_property(top_bar, "offset_bottom", 65.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(bottom_bar, "offset_top", -65.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(fala_label, "modulate:a", 1.0, 0.5)
	tween.tween_interval(2.4)
	await tween.finished

	await SceneTransition.change_to_file(CAMPFIRE_SCENE_PATH, false)
