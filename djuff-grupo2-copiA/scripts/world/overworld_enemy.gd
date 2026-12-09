extends Area2D
## Inimigo no mundo: ao tocar o jogador, inicia a batalha.
## Se o jogador vencer, o inimigo some do mundo.
##
## Arraste scenes/world/overworld_enemy.tscn para qualquer mapa e, no Inspetor,
## edite `enemy_ids` para escolher quem aparece na batalha
## (ids em scripts/battle/enemy_database.gd).

@export var enemy_ids: Array[String] = ["slime", "slime_red"]

signal defeated

## Distância (em pixels) em que o inimigo percebe o jogador e começa a persegui-lo.
@export var detect_radius: float = 90.0
## Velocidade da perseguição (pixels por segundo).
@export var chase_speed: float = 45.0
## Tempo de "susto" (aparece um "!") antes de começar a perseguir: é o seu tempo de reação.
@export var alert_time: float = 0.7

var _triggered: bool = false
var _player: Node2D = null
var _sprite: AnimatedSprite2D = null
var _alert_label: Label = null
var _art_faces_left: bool = false
var _alert_left: float = 0.0
var _alerted: bool = false


func _ready() -> void:
	_build_sprite()
	body_entered.connect(_on_body_entered)


func _build_sprite() -> void:
	var data: EnemyData = null
	if not enemy_ids.is_empty():
		data = EnemyDatabase.get_enemy(enemy_ids[0])
	var sprite := AnimatedSprite2D.new()
	var head_top: float = 12.0
	if data != null and data.sheet_path != "":
		# Monstro: mesma folha da batalha (linha 0 = parado, linha 1 = andando).
		var sheet: Texture2D = load(data.sheet_path)
		sprite.sprite_frames = SpriteSheet.build_frames(sheet, data.frame_size, {
			"idle": [0, 6, 6.0, true],
			"walk": [1, 8, 10.0, true],
		})
		sprite.offset = Vector2(0.0, data.sprite_offset_y)
		sprite.scale = Vector2(data.sprite_scale, data.sprite_scale)
		_art_faces_left = data.face_left
		head_top = data.head_height * data.sprite_scale
	else:
		var texture: Texture2D = load("res://assets/mystic_woods_free_2.2/sprites/characters/slime.png")
		sprite.sprite_frames = SpriteSheet.build_frames(texture, 32, {"idle": [0, 4, 6.0, true]})
		sprite.offset = Vector2(0.0, -8.0)
	add_child(sprite)
	sprite.play("idle")
	_sprite = sprite

	_alert_label = Label.new()
	_alert_label.text = "!"
	_alert_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	_alert_label.add_theme_font_size_override("font_size", 18)
	_alert_label.position = Vector2(-4.0, -(head_top + 30.0))
	_alert_label.visible = false
	add_child(_alert_label)


## Troca a animação só se ela existir e ainda não estiver tocando.
func _play(anim_name: String) -> void:
	if _sprite == null or not _sprite.sprite_frames.has_animation(anim_name):
		return
	if _sprite.animation != anim_name:
		_sprite.play(anim_name)


func _physics_process(delta: float) -> void:
	if _triggered or BattleLauncher.in_battle:
		return
	if not is_instance_valid(_player):
		_player = _find_player()
		if _player == null:
			return
	var to_player: Vector2 = _player.global_position - global_position
	var dist: float = to_player.length()
	# Jogador longe: o inimigo fica parado.
	if dist > detect_radius:
		_alerted = false
		_alert_label.visible = false
		_play("idle")
		return
	if _sprite != null:
		_sprite.flip_h = (to_player.x < 0.0) != _art_faces_left
	# Jogador perto: primeiro o inimigo se assusta ("!"), depois ataca.
	if not _alerted:
		_alerted = true
		_alert_left = alert_time
		_alert_label.visible = true
	if _alert_left > 0.0:
		_alert_left -= delta
		_play("idle")
		return
	_alert_label.visible = false
	_play("walk")
	if dist > 1.0:
		global_position += to_player / dist * chase_speed * delta


func _find_player() -> Node2D:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null and get_parent() != null:
		p = get_parent().get_node_or_null("player") as Node2D
	return p


func _on_body_entered(body: Node2D) -> void:
	if _triggered or BattleLauncher.in_battle:
		return
	if not (body is CharacterBody2D):
		return
	_triggered = true
	_start_battle.call_deferred() # fora do callback de física

## Multiplicador de vida dos inimigos desta batalha (2.0 = o dobro de vida).
@export var hp_multiplier: float = 1.0
## Defesa extra: cada ponto tira 1 de dano dos seus golpes (o dano mínimo continua sendo 1).
@export var defense_bonus: int = 0
## Item que o inimigo deixa ao ser derrotado (ids em PlayerData.ITEM_NAMES). Vazio = nada.
@export var drop_item_id: String = "gosma_slime"
## Quantidade do item.
@export var drop_amount: int = 1

func _start_battle() -> void:
	var encounter := BattleEncounter.new()
	encounter.enemy_ids.assign(enemy_ids)
	encounter.set_meta("hp_mult", hp_multiplier)
	encounter.set_meta("defense_bonus", defense_bonus)
	var result: String = await BattleLauncher.start_battle(encounter)
	if result == "victory":
		if drop_item_id != "":
			PlayerData.add_item(drop_item_id, drop_amount)
			_show_pickup("Item coletado: %s x%d" % [PlayerData.item_name(drop_item_id), drop_amount])
		defeated.emit()
		queue_free()
	else:
		_triggered = false


## Aviso na tela ("Item coletado: ...") que some sozinho. Fica na raiz para
## continuar existindo depois que o inimigo for removido do mapa.
func _show_pickup(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 28.0
	layer.add_child(label)
	get_tree().root.add_child(layer)
	var tween := label.create_tween()
	tween.tween_interval(1.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(layer.queue_free)
