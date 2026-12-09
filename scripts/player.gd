extends CharacterBody2D

@export var speed := 180.0
@export var escala_sprite := Vector2(1.0, 1.0)
## Pasta do personagem no pacote de sprites: 1, 3, 11 ou 12.
@export_enum("1", "3", "11", "12") var sprite_folder: String = "12"

@export var companion_sprite_path := ""

var current_dir := "down"

func _ready() -> void:
	_setup_townsperson_frames()
	$AnimatedSprite2D.scale = escala_sprite
	$AnimatedSprite2D.play("front_idle")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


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

	if dir == "right":
		anim.flip_h = false
		anim.play("side_walk" if movement == 1 else "side_idle")
	elif dir == "left":
		anim.flip_h = true
		anim.play("side_walk" if movement == 1 else "side_idle")
	elif dir == "down":
		anim.flip_h = false
		anim.play("front_walk" if movement == 1 else "front_idle")
	else:
		anim.flip_h = false
		anim.play("back_walk" if movement == 1 else "back_idle")
