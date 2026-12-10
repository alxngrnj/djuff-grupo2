extends Node2D

const NEXT_SCENE := "res://scenes/cutscenes/road/cutscene_transition.tscn"

var friends_called: Array[String] = []
var supplies_collected := false
var mission_read := false
var active_interaction := ""
var contacts_box: VBoxContainer
var computer_navigation: VBoxContainer
var computer_back_button: Button
var close_button: Button
var prompt: Label
var interface_layer: CanvasLayer
var email_overlay: Control
var player: CharacterBody2D
var camera: Camera2D
var interactables: Dictionary

@onready var dialogue_manager: DialogueManager = $DialogueManager
@onready var audio_pc: AudioStreamPlayer = $Audio/AudioPC
@onready var audio_porta: AudioStreamPlayer = $Audio/AudioPorta
@onready var audio_pc_confirmar: AudioStreamPlayer = $Audio/AudioConfirmar
@onready var audio_pc_voltar: AudioStreamPlayer = $Audio/AudioVoltar


@onready var options_panel: LabOptionsPanel = $LabOptionsPanel

func _ready() -> void:
	player = $PlayerLena
	camera = $PlayerLena/Camera2D
	camera.enabled = true
	camera.make_current()
	camera.zoom = Vector2(1.5, 1.5)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 1152
	camera.limit_bottom = 648
	_register_interactables()
	_create_interface()
	
	
	audio_pc_confirmar.process_mode = Node.PROCESS_MODE_ALWAYS
	audio_pc_voltar.process_mode = Node.PROCESS_MODE_ALWAYS

	
	audio_pc_confirmar.process_mode = Node.PROCESS_MODE_ALWAYS
	audio_pc_voltar.process_mode = Node.PROCESS_MODE_ALWAYS


# A Camera2D agora é filha da Lena na própria cena. Assim, acompanha apenas
# a personagem sem alterar a posição relativa dos objetos do laboratório.

func _process(_delta: float) -> void:
	if active_interaction == "contact_dialogue" and not dialogue_manager.is_dialogue_active:
		active_interaction = "computer"
		options_panel.open_options("Contatos", "convide um contato para a missao")
		_show_contacts()

	if active_interaction in ["portrait_dialogue", "quest_dialogue"] and not dialogue_manager.is_dialogue_active:
		active_interaction = ""

	if active_interaction != "":
		return

	var closest_name := ""
	var closest_distance := INF
	for object_name in interactables:
		if not _is_interactable_available(object_name):
			continue
		var distance: float = player.global_position.distance_to(interactables[object_name].position)
		if distance < closest_distance:
			closest_distance = distance
			closest_name = object_name

	if closest_distance <= 100.0:
		prompt.text = "Pressione E ou Espaco para interagir: " + interactables[closest_name].label
		prompt.visible = true
	else:
		prompt.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if active_interaction != "":
		return
	if event.is_action_pressed("interagir"):
		var target := _nearby_interactable()
		if target != "":
			_interact(target)

func _nearby_interactable() -> String:
	var closest_name := ""
	var closest_distance := 100.0
	for object_name in interactables:
		if not _is_interactable_available(object_name):
			continue
		var distance: float = player.global_position.distance_to(interactables[object_name].position)
		if distance <= closest_distance:
			closest_distance = distance
			closest_name = object_name
	return closest_name

func _is_interactable_available(object_name: String) -> bool:
	if object_name == "ingredients":
		return mission_read and friends_called.size() == 3
	return true

func _register_interactables() -> void:
	for object_node in $Interactables.get_children():
		if object_node is Sprite2D and object_node.has_meta("interaction_label"):
			interactables[object_node.name.to_lower()] = {
				"position": object_node.position,
				"label": object_node.get_meta("interaction_label"),
				"sprite": object_node
			}

func _create_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	interface_layer = layer

	prompt = Label.new()
	prompt.position = Vector2(250, 670)
	prompt.size = Vector2(780, 35)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.visible = false
	layer.add_child(prompt)

	contacts_box = VBoxContainer.new()
	contacts_box.position = Vector2(25, 210)
	contacts_box.size = Vector2(730, 120)
	dialogue_manager.dialogue_box.add_child(contacts_box)

	computer_navigation = HBoxContainer.new()
	computer_navigation.position = Vector2(25, 210)
	computer_navigation.size = Vector2(730, 45)
	dialogue_manager.dialogue_box.add_child(computer_navigation)

	var quest_button := Button.new()
	quest_button.text = "Pedido da missao"
	quest_button.pressed.connect(func() -> void:
		if audio_pc_confirmar:
			audio_pc_confirmar.play()
		_show_quest())
	computer_navigation.add_child(quest_button)

	var contacts_button := Button.new()
	contacts_button.text = "Contatos"
	contacts_button.pressed.connect(func() -> void:
		if audio_pc_confirmar:
			audio_pc_confirmar.play()
		_show_contacts())
	computer_navigation.add_child(contacts_button)

	computer_back_button = Button.new()
	computer_back_button.text = "Voltar ao computador"
	computer_back_button.position = Vector2(25, 210)
	computer_back_button.size = Vector2(250, 45)
	computer_back_button.pressed.connect(func() -> void:
		if audio_pc_voltar:
			audio_pc_voltar.play()
		_show_computer())
	computer_back_button.visible = false
	dialogue_manager.dialogue_box.add_child(computer_back_button)

	close_button = Button.new()
	close_button.text = "Fechar (Esc)"
	close_button.position = Vector2(570, 325)
	close_button.size = Vector2(180, 45)
	close_button.pressed.connect(func() -> void:
		if audio_pc_voltar:
			audio_pc_voltar.play()
		_close_interaction())
	dialogue_manager.dialogue_box.add_child(close_button)
	contacts_box = options_panel.contacts_box
	computer_navigation = options_panel.computer_navigation
	computer_back_button = options_panel.computer_back_button
	close_button = options_panel.close_button
	options_panel.quest_button.pressed.connect(_show_quest)
	options_panel.contacts_button.pressed.connect(_show_contacts)
	computer_back_button.pressed.connect(_show_computer)
	close_button.pressed.connect(_close_interaction)

func _interact(target: String) -> void:
	match target:
		"computer":
			if audio_pc:
				audio_pc.play()
			_show_computer()
		"ingredients":
			_collect_supplies()
		"portrait":
			var portrait_position: Vector2 = interactables["computer"].position + Vector2(55, 0)
			interactables["portrait"].sprite.position = portrait_position
			interactables["portrait"].position = portrait_position
			$Interactables/PortraitLabel.position = portrait_position + Vector2(-80, 55)
			interactables.erase("portrait")
			_show_portrait_dialogue()
		"door":
			_use_door()

func _show_portrait_dialogue() -> void:
	active_interaction = "portrait_dialogue"
	prompt.visible = false
	contacts_box.hide()
	computer_navigation.hide()
	computer_back_button.hide()
	close_button.hide()

	dialogue_manager.start_dialogue([
		{"nome": "LENA", "texto": "Eu devo ter derrubado isso da mesa enquanto dormia, que droga..."},
		{"nome": "[NARRACAO]", "texto": "Uma foto antiga emoldurada. Harmony, de jaleco de laboratorio. Na lapela, um broche do Grupo Vertice."},
		{"nome": "[NARRACAO]", "texto": "Ao lado dela, uma Lena de dez anos, abracando um caderno contra o peito."},
		{"nome": "LENA", "texto": "Eu preciso fixar isso na parede depois…"},
		{"nome": "LENA", "texto": "Prometo que faco assim que voltar pro laboratorio, Tia Harmony."}
	])

func _show_computer() -> void:
	active_interaction = "computer"
	options_panel.open_options("Computador", "Selecione uma opcao para continuar")
	contacts_box.hide()
	computer_navigation.show()
	computer_back_button.hide()
	close_button.show()
	prompt.visible = false

func _show_quest() -> void:
	mission_read = true
	active_interaction = "quest_email"
	options_panel.close_options()
	contacts_box.hide()
	computer_navigation.hide()
	computer_back_button.hide()
	close_button.hide()
	prompt.visible = false
	_show_quest_email()
	get_tree().paused = true

func _show_quest_email() -> void:
	email_overlay = Control.new()
	email_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	email_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	interface_layer.add_child(email_overlay)

	var background := ColorRect.new()
	background.color = Color(0.015, 0.02, 0.035, 0.94)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	email_overlay.add_child(background)

	var scroll_container := ScrollContainer.new()
	scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_container.offset_left = 24
	scroll_container.offset_top = 24
	scroll_container.offset_right = -24
	scroll_container.offset_bottom = -24
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	email_overlay.add_child(scroll_container)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(
		maxf(0.0, minf(1000.0, get_viewport_rect().size.x - 64.0)),
		0
	)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.075, 0.12, 1.0)
	panel_style.border_color = Color(0.25, 0.72, 0.86, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)
	scroll_container.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)

	content.add_child(_email_label("PRISMA MAIL  /  MENSAGEM RECEBIDA", 24, Color(0.42, 0.88, 0.93)))
	content.add_child(_email_label("De: contato@vertice.corp", 18))
	content.add_child(_email_label("Para: lena@lojaharmony.prisma", 18))
	content.add_child(_email_label("Assunto: Recuperacao — Nucleo de Ancoragem", 20, Color(1.0, 0.83, 0.38)))

	var separator := HSeparator.new()
	content.add_child(separator)

	var email_body := _email_label(
		"Prezada Lena,\n\nEsperamos que esteja bem. Falamos em nome do Grupo Vertice, que financiou anos de pesquisa no laboratorio Harmony — parceria que gostaríamos de continuar com voce.\n\nPrecisamos que o ingrediente-chave para a confeccao do Nucleo de Ancoragem seja recuperado alem dos muros de Prisma e trazido intacto às nossas instalacoes. O item e confeccionado a partir do chifre de uma criatura, cuja descricao segue em anexo. A formula para identifica-lo e manusea-lo deve constar nos registros do laboratorio, como continuacao da pesquisa que financiamos.\n\nSabemos que o laboratorio possui os conhecimentos necessarios. A compensacao sera compatível com a importancia do item.\n\nAguardamos sua confirmacao.\n\nAtenciosamente,\nDepartamento de Aquisicoes\nGrupo Vertice",
		18
	)
	email_body.custom_minimum_size = Vector2(0, 300)
	email_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(email_body)
	content.add_child(_email_label("Anexo: descricao_do_alvo.pdf", 16, Color(0.42, 0.88, 0.93)))

	var continue_button := Button.new()
	continue_button.text = "Continuar"
	continue_button.custom_minimum_size = Vector2(180, 48)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	continue_button.pressed.connect(func() -> void:
		if audio_pc_voltar:
			audio_pc_voltar.play()
		_continue_quest_email())
	content.add_child(continue_button)

func _email_label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _continue_quest_email() -> void:
	email_overlay.hide()
	email_overlay.queue_free()
	email_overlay = null
	call_deferred("_start_quest_dialogue")

func _start_quest_dialogue() -> void:
	active_interaction = "quest_dialogue"
	dialogue_manager.start_dialogue([
		{"nome": "LENA", "texto": "Eles financiaram a pesquisa… A Tia Harmony nunca falou disso."},
		{"nome": "LENA", "texto": "Fora dos muros… Eu nao sei nem por onde comecar a me virar la fora..."},
		{"nome": "LENA", "texto": "Kai, Bram, Astra... Vou precisar da ajuda deles… Ai, tomara que eles nao digam nao."}
	])

func _show_contacts() -> void:
	options_panel.update_options("Contatos", "convide um contato para a missao")
	computer_navigation.hide()
	computer_back_button.show()
	close_button.show()
	contacts_box.show()
	for child in contacts_box.get_children():
		child.queue_free()
	for contact in ["Kai", "Bram", "Astra"]:
		var button := Button.new()
		button.text = contact
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = contact in friends_called
		button.pressed.connect(_invite_friend.bind(contact))
		contacts_box.add_child(button)

func _invite_friend(contact: String) -> void:
	if contact in friends_called:
		return
		
	if audio_pc_confirmar:
		audio_pc_confirmar.play()

	friends_called.append(contact)
	var lines: Array = []
	match contact:
		"Kai":
			lines = [
				{"nome": "KAI", "texto": "Fora dos muros? Demorou, ja to separando o equipamento... Mas se tiver algum bicho com mais do que 4 patas no caminho, voce fica me devendo."}
			]
		"Bram":
			lines = [
				{"nome": "BRAM", "texto": "Certeza disso? Pode ser perigoso... Encontro voce e os outros na garagem perto dos portoes. Nao saiam sem mim, se eu demorar e porque vou pegar comida extra pra gente."}
			]
		"Astra":
			lines = [
				{"nome": "ASTRA", "texto": "FINALMENTE! O projeto aqui ta parado faz dias, e querida... O tedio que eu tava sentindo, difícil expressar, viu. Me da um tempo pra avisar meu chefe que eu nao devo aparecer amanha, ja ja te encontro."}
			]

	if friends_called.size() == 3:
		lines.append({"nome": "LENA", "texto": "Pronto. Agora e so esperar."})

	active_interaction = "contact_dialogue"
	contacts_box.hide()
	computer_back_button.hide()
	close_button.hide()
	options_panel.close_options()
	dialogue_manager.start_dialogue(lines)

func _collect_supplies() -> void:
	if supplies_collected:
		_show_message("Mesa de ingredientes", "Voce ja pegou todos os suprimentos.")
		return
	if not mission_read:
		_show_message("Mesa de ingredientes", "Leia o pedido da missao no computador antes de pegar os suprimentos.")
		return
	if friends_called.size() < 3:
		_show_message("Mesa de ingredientes", "Ainda falta chamar todos os amigos antes de preparar os suprimentos.")
		return
	supplies_collected = true
	_show_message("Mesa de ingredientes", "Voce separou os ingredientes necessarios para a missao.")

func _use_door() -> void:
	if friends_called.size() < 3 or not supplies_collected:
		_show_message("Porta", "A porta esta fechada. Chame os tres amigos e pegue os suprimentos.")
		return
	if audio_porta:
		audio_porta.pitch_scale = 1.9
		audio_porta.play()
	$Interactables/Door.region_rect = Rect2(243.0, 242.0, 42.0, 46.0)
	await get_tree().create_timer(1.0).timeout
	await SceneTransition.change_to_file(NEXT_SCENE)

func _show_message(title: String, message: String) -> void:
	active_interaction = "message"
	options_panel.open_options(title, message)
	contacts_box.hide()
	computer_navigation.hide()
	computer_back_button.hide()
	close_button.show()
	prompt.visible = false

func _close_interaction() -> void:
	active_interaction = ""
	if options_panel.dialogue_box.visible:
		options_panel.close_options()

func _input(event: InputEvent) -> void:
	if active_interaction != "" and event.is_action_pressed("ui_cancel"):
		_close_interaction()
