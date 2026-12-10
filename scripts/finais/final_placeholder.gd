extends Control

@export_range(1, 4, 1) var ending_id: int = 1

const FADE_DURATION := 0.4
const OUTRO_FADE_DURATION := 1.0
const FIRST_LINE_ONLY_DURATION := 1.25
const BOTH_LINES_DURATION := 2.5
const MENU_LOGO_FONT = preload("res://assets/fonts/Cyberphont/Cyberphont 2.0.ttf")
const MENU_LOGO_CYAN := Color("45f5e7")
const MENU_LOGO_PINK := Color("ff397d")
const ENDINGS := {
	1: [
		{
			"first":"Os portais se abriram",
			"second": "as rotas de comercio se expandiram",
		},
		{
			"first": "E a oposicao ao Vertice",
			"second": "perdeu qualquer chance de se defender",
		},
		{
			"first": "Toda resistencia foi dizimada",
			"second": "Todo concorrente foi dominado",
		},
		"Ordem... violenta e absoluta",
		{
			"first": "Ordem que comecou em Prisma e se espalhou",
			"second": "como uma forca predatoria incontestavel",
		},
		"Seria esse o unico futuro possivel?",
		{
			"first": "ou as coisas poderiam ter sido diferentes",
			"second": "se voce tentasse entender os seus amigos?"
		}
	],
	2: [
		"Um grupo de rebeldes recebe o que sempre quis",
		"Em semanas, o Grupo Vertice foi apagado",
		{
			"first": "mas o que era uma cidade promissora",
			"second": "se tornou um cemiterio decadente"
		},
		{
			"first": "Os acionistas e a diretoria foram eliminados",
			"second": "Funcionarios mortos, rotulados como traidores"
		},
		{
			"first": "em nome de um ideal brilhante",
			"second": "prisma se tornou uma ruina"
		},
		{
			"first": "e a promessa revolucionaria",
			"second": "o slogan de uma milicia sufocante"
		},
		"Seria esse o unico futuro possivel?",
		{
			"first": "ou as coisas poderiam ter sido diferentes",
			"second": "se voce tentasse entender os seus amigos?"
		}
	],
	3: [
		"O Nucleo se estilhacou no chao",
		{
			"first": "e Eles olhavam, em silencio",
			"second": "os pedacos da vida que deixaram para tras"
		},
		{
			"first": "o Vertice nao toleraria isso",
			"second": "A Aurora nao escutaria nenhum argumento"
		},
		"Nao havia uma casa esperando por eles",
		{
			"first": "mas os quatro entraram no carro",
			"second": "e pegaram a estrada, sem destino fixo"
		}
	],
	4: [
		{
			"first": "eles nao sabiam se a proxima cidade seria melhor",
			"second": "ou se estavam apenas adiando o inevitavel"
		},
		"Mas no rosto de todos, havia um sorriso",
		{
			"first": "os predios viravam pontos distantes",
			"second": "o som do motor ecoava pelos vales"
		},
		{
			"first": "o ceu clareava no horizonte",
			"second": "e tudo o que existia era a estrada adiante"
		}
	]
}

@onready var narration_label: Label = $CenterContainer/Content/Narration
@onready var first_label: Label = $CenterContainer/Content/First
@onready var second_label: Label = $CenterContainer/Content/Second
@onready var back_button := get_node_or_null("BackButton") as Button
@onready var outro_logo := get_node_or_null("HBoxContainer") as HBoxContainer
@onready var outro_title_1 := get_node_or_null("HBoxContainer/VBoxContainer/Title1") as Label
@onready var outro_title_2 := get_node_or_null("HBoxContainer/VBoxContainer/Title2") as Label
@onready var thank_you_label := get_node_or_null("ThankYou") as Label


func _ready() -> void:
	if not ENDINGS.has(ending_id):
		push_error("Unsupported ending id: %d" % ending_id)
		return
	
	var ending_music: AudioStream

	match ending_id:
		1, 2:
			ending_music = preload("res://assets/audio/bad_ending.wav")
		3:
			ending_music = preload("res://assets/audio/good_ending.wav")
			
	if ending_id != 4:
		MusicPlayer.stop()
		MusicPlayer.stream = ending_music
		MusicPlayer.start_music()
	
	if back_button != null:
		back_button.hide()
	if ending_id == 4:
		if outro_logo == null or outro_title_1 == null or outro_title_2 == null or thank_you_label == null:
			push_error("Final 3b requires outro title and thank-you labels.")
			return
		_configure_outro()

	for line in ENDINGS[ending_id]:
		if line is Dictionary:
			narration_label.hide()
			await _show_timed_pair(line)
			continue

		first_label.hide()
		second_label.hide()
		narration_label.show()
		narration_label.text = line
		narration_label.modulate.a = 0.0
		await _fade_label_to(narration_label, 1.0)
		await get_tree().create_timer(maxf(2.5, line.length() / 16.0 + 1.0)).timeout
		await _fade_label_to(narration_label, 0.0)

	if ending_id == 3:
		await SceneTransition.change_to_file("res://scenes/finais/final_3b.tscn")
		return

	if ending_id == 4:
		await _show_outro()

	if back_button != null:
		back_button.show()
		back_button.grab_focus()


func _configure_outro() -> void:
	for label: Label in [outro_title_1, outro_title_2]:
		label.add_theme_font_override("font", MENU_LOGO_FONT)
		label.add_theme_color_override("font_shadow_color", MENU_LOGO_PINK)
		label.add_theme_constant_override("shadow_offset_x", 3)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	outro_title_1.text = "crafting"
	outro_title_1.add_theme_font_size_override("font_size", 50)
	outro_title_1.add_theme_color_override("font_color", MENU_LOGO_CYAN)
	outro_title_2.text = "ANARCHY"
	outro_title_2.add_theme_font_size_override("font_size", 55)
	outro_title_2.add_theme_color_override("font_color", Color("f2faff"))
	outro_logo.z_index = 4
	thank_you_label.z_index = 4


func _show_outro() -> void:
	var intro := create_tween().set_parallel(true)
	outro_logo.modulate.a = 0.0
	thank_you_label.modulate.a = 0.0
	outro_logo.show()
	thank_you_label.show()
	intro.tween_property(outro_logo, "modulate:a", 1.0, OUTRO_FADE_DURATION)
	intro.tween_property(thank_you_label, "modulate:a", 1.0, OUTRO_FADE_DURATION)
	await intro.finished
	await get_tree().create_timer(BOTH_LINES_DURATION).timeout


func _show_timed_pair(lines: Dictionary) -> void:
	first_label.text = lines["first"]
	first_label.modulate.a = 0.0
	first_label.show()
	second_label.text = lines["second"]
	second_label.modulate.a = 0.0
	second_label.show()

	await _fade_label_to(first_label, 1.0)
	await get_tree().create_timer(FIRST_LINE_ONLY_DURATION).timeout
	await _fade_label_to(second_label, 1.0)
	await get_tree().create_timer(BOTH_LINES_DURATION).timeout

	var fade_out := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade_out.tween_property(first_label, "modulate:a", 0.0, FADE_DURATION)
	fade_out.tween_property(second_label, "modulate:a", 0.0, FADE_DURATION)
	await fade_out.finished
	first_label.hide()
	second_label.hide()


func _fade_label_to(label: Label, alpha: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(label, "modulate:a", alpha, FADE_DURATION)
	await tween.finished


func _on_back_pressed() -> void:
	MusicPlayer.stop_music()
	SceneTransition.change_to_file("res://scenes/main_menu/main_menu.tscn")
