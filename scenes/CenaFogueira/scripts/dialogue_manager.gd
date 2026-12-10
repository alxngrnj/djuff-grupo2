extends CanvasLayer
class_name DialogueManager

signal dialogue_finished

@onready var dialogue_box: Control = $DialogueBox
@onready var dialogue_text: Label = $DialogueBox/DialogueText
@onready var name_text: Label = $DialogueBox/NameText
@onready var audio_avancar: AudioStreamPlayer = get_node_or_null("AudioAvancar")

var dialogue_lines: Array = []
var current_line_index: int = 0 #indica o dialogo atual
var is_dialogue_active: bool = false 
var is_interaction_active: bool = false


func _ready() -> void:
	#caixa de texto invisível de inicio.
	if dialogue_box:
		dialogue_box.visible = false 
	if audio_avancar:
		audio_avancar.process_mode = Node.PROCESS_MODE_ALWAYS

func start_dialogue(lines: Array) -> void: #recebe as falas
	#caso a lista de falas estiver vazia, sai
	if lines.is_empty():
		return
	
	dialogue_lines = lines
	current_line_index = 0
	is_dialogue_active = true
	
	dialogue_box.visible = true #caixa de texto aparece
	get_tree().paused = true #pausa o jogo enquanto o dialogo acontece
	
	_atualizar_fala() 


func show_interaction(title: String, message: String) -> void:
	dialogue_lines.clear()
	current_line_index = 0
	is_dialogue_active = false
	is_interaction_active = true
	name_text.text = title.to_upper()
	dialogue_text.text = message.to_upper()
	dialogue_text.lines_skipped = 0
	dialogue_box.visible = true
	get_tree().paused = true


func update_interaction(title: String, message: String) -> void:
	if not is_interaction_active:
		return
	name_text.text = title.to_upper()
	dialogue_text.text = message.to_upper()
	dialogue_text.lines_skipped = 0


func close_interaction() -> void:
	if not is_interaction_active:
		return
	is_interaction_active = false
	dialogue_box.visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if is_interaction_active:
		return
	if not is_dialogue_active:
		return

	var should_advance := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		should_advance = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		should_advance = true

	if should_advance:
		get_viewport().set_input_as_handled()
		advance_dialogue()


func advance_dialogue():
	### Paginacao
	var total_linhas: int = dialogue_text.get_line_count()
	var limite_por_pagina: int = dialogue_text.get_visible_line_count()

	if limite_por_pagina <= 0:
		return
		
	if audio_avancar:
		audio_avancar.play()
	
	# Verifica se o texto atual ainda tem linhas para serem mostradas
	if dialogue_text.lines_skipped + limite_por_pagina < total_linhas:
		dialogue_text.lines_skipped += limite_por_pagina
		
	else: 
		# Se a fala atual ja foi toda lida, verifica se ainda existem mais falas no array de dialogos
		if current_line_index < dialogue_lines.size() - 1:
			current_line_index += 1
			_atualizar_fala()
		
		else:
			# Chegou ao fim de todas as falas, fecha a caixa e despausa o jogo
			_encerrar_fala()


func _atualizar_fala() -> void:
	# Pega o dicionario com os dados da fala atual (nome e texto) baseado no índice
	var fala_atual = dialogue_lines[current_line_index]
	# Atualiza o Label do nome do personagem no jogo
	name_text.text = str(fala_atual["nome"]).to_upper()
	# Atualiza o Label com o texto do dialogo
	dialogue_text.text = str(fala_atual["texto"]).to_upper()
	# Reseta para comecar a ler a nova fala
	dialogue_text.lines_skipped = 0


func _encerrar_fala() -> void:
	#dialogo nao esta ativo
	is_dialogue_active = false 
	dialogue_box.visible = false #caixa de texto desaparece
	get_tree().paused = false #despausa o jogo
	dialogue_finished.emit()
