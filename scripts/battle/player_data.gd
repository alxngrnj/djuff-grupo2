extends Node
## Autoload "PlayerData": status de batalha, comandos por personagem e seus botoes.
##
## Os 4 botoes de batalha (A, B, X, Y) sao registrados no InputMap por codigo.
## Cada personagem mantem seu comando; o menu troca qual botao o dispara.

signal loadout_changed
signal items_changed

## Nomes dos itens coletados (ingredientes para as poções). Adicione novos ids aqui.
## Nomes dos itens coletados (ingredientes para as poções). Adicione novos ids aqui.
const ITEM_NAMES := {
	"gosma_slime": "Gosma de Slime",
	"essencia_vermelha": "Essência Vermelha",
	"cristal_slime": "Cristal de Slime",
	"unha_de_troll": "unha de troll",
	"gosma_acida": "gosma ácida",
	"essencia_vermelha_de_alma": "essência vermelha de alma",
}

const LOADOUT_FILE := "user://loadout.cfg"
const LOADOUT_SECTION := "character_loadout"
const LEGACY_LOADOUT_SECTION := "loadout"

## Ordem em que os botoes aparecem na tela.
const BUTTONS: Array[String] = ["battle_btn_a", "battle_btn_b", "battle_btn_x", "battle_btn_y"]

const BUTTON_INFO := {
	"battle_btn_a": {"label": "A", "keys": [KEY_J, KEY_Z], "joy": JOY_BUTTON_A, "hint": "J / Z"},
	"battle_btn_b": {"label": "B", "keys": [KEY_K, KEY_X], "joy": JOY_BUTTON_B, "hint": "K / X"},
	"battle_btn_x": {"label": "X", "keys": [KEY_U, KEY_C], "joy": JOY_BUTTON_X, "hint": "U / C"},
	"battle_btn_y": {"label": "Y", "keys": [KEY_I, KEY_V], "joy": JOY_BUTTON_Y, "hint": "I / V"},
}

# --- Status persistentes entre batalhas ---
var max_hp: int = 20
var hp: int = 20
var max_fp: int = 8
var fp: int = 8
var attack_bonus: int = 0
var defense: int = 0

## Os personagens da party. Se mover os .tres de pasta, ajuste os caminhos.
const PARTY_PATHS: Array[String] = [
	"res://player_1.tres",
	"res://player_2.tres",
	"res://player_3.tres",
	"res://player_4.tres",
]

var party_data: Array[BattlerData] = []
var party_hp: Array[int] = []
var party_fp: Array[int] = []

## Acoes que o jogador ja desbloqueou (adicione ids aqui ao dar novas habilidades).
var unlocked_actions: Array[String] = ["jump", "sword", "burst", "heal"]

## Cada personagem conserva seu comando mesmo quando o botao de ativacao muda.
var member_actions: Array[String] = []
var member_buttons: Array[String] = []

## Inventário de ingredientes: id do item -> quantidade.
var items: Dictionary = {}


func _ready() -> void:
	_load_party()
	_register_inputs()
	_set_default_loadout()
	load_loadout()


# ---------------------------------------------------------------------------
# Botoes / entrada
# ---------------------------------------------------------------------------
func _register_inputs() -> void:
	for btn in BUTTONS:
		if InputMap.has_action(btn):
			continue
		InputMap.add_action(btn, 0.5)
		var info: Dictionary = BUTTON_INFO[btn]
		for key: int in info["keys"]:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = key as Key
			InputMap.action_add_event(btn, key_event)
		var joy_event := InputEventJoypadButton.new()
		joy_event.button_index = int(info["joy"]) as JoyButton
		InputMap.action_add_event(btn, joy_event)

	# Abre o menu do personagem fora da batalha.
	if not InputMap.has_action("character_menu"):
		InputMap.add_action("character_menu", 0.5)
		var tab_event := InputEventKey.new()
		tab_event.physical_keycode = KEY_TAB
		InputMap.action_add_event("character_menu", tab_event)
		var back_event := InputEventJoypadButton.new()
		back_event.button_index = JOY_BUTTON_BACK
		InputMap.action_add_event("character_menu", back_event)


func button_label(btn: String) -> String:
	return str(BUTTON_INFO[btn]["label"])


func button_hint(btn: String) -> String:
	return str(BUTTON_INFO[btn]["hint"])


# ---------------------------------------------------------------------------
# Loadout (comando fixo por personagem e botao de ativacao configuravel)
# ---------------------------------------------------------------------------
func _set_default_loadout() -> void:
	member_actions.clear()
	member_buttons.clear()
	for i in party_data.size():
		var action_id := unlocked_actions[i] if i < unlocked_actions.size() else ""
		if action_id.is_empty() and not unlocked_actions.is_empty():
			action_id = unlocked_actions[0]
		member_actions.append(action_id)
		member_buttons.append(BUTTONS[i] if i < BUTTONS.size() else "")


func get_action_id_for_member(member_index: int) -> String:
	if member_index < 0 or member_index >= member_actions.size():
		return ""
	return member_actions[member_index]


func get_action_for_member(member_index: int) -> BattleAction:
	var id := get_action_id_for_member(member_index)
	if id == "":
		return null
	return ActionDatabase.get_action(id)


func get_button_for_member(member_index: int) -> String:
	if member_index < 0 or member_index >= member_buttons.size():
		return ""
	return member_buttons[member_index]


func get_member_index_for_button(btn: String) -> int:
	return member_buttons.find(btn)


## Troca os botoes de dois personagens sem mover seus comandos.
func assign_button(member_index: int, btn: String) -> void:
	if member_index < 0 or member_index >= member_buttons.size() or not BUTTONS.has(btn):
		return

	var previous_button := member_buttons[member_index]
	var other_index := member_buttons.find(btn)
	member_buttons[member_index] = btn
	if other_index >= 0 and other_index != member_index:
		member_buttons[other_index] = previous_button
	loadout_changed.emit()
	save_loadout()


## Passa para o proximo (dir = 1) ou anterior (dir = -1) botao disponivel.
func cycle_button(member_index: int, dir: int) -> void:
	if member_index < 0 or member_index >= member_buttons.size() or BUTTONS.is_empty():
		return
	var index := BUTTONS.find(get_button_for_member(member_index))
	if index < 0:
		index = 0
	index = posmod(index + dir, BUTTONS.size())
	assign_button(member_index, BUTTONS[index])


func save_loadout() -> void:
	var config := ConfigFile.new()
	for i in member_actions.size():
		config.set_value(LOADOUT_SECTION, "member_%d_action" % i, member_actions[i])
		config.set_value(LOADOUT_SECTION, "member_%d_button" % i, member_buttons[i])
	config.save(LOADOUT_FILE)


func load_loadout() -> void:
	var config := ConfigFile.new()
	if config.load(LOADOUT_FILE) != OK:
		return
	if config.has_section(LOADOUT_SECTION):
		var loaded_buttons: Array[String] = []
		var valid_buttons := true
		for i in member_actions.size():
			var action_id := str(config.get_value(LOADOUT_SECTION, "member_%d_action" % i, member_actions[i]))
			if not unlocked_actions.has(action_id) or ActionDatabase.get_action(action_id) == null:
				action_id = member_actions[i]
			member_actions[i] = action_id

			var btn := str(config.get_value(LOADOUT_SECTION, "member_%d_button" % i, member_buttons[i]))
			if not BUTTONS.has(btn) or loaded_buttons.has(btn):
				valid_buttons = false
			loaded_buttons.append(btn)
		if valid_buttons and loaded_buttons.size() == member_buttons.size():
			member_buttons = loaded_buttons
		return

	if config.has_section(LEGACY_LOADOUT_SECTION):
		for i in member_actions.size():
			var legacy_action := str(config.get_value(LEGACY_LOADOUT_SECTION, BUTTONS[i], member_actions[i]))
			if unlocked_actions.has(legacy_action) and ActionDatabase.get_action(legacy_action) != null:
				member_actions[i] = legacy_action
		save_loadout()


# ---------------------------------------------------------------------------
# Inventário (itens coletados dos inimigos, usados depois para fazer poções)
# ---------------------------------------------------------------------------
func add_item(id: String, amount: int = 1) -> void:
	items[id] = get_item_count(id) + amount
	items_changed.emit()


func get_item_count(id: String) -> int:
	return int(items.get(id, 0))


func has_item(id: String, amount: int = 1) -> bool:
	return get_item_count(id) >= amount


## Gasta itens (ex.: ao fazer uma poção). Devolve false se não tiver o suficiente.
func remove_item(id: String, amount: int = 1) -> bool:
	if not has_item(id, amount):
		return false
	items[id] = get_item_count(id) - amount
	items_changed.emit()
	return true


func item_name(id: String) -> String:
	return str(ITEM_NAMES.get(id, id))


# ---------------------------------------------------------------------------
# Status
# ---------------------------------------------------------------------------
func heal_full() -> void:
	hp = max_hp
	fp = max_fp
	for i in party_data.size():
		party_hp[i] = party_data[i].hp_max
		party_fp[i] = party_data[i].fp_max


## Carrega os 4 BattlerData. Se um arquivo nao existir, cria um personagem padrao.
func _load_party() -> void:
	party_data.clear()
	party_hp.clear()
	party_fp.clear()
	for i in PARTY_PATHS.size():
		var d: BattlerData = null
		if ResourceLoader.exists(PARTY_PATHS[i]):
			d = load(PARTY_PATHS[i]) as BattlerData
		if d == null:
			d = BattlerData.new()
			d.nome = "Player %d" % (i + 1)
		party_data.append(d)
		party_hp.append(d.hp_max)
		party_fp.append(d.fp_max)
	max_hp = party_data[0].hp_max
	hp = max_hp
	max_fp = party_data[0].fp_max
	fp = max_fp


func reset_after_defeat() -> void:
	heal_full()
