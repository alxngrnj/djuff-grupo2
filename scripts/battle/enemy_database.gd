class_name EnemyDatabase
extends RefCounted
## Catálogo de inimigos. Para criar um inimigo novo, adicione uma linha em _build().

static var _enemies: Dictionary = {}


static func get_enemy(id: String) -> EnemyData:
	if _enemies.is_empty():
		_build()
	if _enemies.has(id):
		return _enemies[id]
	push_warning("Inimigo desconhecido: %s (usando slime)" % id)
	return _enemies["slime"]


static func _add(id: String, display_name: String, hp: int, attack: int, defense: int,
		windup: float, tint: Color, sprite_scale: float) -> void:
	var e := EnemyData.new()
	e.id = id
	e.display_name = display_name
	e.max_hp = hp
	e.attack = attack
	e.defense = defense
	e.windup = windup
	e.tint = tint
	e.sprite_scale = sprite_scale
	_enemies[id] = e


## Pasta com as folhas dos monstros (00.png ... 10.png).
const MONSTER_DIR := "res://assets/monstros/"


## Cria um monstro dos assets "Topdown Monsters" (quadros de 80x80).
## Cria um monstro dos assets "Topdown Monsters" (quadros de 80x80).
static func _add_monster(index: int, display_name: String, hp: int, attack: int,
		defense: int, windup: float) -> void:
	var e := EnemyData.new()
	e.id = "monstro_%02d" % index
	e.display_name = display_name
	e.max_hp = hp
	e.attack = attack
	e.defense = defense
	e.windup = windup
	e.tint = Color.WHITE
	e.sprite_scale = 0.84
	e.sheet_path = MONSTER_DIR + "%02d.png" % index
	e.frame_size = 80
	e.sprite_offset_y = -28.0
	e.head_height = 50.0
	_enemies[e.id] = e


static func _build() -> void:
	_add("slime", "Slime", 5, 2, 0, 0.7, Color.WHITE, 1.18)
	_add("slime_red", "Slime Vermelho", 8, 3, 0, 0.55, Color(1.0, 0.55, 0.55), 1.42)
	# Monstros (ajuste vida / ataque / defesa / tempo de preparo à vontade)
	_add_monster(0, "Fera Cinzenta", 7, 3, 0, 0.6)
	_add_monster(1, "Demônio Marrom", 10, 4, 1, 0.55)
	_add_monster(2, "Ogro Verde", 12, 3, 1, 0.8)
	_add_monster(3, "Goblin Zumbi", 5, 2, 0, 0.7)
	_add_monster(4, "Demônio Rosa", 9, 3, 0, 0.55)
	_add_monster(5, "Ave Laranja", 6, 2, 0, 0.65)
	_add_monster(6, "Aventureiro Ruivo", 6, 2, 0, 0.65)
	_add_monster(7, "Lagarto Azul", 8, 3, 0, 0.6)
	_add_monster(8, "Homem-Pássaro", 6, 3, 0, 0.6)
	_add_monster(9, "Demônio Vermelho", 11, 4, 1, 0.5)
	_add_monster(10, "Guerreiro Pálido", 9, 3, 1, 0.6)

	# Variantes exclusivas do encontro final; preservam os atributos originais.
	var large: EnemyData = _enemies["monstro_02"].duplicate()
	large.id = "ogro_final_grande"
	large.sprite_scale = 1.12
	_enemies[large.id] = large
	var small: EnemyData = _enemies["monstro_03"].duplicate()
	small.id = "ogro_final_pequeno"
	small.display_name = "Ogro Verde Pequeno"
	small.sheet_path = MONSTER_DIR + "02.png"
	small.sprite_scale = 0.78
	_enemies[small.id] = small
