extends Sprite2D

@export var velocidade: float = 20.0 # Positivo = direita, Negativo = esquerda
@export var x_retorno: float = -200.0 # Onde ela reaparece depois de sair da tela
@export var x_limite: float = 1500.0  # Ponto onde ela some e volta pro x_retorno

func _process(delta: float) -> void:
	position.x += velocidade * delta
	
	# Indo para a direita
	if velocidade > 0 and position.x > x_limite:
		position.x = x_retorno
		
	# Indo para a esquerda
	elif velocidade < 0 and position.x < x_limite:
		position.x = x_retorno
