extends CanvasLayer
class_name LabOptionsPanel

@onready var dialogue_box: Control = $DialogueBox
@onready var name_text: Label = $DialogueBox/NameText
@onready var message_text: Label = $DialogueBox/MessageText
@onready var contacts_box: VBoxContainer = $DialogueBox/ContactsBox
@onready var computer_navigation: VBoxContainer = $DialogueBox/ComputerNavigation
@onready var computer_back_button: Button = $DialogueBox/ComputerBackButton
@onready var close_button: Button = $DialogueBox/CloseButton
@onready var quest_button: Button = $DialogueBox/ComputerNavigation/QuestButton
@onready var contacts_button: Button = $DialogueBox/ComputerNavigation/ContactsButton


func _ready() -> void:
	dialogue_box.visible = false


func open_options(title: String, message: String) -> void:
	name_text.text = title.to_upper()
	message_text.text = message.to_upper()
	dialogue_box.visible = true
	get_tree().paused = true


func update_options(title: String, message: String) -> void:
	name_text.text = title.to_upper()
	message_text.text = message.to_upper()


func close_options() -> void:
	dialogue_box.visible = false
	get_tree().paused = false
