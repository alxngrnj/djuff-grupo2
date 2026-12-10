extends Control

const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const FADE_DURATION := 0.4
const FIRST_LINE_ONLY_DURATION := 1.25
const BOTH_LINES_DURATION := 2.5
const NARRATION := [
	"por geracoes, a humanidade tem vivido atras de muros",
	{
		"first":"la fora, a natureza recuperou o mundo",
		"second": "aqui dentro, a magia virou tecnologia",
	},
	{
		"first": "cada cidade se fechou em si mesma",
		"second": "e poucos sabem o que existe alem da fronteira"
	},
	{
		"first": "em prisma, o grupo vertice controla a infraestrutura",
		"second": "uma resistencia armada surge, conhecida como aurora"
	},
	"a tensao nas ruas se tornou impossivel de ignorar",
	{
		"first": "e o futuro de prisma vai ser decidido",
		"second": "por alguem que nunca teve motivo pra sair"
	}
]

@onready var narration_label: Label = $CenterContainer/Content/Narration
@onready var future_first_label: Label = $CenterContainer/Content/FutureFirst
@onready var future_second_label: Label = $CenterContainer/Content/FutureSecond

var _transition_started := false


func _ready() -> void:
	for line in NARRATION:
		if _transition_started:
			return
		if line is Dictionary:
			narration_label.hide()
			await _show_future(line)
			if _transition_started:
				return
			continue

		narration_label.show()
		narration_label.text = line
		narration_label.modulate.a = 0.0
		await _fade_label_to(narration_label, 1.0)
		if _transition_started:
			return
		await get_tree().create_timer(maxf(2.5, line.length() / 16.0 + 1.0)).timeout
		if _transition_started:
			return
		await _fade_label_to(narration_label, 0.0)
		if _transition_started:
			return

	_transition_started = true
	await _enter_menu()


func _show_future(lines: Dictionary) -> void:
	await _show_timed_pair(future_first_label, future_second_label, lines["first"], lines["second"])

func _show_timed_pair(first_label: Label, second_label: Label, first_text: String, second_text: String) -> void:
	first_label.text = first_text
	first_label.modulate.a = 0.0
	first_label.show()
	second_label.text = second_text
	second_label.modulate.a = 0.0
	second_label.show()

	await _fade_label_to(first_label, 1.0)
	if _transition_started:
		return

	await get_tree().create_timer(FIRST_LINE_ONLY_DURATION).timeout
	if _transition_started:
		return

	await _fade_label_to(second_label, 1.0)
	if _transition_started:
		return

	await get_tree().create_timer(BOTH_LINES_DURATION).timeout
	if _transition_started:
		return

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


func _unhandled_input(event: InputEvent) -> void:
	if _transition_started or not _is_skip_input(event):
		return

	get_viewport().set_input_as_handled()
	_transition_started = true
	call_deferred("_return_to_menu")


func _is_skip_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		return true
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _return_to_menu() -> void:
	await _enter_menu()


func _enter_menu() -> void:
	await SceneTransition.change_to_file(MENU_SCENE)
