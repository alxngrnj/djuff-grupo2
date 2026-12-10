extends Control

const LAB_SCENE := "res://scenes/gameplay/lab.tscn"
const LINES := [
	{
		"nome": "[NARRACAO]",
		"texto": "O laboratorio esta escuro, com frascos e papeis espalhados. A unica fonte de luz e o monitor, azul e frio, iluminando a jovem cientista debrucada sobre a mesa."
	},
	{
		"nome": "[NARRACAO]",
		"texto": "Um bipe insistente e a unica coisa que quebra o som continuo do computador e do ar condicionado do laboratorio."
	},
	{"nome": "LENA", "texto": "...Ja e de manha?"},
	{
		"nome": "[NARRACAO]",
		"texto": "Ela olha ao redor desorientada, piscando devagar na tentativa de “fazer a cabeca pegar no tranco”, sem muito sucesso."
	},
	{"nome": "LENA", "texto": "Mais um dia… Ai ai…"},
	{"nome": "LENA", "texto": "Acho que eu devia passar um cafe e depois ver meus emails…"},
	{
		"nome": "[NARRACAO]",
		"texto": "Depois que se levanta, ela finalmente se da conta do bipe vindo do computador e olha para a tela."
	},
	{"nome": "LENA", "texto": "...Pera. Tem um email marcado como “URGENTE”."},
	{
		"nome": "LENA",
		"texto": "Ugh. Ta bom. Vamos la, Lena, respira. Voce e adulta e pode lidar com isso."
	}
]

@onready var dialogue_manager: DialogueManager = $DialogueManager


func _ready() -> void:
	MusicPlayer.stop_music()
	MusicPlayer.stream = preload("res://assets/audio/lab.ogg")
	MusicPlayer.start_music()
	
	dialogue_manager.start_dialogue(LINES)
	await dialogue_manager.dialogue_finished
	await SceneTransition.change_to_file(LAB_SCENE)
