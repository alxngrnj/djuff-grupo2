extends Node2D
## Script da cena do mundo: abre o menu do personagem (Tab / botão Select),
## controla a fila de inimigos e dispara a cutscene para a fogueira após o último.

const CHARACTER_MENU_PATH := "res://scenes/character_menu/character_menu.tscn"
const CAMPFIRE_SCENE_PATH := "res://scenes/CenaFogueira/Fogueira.tscn"

## Quantos pixels a personagem precisa andar após derrotar o último inimigo
## para disparar a cutscene rumo à fogueira.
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
var friend_names: Array[String] = ["Kai", "Astra", "Bram"]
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

@export var teleport_rescue_distance: float = 170.0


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
	MusicPlayer.stop_music()
	MusicPlayer.stream = preload("res://assets/audio/exploração.ogg")
	MusicPlayer.start_music()
	
	# Inimigos em ordem (1, 2, 3 = ordem em que aparecem na lista de nós da cena).
	# Só o primeiro fica ativo; cada vitória libera o próximo.
	_enemy_queue = get_tree().get_nodes_in_group("overworld_enemy")
	_enemy_queue.sort_custom(func(a, b): return a.get_index() < b.get_index())
	for enemy in _enemy_queue:
		enemy.defeated.connect(_on_enemy_defeated)
	for i in range(1, _enemy_queue.size()):
		_set_enemy_active(_enemy_queue[i], false)

	camera = $player/Camera2D
	_create_following_friends()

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
	_setup_world_polish(map_rect)


## Cria companheiros com os sprites individuais do novo pacote cyberpunk.
func _create_following_friends() -> void:
	var packed := load("res://scenes/player.tscn") as PackedScene
	if packed == null:
		push_warning("Não foi possível carregar scenes/player.tscn para os companheiros.")
		return
	for i in friend_names.size():
		var friend := packed.instantiate() as CharacterBody2D
		
		var audio_passos := friend.get_node_or_null("AudioPassos")
		if audio_passos != null:
			audio_passos.queue_free()
			
		friend.name = friend_names[i]
		friend.set("sprite_folder", friend_sprite_folders[i])
		friend.set("companion_sprite_path", "res://assets/companions/world/%s/" % friend_names[i])
		friend.set("escala_sprite", player.get("escala_sprite") * 0.8)
		add_child(friend)
		move_child(friend, player.get_index() + i + 1)
		friend.remove_from_group("player")
		friend.set_physics_process(false)
		friend.set_process(false)
		friend.set_process_input(false)
		friend.set_process_unhandled_input(false)
		friend.collision_layer = 0
		friend.collision_mask = player.collision_mask
		var collision := friend.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision != null:
			collision.set_deferred("disabled", false)
			collision.scale = Vector2(0.7, 0.7)
		friend.global_position = player.global_position + friend_offsets[i]
		friends.append(friend)


func _player_facing_vector() -> Vector2:
	match str(player.get("current_dir")):
		"up":
			return Vector2.UP
		"down":
			return Vector2.DOWN
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
	return Vector2.DOWN


func _update_friend_animation(friend: CharacterBody2D, movement: Vector2) -> void:
	var sprite := friend.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		return
		
	var moving := movement.length() > 0.01
	var dir: String = str(friend.get("current_dir"))
	
	# Detecta a intenção horizontal real da Lena (funciona mesmo se velocity.x estiver 0)
	var input_x := Input.get_axis("ui_left", "ui_right")
	if is_zero_approx(input_x) and is_instance_valid(player):
		input_x = signf(player.velocity.x)

	if moving:
		# Na diagonal (input_x != 0), prioriza "left"/"right" em vez de "up"/"down"
		# para usar side_walk e espelhar corretamente com flip_h
		if not is_zero_approx(input_x):
			dir = "right" if input_x > 0.0 else "left"
		elif absf(movement.x) > absf(movement.y):
			dir = "right" if movement.x > 0.0 else "left"
		else:
			dir = "down" if movement.y > 0.0 else "up"
		friend.set("current_dir", dir)
	elif is_instance_valid(player):
		if not is_zero_approx(input_x):
			dir = "right" if input_x > 0.0 else "left"
		else:
			dir = str(player.get("current_dir"))
		friend.set("current_dir", dir)

	# Aplica o espelhamento horizontal
	if input_x < -0.01:
		sprite.flip_h = true
	elif input_x > 0.01:
		sprite.flip_h = false
	
	match dir:
		"right":
			sprite.flip_h = false
			sprite.play("side_walk" if moving else "side_idle")
		"left":
			sprite.flip_h = true
			sprite.play("side_walk" if moving else "side_idle")
		"up":
			sprite.flip_h = true
			sprite.play("back_walk" if moving else "back_idle")
		_:
			sprite.flip_h = true
			sprite.play("front_walk" if moving else "front_idle")


func _update_following_friends(delta: float) -> void:
	if not is_instance_valid(player) or friends.is_empty():
		return
	
	var move_speed := float(player.get("speed"))
	
	for i in friends.size():
		var friend := friends[i]
		if not is_instance_valid(friend):
			continue

		var target := player.global_position + friend_offsets[i]
		var distance := friend.global_position.distance_to(target)

		# Resgate anti-travamento: se ficou preso em uma árvore/pedra e a Lena foi longe
		if distance > teleport_rescue_distance:
			friend.global_position = player.global_position
			friend.velocity = Vector2.ZERO
			friend_following[i] = false
			_update_friend_animation(friend, Vector2.ZERO)
			continue

		if not friend_following[i]:
			if distance > follow_start_distance:
				friend_following[i] = true
		else:
			if distance <= follow_stop_distance:
				friend_following[i] = false

		if friend_following[i]:
			var previous_position := friend.global_position
			var dir_to_target := (target - friend.global_position).normalized()
			friend.velocity = dir_to_target * move_speed
			friend.move_and_slide()

			_update_friend_animation(
				friend,
				friend.global_position - previous_position
			)
		else:
			friend.velocity = Vector2.ZERO
			_update_friend_animation(friend, Vector2.ZERO)
	
	#for i in friends.size():
		#var friend := friends[i]
#
		#if not is_instance_valid(friend):
			#continue
#
		#var target = player.global_position + friend_offsets[i]
		#var distance = friend.global_position.distance_to(target)
#
		## Começa a seguir somente quando Lena se afasta.
		#if not friend_following[i]:
			#if distance > follow_start_distance:
				#friend_following[i] = true
#
		## Para quando chega perto da posição desejada.
		#else:
			#if distance <= follow_stop_distance:
				#friend_following[i] = false
#
		#if friend_following[i]:
			#var previous_position = friend.global_position
#
			#friend.global_position = friend.global_position.move_toward(
				#target,
				#float(player.get("speed")) * delta
			#)
#
			#_update_friend_animation(
				#friend,
				#friend.global_position - previous_position
			#)
		#else:
			#_update_friend_animation(friend, Vector2.ZERO)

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


func _physics_process(delta: float) -> void:
	if _transitioning_to_campfire:
		return
	_update_following_friends(delta)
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
		player.velocity = Vector2.ZERO
		player.call("play_anim", 0)
	for friend in friends:
		if is_instance_valid(friend):
			friend.velocity = Vector2.ZERO
			_update_friend_animation(friend, Vector2.ZERO)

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
	fala_label.add_theme_font_override("font", preload("res://assets/fonts/VT323-Regular.ttf"))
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


# Polimento exclusivamente visual do World.
var _fx_bounds: Rect2
var _fx_layer: CanvasLayer
var _fx_hud: Control
var _fx_cells: Array[Vector2] = []
var _fx_objective: Label
var _fx_time := 0.0
var _fx_dust: Array[Vector3] = []
var _fx_last: Dictionary = {}
var _fx_step := 0.0

func _setup_world_polish(bounds: Rect2) -> void:
	_fx_bounds = bounds
	var ground: TileMapLayer = $ground
	var cells := ground.get_used_cells()
	for i in range(0, cells.size(), 4):
		_fx_cells.append(ground.to_global(ground.map_to_local(cells[i])))
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.reset_smoothing()
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 3
	add_child(_fx_layer)
	_fx_hud = Control.new()
	_fx_layer.add_child(_fx_hud)
	_fx_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_hud.draw.connect(_draw_world_hud)
	_fx_objective = Label.new()
	_fx_objective.position = Vector2(22, 54)
	_fx_objective.add_theme_font_size_override("font_size", 14)
	_fx_objective.add_theme_color_override("font_color", Color("d9f5f4"))
	_fx_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_hud.add_child(_fx_objective)
	for actor in [player] + friends:
		var shadow := Polygon2D.new()
		var points := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			points.append(Vector2(cos(a)*9.0, sin(a)*3.0))
		shadow.polygon = points
		shadow.color = Color(0.03, 0.06, 0.08, 0.32)
		shadow.position = Vector2(0, 3)
		shadow.z_index = -1
		actor.add_child(shadow)
		_fx_last[actor] = actor.global_position

func _process(delta: float) -> void:
	if not is_instance_valid(_fx_hud):
		return
	_fx_hud.visible = not (_menu_open or BattleLauncher.in_battle or _transitioning_to_campfire)
	if not _fx_hud.visible:
		return
	_fx_time += delta
	_fx_step += delta
	for i in range(_fx_dust.size()-1, -1, -1):
		var d := _fx_dust[i]
		d.z -= delta
		if d.z <= 0.0:
			_fx_dust.remove_at(i)
		else:
			_fx_dust[i] = d
	if _fx_step >= 0.12:
		_fx_step = 0.0
		for actor in [player] + friends:
			if not is_instance_valid(actor):
				continue
			var pos: Vector2 = actor.global_position
			var last: Vector2 = _fx_last.get(actor, pos)
			if pos.distance_to(last) > 2.0 and pos.distance_to(last) < 40.0:
				_fx_dust.append(Vector3(last.x, last.y+4.0, 0.38))
			_fx_last[actor] = pos
	var remaining := 0
	for enemy in _enemy_queue:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			remaining += 1
	_fx_objective.text = "Objetivo: derrotar inimigos (%d/3)" % (3-remaining) if remaining > 0 else "Objetivo: continue pela floresta"
	_fx_hud.queue_redraw()

func _draw_world_hud() -> void:
	var ui := _fx_hud
	var size := ui.size
	var cyan := Color("35d9df")
	var font := ThemeDB.fallback_font
	var transform := get_viewport().get_canvas_transform()
	# Luz difusa e partículas ambientais, sem alterar a iluminação dos sprites.
	for i in 24:
		var x := fposmod(float(i)*137.7 + sin(_fx_time*0.35+i)*18.0, maxf(size.x,1.0))
		var y := fposmod(float(i)*83.3 - _fx_time*4.0, maxf(size.y,1.0))
		var a := 0.18 + 0.18*sin(_fx_time*1.5+i)
		ui.draw_circle(Vector2(x,y), 4.0, Color(0.65,0.94,0.62,a*0.15))
		ui.draw_rect(Rect2(x,y,2,2), Color(0.8,1.0,0.65,a))
	for d in _fx_dust:
		var pos := transform * Vector2(d.x,d.y)
		ui.draw_rect(Rect2(pos+Vector2(-3,0),Vector2(4,3)), Color(0.78,0.7,0.48,d.z*0.7))
	# Painel e minimapa com coordenadas reais do mapa.
	ui.draw_rect(Rect2(12,12,300,68), Color(0.035,0.07,0.12,0.88))
	ui.draw_line(Vector2(12,12),Vector2(312,12),cyan,2.0)
	ui.draw_string(font,Vector2(22,32),"CRAFTING ANARCHY",HORIZONTAL_ALIGNMENT_LEFT,-1,16,cyan)
	ui.draw_string(font,Vector2(22,49),"SETOR // FLORESTA",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
	var map := Rect2(size.x-152,12,140,92)
	ui.draw_rect(map,Color(0.035,0.07,0.12,0.9))
	ui.draw_rect(map,cyan,false,1.0)
	var inner := map.grow(-9.0)
	for i in range(1,5):
		var x := inner.position.x + inner.size.x*i/5.0
		ui.draw_line(Vector2(x,inner.position.y),Vector2(x,inner.end.y),Color(0.2,0.5,0.5,0.2))
	for wp in _fx_cells:
		ui.draw_rect(Rect2(_fx_map_point(wp,inner),Vector2(2,2)),Color(0.22,0.48,0.40,0.55))
	for enemy in _enemy_queue:
		if is_instance_valid(enemy) and enemy.visible and not enemy.is_queued_for_deletion():
			ui.draw_circle(_fx_map_point(enemy.global_position,inner),3.0,Color("ff536e"))
	ui.draw_circle(_fx_map_point(player.global_position,inner),3.5,cyan)
	ui.draw_string(font,Vector2(18,size.y-18),"TAB // GRUPO",HORIZONTAL_ALIGNMENT_LEFT,-1,13,cyan)
	for corner in [Vector2(5,5),Vector2(size.x-5,5),Vector2(5,size.y-5),size-Vector2(5,5)]:
		var sx := 1.0 if corner.x < size.x/2.0 else -1.0
		var sy := 1.0 if corner.y < size.y/2.0 else -1.0
		ui.draw_line(corner,corner+Vector2(16*sx,0),cyan,1.0)
		ui.draw_line(corner,corner+Vector2(0,16*sy),cyan,1.0)

func _fx_map_point(pos: Vector2, rect: Rect2) -> Vector2:
	var uv := (pos-_fx_bounds.position)/_fx_bounds.size
	return rect.position + uv.clamp(Vector2.ZERO,Vector2.ONE)*rect.size
