extends CharacterBody2D

@export var speed := 180.0
@export var escala_sprite := Vector2(1.0, 1.0)
## Pasta do personagem no pacote de sprites: 1, 3, 11 ou 12.
@export_enum("1", "3", "11", "12") var sprite_folder: String = "12"

@export var companion_sprite_path := ""

var current_dir := "down"

@onready var audio_passos: AudioStreamPlayer2D = $AudioPassos
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

var sons_terreno: Dictionary = {
	"grama": preload("res://assets/sfx/passo_grama.wav"),
	"terra": preload("res://assets/sfx/passo_terra.wav"),
	"pedra": preload("res://assets/sfx/passo_pedra.wav")
}

const FRAMES_PISADA: Array[int] = [2, 5]

func _ready() -> void:
	_setup_townsperson_frames()
	$AnimatedSprite2D.scale = escala_sprite
	$AnimatedSprite2D.play("front_idle")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Conecta o sinal de troca de frame do AnimatedSprite2D
	anim_sprite.frame_changed.connect(_on_animated_sprite_frame_changed)


func _setup_townsperson_frames() -> void:
	var base_path := "res://assets/townspeople/%s/" % sprite_folder
	if not companion_sprite_path.is_empty():
		base_path = companion_sprite_path
	var idle_texture := load(base_path + "Idle.png") as Texture2D
	var walk_texture := load(base_path + "Walk.png") as Texture2D
	if idle_texture == null or walk_texture == null:
		push_warning("Sprites do personagem não encontrados em: " + base_path)
		return

	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	_add_animation_frames(frames, "front_idle", idle_texture, true, 6.0)
	_add_animation_frames(frames, "back_idle", idle_texture, true, 6.0)
	_add_animation_frames(frames, "side_idle", idle_texture, true, 6.0)
	_add_animation_frames(frames, "front_walk", walk_texture, true, 10.0)
	_add_animation_frames(frames, "back_walk", walk_texture, true, 10.0)
	_add_animation_frames(frames, "side_walk", walk_texture, true, 10.0)
	$AnimatedSprite2D.sprite_frames = frames


func _add_animation_frames(frames: SpriteFrames, animation_name: String,
		texture: Texture2D, looping: bool, fps: float) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_loop(animation_name, looping)
	frames.set_animation_speed(animation_name, fps)
	var frame_count := int(texture.get_width() / 48)
	for i in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * 48, 0, 48, 48)
		frames.add_frame(animation_name, atlas)


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		velocity = Vector2.ZERO
		return

	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = direction * speed
	if direction != Vector2.ZERO:
		_update_direction(direction)
		play_anim(1)
	else:
		play_anim(0)
	move_and_slide()


func _update_direction(direction: Vector2) -> void:
	if abs(direction.x) > abs(direction.y):
		current_dir = "right" if direction.x > 0 else "left"
	else:
		current_dir = "down" if direction.y > 0 else "up"


func play_anim(movement: int) -> void:
	var dir := current_dir
	var anim: AnimatedSprite2D = $AnimatedSprite2D

	if velocity.x < 0.0:
			anim.flip_h = true
	elif velocity.x > 0.0:
		anim.flip_h = false

	if dir == "right" or dir == "left":
		anim.play("side_walk" if movement == 1 else "side_idle")
	elif dir == "down":
		anim.play("front_walk" if movement == 1 else "front_idle")
	else:
		anim.play("back_walk" if movement == 1 else "back_idle")

func _on_animated_sprite_frame_changed() -> void:
	# Toca o som apenas nas animações "side_walk", "front_walk" ou "back_walk"
	if anim_sprite.animation.ends_with("_walk") and anim_sprite.frame in FRAMES_PISADA:
		tocar_som_passo()


## Função principal: chame esta função nos frames de pisada da animação
func tocar_som_passo() -> void:
	if not audio_passos:
		return
		
	if not is_in_group("player"):
		return
		
	var terreno: String = _detectar_terreno_atual()
	if terreno != "" and sons_terreno.has(terreno):
		audio_passos.stream = sons_terreno[terreno]
		audio_passos.pitch_scale = randf_range(0.9, 1.1)
		audio_passos.play()


## Função auxiliar: verifica os TileMapLayers de cima para baixo e retorna o terreno
func _detectar_terreno_atual() -> String:
	var layers := get_tree().get_nodes_in_group("chao_andavel")
	layers.reverse() # Garante que o layer desenhado mais por cima seja checado primeiro
	
	# Dica: se tiver um Marker2D nos pés do player, troque global_position por $MarkerPes.global_position
	var pos_pe: Vector2 = global_position
	
	for node in layers:
		if node is TileMapLayer:
			var coord: Vector2i = node.local_to_map(node.to_local(pos_pe))
			var tile_data: TileData = node.get_cell_tile_data(coord)
			
			if tile_data:
				var terreno: String = tile_data.get_custom_data("terreno")
				if terreno != "":
					return terreno
					
	return ""
