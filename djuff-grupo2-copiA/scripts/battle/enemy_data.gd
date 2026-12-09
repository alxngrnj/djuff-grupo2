class_name EnemyData
extends Resource
## Dados de um tipo de inimigo.

@export var id: String = ""
@export var display_name: String = ""
@export var max_hp: int = 5
@export var attack: int = 2
@export var defense: int = 0
## Tempo de "preparacao" antes do ataque (o "!" aparece aqui).
@export var windup: float = 0.7
@export var tint: Color = Color.WHITE
@export var sprite_scale: float = 1.0
## Folha de sprites do monstro (vazio = usa o slime padrão). As animações são lidas
## no layout dos monstros "Topdown Monsters" (quadros de 80x80).
@export var sheet_path: String = ""
## Tamanho de cada quadro da folha (só vale com sheet_path).
@export var frame_size: int = 32
## Deslocamento vertical do sprite para os pés ficarem no chão.
@export var sprite_offset_y: float = -8.0
## Altura da cabeça (antes de multiplicar por sprite_scale): posiciona barra de vida, alertas e cursor.
@export var head_height: float = 12.0
## Marque se a arte original olha para a ESQUERDA.
@export var face_left: bool = false
