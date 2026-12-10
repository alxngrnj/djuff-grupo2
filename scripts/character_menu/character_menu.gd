extends CanvasLayer
## Menu do personagem: troca o botao de ativacao sem mover a acao entre personagens.
##
##   Cima/Baixo ........ escolhe o personagem
##   Esquerda/Direita .. troca o botao que ativa a acao
##   Esc / Tab ......... fecha

signal closed

var _rows: Dictionary = {}
var _desc: Label
var _status: Label


func _ready() -> void:
	layer = 50
	_build()
	_refresh()
	if not PlayerData.party_data.is_empty():
		var first: Button = _rows[0]
		first.grab_focus()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.7)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Comandos dos personagens"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)

	for member_index in PlayerData.party_data.size():
		var row := Button.new()
		row.custom_minimum_size = Vector2(300.0, 0.0)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.pressed.connect(_on_row_pressed.bind(member_index))
		row.focus_entered.connect(_update_desc.bind(member_index))
		box.add_child(row)
		_rows[member_index] = row

	_desc = Label.new()
	_desc.custom_minimum_size = Vector2(300.0, 40.0)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_desc)

	var hint := Label.new()
	hint.text = "< > troca o botao   |   Esc / Tab fecha"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _refresh() -> void:
	_status.text = "HP %d/%d    Fôlego %d/%d" % [PlayerData.hp, PlayerData.max_hp, PlayerData.fp, PlayerData.max_fp]
	for member_index in PlayerData.party_data.size():
		var row: Button = _rows[member_index]
		var member: BattlerData = PlayerData.party_data[member_index]
		var action: BattleAction = PlayerData.get_action_for_member(member_index)
		var action_text := "(sem comando)"
		if action != null:
			action_text = action.display_name
			if action.fp_cost > 0:
				action_text += "  (%d fôlego)" % action.fp_cost
		var btn := PlayerData.get_button_for_member(member_index)
		row.text = "%s  |  %s  |  Botao %s [%s]" % [
			member.nome,
			action_text,
			PlayerData.button_label(btn),
			PlayerData.button_hint(btn)
		]
	var focus := get_viewport().gui_get_focus_owner()
	for member_index in PlayerData.party_data.size():
		if _rows[member_index] == focus:
			_update_desc(member_index)


func _update_desc(member_index: int) -> void:
	var action: BattleAction = PlayerData.get_action_for_member(member_index)
	if action == null:
		_desc.text = "Este personagem nao tem comando configurado."
	else:
		_desc.text = action.description


func _on_row_pressed(member_index: int) -> void:
	PlayerData.cycle_button(member_index, 1)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("character_menu"):
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()
		return
	var dir := 0
	if event.is_action_pressed("ui_left"):
		dir = -1
	elif event.is_action_pressed("ui_right"):
		dir = 1
	if dir == 0:
		return
	var focus := get_viewport().gui_get_focus_owner()
	for member_index in PlayerData.party_data.size():
		if _rows[member_index] == focus:
			PlayerData.cycle_button(member_index, dir)
			_refresh()
			get_viewport().set_input_as_handled()
			return
