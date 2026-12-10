extends Node

@onready var anim_bonfire = $Background/Objects/Fogueira
@onready var anim_characters = $Characters/SpriteTemp1

@onready var dialogue_manager = $DialogueManager
@onready var options_panel: LabOptionsPanel = $LabOptionsPanel
@onready var encerrar_cena: Label = $Botoes/EncerrarCena

@onready var botoes = $Botoes
@onready var input_p1: Sprite2D = $Botoes/P1/SpriteInputP1
@onready var input_p2: Sprite2D = $Botoes/P2/SpriteInputP2
@onready var input_p3: Sprite2D = $Botoes/P3/SpriteInputP3

@onready var camera = $Camera2D
@onready var fade_rect = $Camera2D/FadeLayer/TelaPretaInicioDaCena
@onready var luz = $LuzFogueira1

#@onready var som_ambiente: AudioStreamPlayer = $SomAmbiente

var escala_original: float = 1.0

# Trava os comandos do jogador ate a transicao inicial terminar
var intro_concluida: bool = false

var personagens_conversados: Array[String] = []
var transicionando: bool = false
var em_conversas: bool = false
var dialogo_grupo_iniciado: bool = false
var aguardando_conversa_grupo: bool = false

var base_energy: float = 1.0 # Ajuste para a forca base da sua luz
var noise = FastNoiseLite.new()
var time_passed: float = 0.0

var final_id: int = 1
var final_choice_container: VBoxContainer
var vertice_choice_button: Button
var aurora_choice_button: Button
var conversar_mais_button: Button
var confirmando_entrega_vertice: bool = false


func _ready() -> void:
	MusicPlayer.stop_music()
	MusicPlayer.stream = preload("res://assets/audio/fogueira.ogg")
	MusicPlayer.start_music()
	
	# Escala 1.0 nessa cena
	escala_original = get_window().content_scale_factor
	get_window().content_scale_factor = 1.0

	anim_bonfire.play("bonfire")
	anim_characters.play("default")
	noise.frequency = 0.1 # Velocidade da tremulacao da fogueira
	
	# Garante que o antigo menu de escolhas fique oculto caso ainda exista na cena
	var opcoes_final = get_node_or_null("Botoes/OpcoesFinal")
	if opcoes_final:
		opcoes_final.visible = false
	
	show_buttons(true)
	_configure_final_choice_buttons()
	
	fade_rect.color.a = 1.0 # Tela preta
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE # Impede o fade de bloquear cliques
	
	# Guarda o volume definido no Inspector e inicia o som bem baixo
	#var volume_alvo: float = 0.0
	#if som_ambiente:
		#volume_alvo = som_ambiente.volume_db
		#som_ambiente.volume_db = -40.0
	
	camera.position = Vector2(0, -300) # Camera do jogo comeca mostrando o ceu aqui
	camera.zoom = Vector2(1, 1) # Camera mais "aberta" no inicio
	
	botoes.modulate.a = 0.0
	
	var tween = create_tween()
	
	tween.tween_property(fade_rect, "color:a", 0.0, 3.0) #tela preta comeca a sumir
	
	#if som_ambiente:
		#tween.parallel().tween_property(som_ambiente, "volume_db", volume_alvo, 3.0)
		
	# Inicia o movimento para baixo da camera
	tween.tween_property(camera, "position", Vector2(0, 100), 3.5)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN_OUT)
		
	# Muda o zoom de 1 para 1.5 (camera mais fechada nos personagens)
	tween.parallel().tween_property(camera, "zoom", Vector2(1.5, 1.5), 3.5)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN_OUT)
		
	#botoes aparecem
	tween.finished.connect(_show_campfire_prompt)


func _process(_delta: float) -> void:
	# Verifica se esta acontecendo um dialogo; se nao, volta a mostrar os botoes na tela.
	if em_conversas and not dialogue_manager.is_dialogue_active:
		em_conversas = false
		if personagens_conversados.size() == 3:
			if not dialogo_grupo_iniciado:
				dialogo_grupo_iniciado = true
				aguardando_conversa_grupo = true
				_iniciar_conversa_com_todos_apos_pausa()
			elif not aguardando_conversa_grupo:
				encerrar_fogueira()
		else:
			show_buttons(true)
		
	time_passed += _delta * 60.0
	# Variacao na luz da fogueira
	luz.energy = base_energy + (noise.get_noise_1d(time_passed) * 0.2)


func _unhandled_input(event: InputEvent) -> void:
	# Bloqueia inputs durante a transicao inicial, dialogos ou saída da cena
	if not intro_concluida or aguardando_conversa_grupo or dialogue_manager.is_dialogue_active or dialogue_manager.is_interaction_active or options_panel.dialogue_box.visible or transicionando:
		return

	# Verifica se o evento e uma tecla do teclado sendo pressionada
	if event is InputEventKey and event.pressed:
		# A chama o P1
		if event.keycode == KEY_A:
			inicializar_conversas("Kai")
			
		# S chama o P2
		elif event.keycode == KEY_S:
			inicializar_conversas("Bram")
			
		# D chama o P3
		elif event.keycode == KEY_D:
			inicializar_conversas("Astra")
			
		# encerra a cena se clicar ENTER
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			encerrar_fogueira()


func _show_campfire_prompt() -> void:
	var prompt_layer := CanvasLayer.new()
	prompt_layer.layer = 2
	add_child(prompt_layer)

	var prompt_root := Control.new()
	prompt_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_layer.add_child(prompt_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_root.add_child(center)

	var prompt := Label.new()
	prompt.text = "Aperte [ENTER] para entregar o Nucleo, ou converse com seus amigos antes!"
	prompt.custom_minimum_size = Vector2(1000, 60)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", 28)
	prompt.modulate.a = 0.0
	center.add_child(prompt)

	var prompt_tween := create_tween()
	prompt_tween.tween_property(prompt, "modulate:a", 1.0, 0.25)
	prompt_tween.tween_interval(1.5)
	prompt_tween.tween_property(prompt, "modulate:a", 0.0, 0.25)
	prompt_tween.finished.connect(_on_campfire_prompt_finished.bind(prompt_layer))


func _on_campfire_prompt_finished(prompt_layer: CanvasLayer) -> void:
	prompt_layer.queue_free()
	show_buttons(true, true)


func _configure_final_choice_buttons() -> void:
	final_choice_container = options_panel.computer_navigation
	final_choice_container.hide()

	vertice_choice_button = options_panel.quest_button
	vertice_choice_button.text = "Entregar a Vertice"
	vertice_choice_button.pressed.connect(_choose_final.bind(1))

	aurora_choice_button = options_panel.contacts_button
	aurora_choice_button.text = "Entregar a Aurora"
	aurora_choice_button.pressed.connect(_on_secondary_final_choice)

	conversar_mais_button = options_panel.computer_back_button
	conversar_mais_button.reparent(final_choice_container)
	conversar_mais_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conversar_mais_button.text = "Conversar mais"
	conversar_mais_button.pressed.connect(_continue_talking)


func _iniciar_conversa_com_todos_apos_pausa() -> void:
	await get_tree().create_timer(1.0, false).timeout
	if transicionando or not aguardando_conversa_grupo:
		return

	aguardando_conversa_grupo = false
	inicializar_conversa_com_todos()


func inicializar_conversas(id_personagem: String) -> void:
	# Evita contar o mesmo personagem mais de uma vez na lista de personagens conversados
	if id_personagem in ["Kai", "Bram", "Astra"] and not id_personagem in personagens_conversados:
		personagens_conversados.append(id_personagem)
		
	em_conversas = true
	# Esconde os botoes enquanto um dialogo acontece
	show_buttons(false)
	
	var falas: Array = []
	
	match id_personagem:
		"Kai":
			falas = [
				{"nome": "KAI", "texto": "Se veio perguntar o que eu acho, a resposta e: nao gosto do que a gente ta fazendo."},
				{"nome": "LENA", "texto": "Eu nem falei nada ainda, Kai!"},
				{"nome": "KAI", "texto": "Mas voce fez uma cara... A de \"preciso conversar com o Kai\"."},
				{"nome": "LENA", "texto": "...Ta. Voce nao confia na Vertice, ne? O que voce faria no meu lugar? A gente entrega pra Aurora?"},
				{"nome": "KAI", "texto": "Ano passado eu peguei um contrato de escolta. Coisa simples... Levar um comerciante e a carga dele ate a cidade vizinha. No meio do caminho, a Aurora parou a gente."},
				{"nome": "KAI", "texto": "Disseram que a carga era \"do movimento\" e levaram tudo. Quebraram o braco do comerciante e foram embora. Eu carreguei ele o resto do caminho... E ele perdeu o braco depois. Infeccao."},
				{"nome": "KAI", "texto": "Eles sao so mais uma gangue, Lena. Um bando de truculentos com uma bandeira bonita. Por mim, a gente entrega logo e da no pe antes que eles sumam com a gente. Pra quem, eu nao sei. Torco pra nao dar problema."},
				{"nome": "KAI", "texto": "...So nao me pede pra fazer isso feliz. Trabalhinho fedido, esse."},
				{"nome": "LENA", "texto": "Mas... Talvez ainda seja melhor do que deixar com a Vertice, ne..."},
				{"nome": "KAI", "texto": "Talvez. Nao sei. Eles pediram isso pra voce, ne? Conta comigo pro que voce decidir fazer, so nao me pede pra decidir quem e menos furada."}
			]
		"Bram":
			falas = [
				{"nome": "LENA", "texto": "Bram... Posso perguntar uma coisa?"},
				{"nome": "BRAM", "texto": "Opa, senta aí Lena. Sou todo ouvidos."},
				{"nome": "LENA", "texto": "O que voce acha da Vertice?"},
				{"nome": "BRAM", "texto": "...Olha. Meu pai era defensor dos muros."},
				{"nome": "BRAM", "texto": "Ele trabalhou com a Vertice uma vez, antes de eu nascer. Nunca me contou os detalhes. Ele so me disse uma coisa: \"quando a Vertice fala em inovacao, conte quantas pessoas vao perder alguma coisa\"."},
				{"nome": "LENA", "texto": "...Perder o que?"},
				{"nome": "BRAM", "texto": "O que eles decidirem que e necessario."},
				{"nome": "BRAM", "texto": "A Vertice nao controla a cidade por acaso, Lena. Eles controlam a infraestrutura. A energia, a agua, os portoes. Quem controla isso controla quem entra e quem sai. Quem tem luz e quem nao tem."},
				{"nome": "BRAM", "texto": "Se eles querem esse Nucleo, e porque ele da mais poder pra eles. Nao e pra \"inovar\", e pra controlar mais alguma coisa."},
				{"nome": "LENA", "texto": "E a Aurora?"},
				{"nome": "BRAM", "texto": "A Aurora quer tirar a Vertice do poder. Isso eu entendo... Mas eles tambem sao um grupo armado, e grupo armado com poder faz o que quer. Nao importa a bandeira."},
				{"nome": "LENA", "texto": "Entao nenhum dos dois presta?"},
				{"nome": "BRAM", "texto": "Nao foi isso que eu disse. Eu disse que os dois sao perigosos... Nao que sao iguais. Se um deles quer poder e o outro quer dar condicao pra quem ta na sarjeta sobreviver, eu vou estar sempre do lado de quem ta na sarjeta."},
				{"nome": "BRAM", "texto": "Mas a decisao nao e minha. e sua. Eu so quero que voce saiba o que esta escolhendo."},
				{"nome": "LENA", "texto": "...E se eu escolher errado?"},
				{"nome": "BRAM", "texto": "Aí a gente resolve junto."}
			]
		"Astra":
			falas = [
				{"nome": "LENA", "texto": "Astra? Posso perguntar uma coisa?"},
				{"nome": "ASTRA", "texto": "Pode, so me da um segundo pra eu terminar de organizar umas estatísticas... Claro que iam me mandar mensagem pedindo coisa pro trabalho enquanto eu nao to perto do computador, ne, ai ai..."},
				{"nome": "ASTRA", "texto": "Pronto. Pergunta."},
				{"nome": "LENA", "texto": "Aqui, da uma olhada nas notas que eu peguei no arquivo da Tia Harmony... O que e o Nucleo? O que ele faz?"},
				{"nome": "ASTRA", "texto": "Ah, agora voce me perguntou a coisa certa! Ele, bem, ancora. e o nome, ne, obvio, mas as pessoas nao entendem o que \"ancorar\" significa nesse contexto. Nao e segurar nada, e fixar uma coisa num lugar que ela nao devia estar."},
				{"nome": "LENA", "texto": "Hum... Eu nao sei se entendi...?"},
				{"nome": "ASTRA", "texto": "Magia nao fica parada, Lena. Ela flui, sempre fluiu. Os portais antigos funcionavam porque tinham pontos fixos que seguravam a passagem aberta. Sem ancora, o portal se fecha. Com ancora, ele fica aberto."},
				{"nome": "ASTRA", "texto": "Esse Nucleo e uma ancora. Quem tiver ele pode abrir portais... Plural."},
				{"nome": "ASTRA", "texto": "O que a Vertice quer com isso e obvio. Portais controlados por eles. Entrada e saída de qualquer lugar. Logística, transporte... talvez exercito."},
				{"nome": "ASTRA", "texto": "Nao e inovacao, e logística militar."},
				{"nome": "LENA", "texto": "E se... A gente desse o Nucleo pra Aurora?"},
				{"nome": "ASTRA", "texto": "Ah... A Aurora quer tirar isso da Vertice. otimo, mas se eles conseguirem... Pra mim, eles viram a Vertice. Eu apostaria com forca nisso."},
				{"nome": "ASTRA", "texto": "Quem tem o Nucleo controla os portais. Quem controla os portais controla quem entra e quem sai. Quem controla isso controla tudo, nao importa quantos panfletinhos bonitos eles espalhem."},
				{"nome": "ASTRA", "texto": "O problema nao e quem tem. Entao, por mim... Eu nao sei se faz diferenca."},
				{"nome": "LENA", "texto": "Eu nao sei se isso faz eu me sentir melhor..."},
				{"nome": "ASTRA", "texto": "Ah, querida, voce perguntou e eu respondi. Isso e dado so, analise pura... Mas eu nao te invejo nao, isso voce pode ter certeza."}
			]

	#chama a funcao de iniciar o dialogo em dialogue_manager.gd
	dialogue_manager.start_dialogue(falas)

func inicializar_conversa_com_todos() -> void:
	em_conversas = true
	show_buttons(false)
	dialogue_manager.start_dialogue([
		{"nome": "KAI", "texto": "E aí... Decidiu?"},
		{"nome": "LENA", "texto": "Nao…"},
		{"nome": "BRAM", "texto": "Ninguem aqui vai decidir por voce, Lena. Mas a gente ja falou bastante, so falta voce juntar as pecas."},
		{"nome": "LENA", "texto": "Ai..."},
		{"nome": "ASTRA", "texto": "Posso falar uma coisa? Sobre o Nucleo, no caso… Eu acho que voce nao considerou uma opcao."},
		{"nome": "KAI", "texto": "E tem mais coisa pra falar dessa bugiganga?"},
		{"nome": "ASTRA", "texto": "Falei sobre o que ele e, o que ele faz... Mas isso tudo so e algo a se pensar partindo da premissa que ele existe."},
		{"nome": "BRAM", "texto": "Astra, voce ta fazendo aquela coisa que voce faz quando quer que os outros vejam que voce entende mais do que todo mundo no recinto sobre o que voce ta falando."},
		{"nome": "KAI", "texto": "A comida ta quase pronta ja, vai direto ao ponto."},
		{"nome": "ASTRA", "texto": "Calminha, rapazes... O problema e que alguem tem o Nucleo. Nao e a Vertice, nao e a Aurora... e o Nucleo. Ele existe, e enquanto ele existir, vai ser um problema pra alguem."},
		{"nome": "KAI", "texto": "...Entao a gente ta ferrado de qualquer jeito, ne."},
		{"nome": "ASTRA", "texto": "Tsc, tsc tsc… Nao, nao, nao."},
		{"nome": "ASTRA", "texto": "A estrutura do Nucleo e instavel, pelo que ta no documento… Funciona, claro, mas ninguem teve tempo o suficiente pra tornar ele duravel."},
		{"nome": "KAI", "texto": "Voce ta dizendo que sabe como quebrar isso?"},
		{"nome": "ASTRA", "texto": "Temos um vencedor."},
		{"nome": "KAI", "texto": "E por que voce nao falou isso antes?!"},
		{"nome": "ASTRA", "texto": "Porque nao e decisao minha, ora."},
		{"nome": "BRAM", "texto": "Se a gente fizer isso... a Vertice nao vai aceitar."},
		{"nome": "KAI", "texto": "A gente nao vai poder voltar pra Prisma, e tchau tchau pra cidade. Ninguem vai ficar quieto quando comecarem a espalhar que a Lena tinha algo pra mudar a cidade e quebrou por conta propria."},
		{"nome": "KAI", "texto": "Nao que seja um problema pra mim… Odeio essa cidade."},
		{"nome": "ASTRA", "texto": "Meu chefe ia ficar uma fera se eu so desaparecesse… Espera, isso nao e um ponto ruim. Eu odeio aquele velho incompetente."},
		{"nome": "BRAM", "texto": "Lena… A loja da Harmony. Tudo que voce construiu... Se a gente fizer isso, voce abre mao de tudo."},
		{"nome": "LENA", "texto": "Eu passei oito anos cuidando daquela loja, mas ela nao e minha de verdade… Eu nunca escolhi isso."},
		{"nome": "LENA", "texto": "Eu so continuei porque era o que eu sabia fazer... Porque era o que a Tia Harmony deixou pra mim. Porque era mais facil do que parar e pensar no que eu queria."},
		{"nome": "LENA", "texto": "Eu nao quero ser a pessoa que entrega o Nucleo pra alguem e vai dormir tranquila, gente. Eu quero ser a pessoa que fez a coisa certa."},
		{"nome": "KAI", "texto": "…Voce tem certeza?"},
		{"nome": "LENA", "texto": "Nao."},
		{"nome": "LENA", "texto": "Mas eu tenho voces."},
		{"nome": "BRAM", "texto": "e como eu disse, garota. A gente resolve junto."},
		{"nome": "KAI", "texto": "Trabalhinho fedido, do comeco ao fim, mesmo."},
		{"nome": "ASTRA", "texto": "Aqui, queridinha... Eu seguro o Nucleo com voce, se voce estiver insegura."},
		{"nome": "LENA", "texto": "Obrigado, gente… De verdade."}
	])


#quando o dialogo esta acontecendo, os botoes desaparecem. A funcao abaixo os torna visíveis novamente.
func show_buttons(estado: bool = true, com_fade: bool = false) -> void:
	if com_fade:
		# Libera os botoes assim que a transicao inicial termina
		intro_concluida = true
		# Cria um novo tween apenas para os botoes
		var tween_botoes = create_tween()
		
		# Faz os botoes surgirem suavemente (fade in) em 1 segundo
		tween_botoes.tween_property(botoes, "modulate:a", 1.0, 1.0)

	if input_p1: 
		input_p1.visible = estado
	if input_p2: 
		input_p2.visible = estado
	if input_p3: 
		input_p3.visible = estado
	if encerrar_cena:
		encerrar_cena.visible = estado


func encerrar_fogueira() -> void:
	if personagens_conversados.is_empty():
		_show_vertice_confirmation()
	elif personagens_conversados.size() < 3:
		_show_final_choice()
	else:
		_load_final(3)


func _show_vertice_confirmation() -> void:
	show_buttons(false)
	confirmando_entrega_vertice = true
	options_panel.contacts_box.hide()
	options_panel.close_button.hide()
	options_panel.computer_back_button.hide()
	options_panel.open_options("Nucleo de Ancoragem", "Entregar o nucleo ao Vertice?")
	vertice_choice_button.text = "SIM"
	aurora_choice_button.text = "CONVERSAR MAIS"
	conversar_mais_button.hide()
	final_choice_container.show()
	vertice_choice_button.grab_focus()


func _show_final_choice() -> void:
	show_buttons(false)
	confirmando_entrega_vertice = false
	options_panel.contacts_box.hide()
	options_panel.close_button.hide()
	options_panel.open_options("Nucleo de Ancoragem", "Para quem voce vai entregar o Nucleo?")
	vertice_choice_button.text = "Entregar a Vertice"
	aurora_choice_button.text = "Entregar a Aurora"
	conversar_mais_button.text = "Conversar mais"
	conversar_mais_button.show()
	final_choice_container.show()
	vertice_choice_button.grab_focus()


func _on_secondary_final_choice() -> void:
	if confirmando_entrega_vertice:
		_continue_talking()
	else:
		_choose_final(2)


func _choose_final(ending_id: int) -> void:
	if not options_panel.dialogue_box.visible or ending_id not in [1, 2]:
		return

	confirmando_entrega_vertice = false
	final_choice_container.hide()
	options_panel.close_options()
	_load_final(ending_id)


func _continue_talking() -> void:
	if not options_panel.dialogue_box.visible:
		return

	confirmando_entrega_vertice = false
	final_choice_container.hide()
	options_panel.close_options()
	show_buttons(true)


func _load_final(ending_id: int) -> void:
	Global.final_id = ending_id
	Global.fogueira_concluida = true
	var final_scene := "res://scenes/finais/final_%d.tscn" % ending_id
	if ending_id == 3:
		final_scene = "res://scenes/finais/final_3a.tscn"
	transicionar_para_cena(final_scene)


func transicionar_para_cena(caminho_cena: String) -> void:
	if caminho_cena == "":
		return
		
	transicionando = true
	show_buttons(false)
	await SceneTransition.change_to_file(caminho_cena)


func _exit_tree() -> void:
	# Restaura a escala original do projeto ao sair para as cenas de final
	get_window().content_scale_factor = escala_original
