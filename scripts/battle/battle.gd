extends Node
## Cena de batalha por turnos com action commands (estilo Paper Mario).
##
## Nao ha menu de acoes: cada personagem conserva seu comando, e o botao que o
## dispara pode ser trocado no menu do personagem. Esquerda/direita trocam o alvo.
##
## PARTY: cada botao dispara o comando do personagem atualmente associado a ele.
## Cada acao do jogador e seguida por um ataque inimigo a um personagem sorteado.
##
## Tudo e montado por codigo; a cena battle.tscn so tem este script.

signal battle_finished(result: String)
signal action_chosen(member_index: int)

enum State { BUSY, WAIT_PLAYER }

const PLAYER_TEXTURE := "res://assets/mystic_woods_free_2.2/sprites/characters/player.png"
const SLIME_TEXTURE := "res://assets/mystic_woods_free_2.2/sprites/characters/slime.png"

# nome: [linha no spritesheet, qtd de frames, fps, loop]
const PLAYER_ANIMS := {
	"idle": [1, 6, 6.0, true],
	"move": [4, 6, 12.0, true],
	"attack": [7, 4, 8.0, false],
	"death": [9, 3, 5.0, false],
}
const SLIME_ANIMS := {
	"idle": [1, 4, 6.0, true],
	"move": [4, 6, 10.0, true],
	"attack": [7, 7, 10.0, false],
	"hurt": [10, 3, 8.0, false],
	"death": [12, 5, 8.0, false],
}

# Aliados olham para CIMA (de costas para a tela) e inimigos para BAIXO (de frente).
const PLAYER_ANIMS_UP := {
	"idle": [2, 6, 6.0, true],
	"move": [5, 6, 12.0, true],
	"attack": [8, 4, 8.0, false],
	"death": [9, 3, 5.0, false],
}
const SLIME_ANIMS_DOWN := {
	"idle": [0, 4, 6.0, true],
	"move": [3, 6, 10.0, true],
	"attack": [6, 7, 10.0, false],
	"hurt": [9, 3, 8.0, false],
	"death": [12, 5, 8.0, false],
}

# Monstros "Topdown Monsters" (quadros de 80x80): nome: [linha, qtd de frames, fps, loop]
const MONSTER_ANIMS := {
	"idle": [0, 6, 6.0, true],
	"move": [1, 8, 10.0, true],
	"attack": [5, 6, 10.0, false],
	"hurt": [6, 5, 8.0, false],
	"death": [12, 8, 8.0, false],
}

const PLAYER_FRAME_SIZE := 48

## Cores usadas So enquanto os personagens dividem o mesmo sprite (BattlerData.sheet vazio).
const PARTY_TEST_TINTS: Array[Color] = [
	Color(1.0, 1.0, 1.0),
	Color(1.0, 0.72, 0.72),
	Color(0.72, 0.85, 1.0),
	Color(0.75, 1.0, 0.75),
]

const SWORD_HIT_TIME := 0.125 # frame 1 da animacao de ataque a 8 fps
const FP_REGEN_PER_TURN := 1
const DEATH_TIME := 0.95
const STAGE_ZOOM := 2 # NOVO: controle o zoom da batalha aqui (ex: 1.5 a 1.8)

const SLOT_COLOR := Color(0.035, 0.065, 0.12, 0.96)
const BUTTON_COLORS := {
	"battle_btn_a": Color(0.30, 0.69, 0.31),
	"battle_btn_b": Color(0.90, 0.22, 0.21),
	"battle_btn_x": Color(0.12, 0.53, 0.90),
	"battle_btn_y": Color(0.99, 0.85, 0.21),
}

var encounter: BattleEncounter = null
var party: Array[Battler] = []
## O personagem que esta AGINDO agora (as funcoes _do_* usam esta variavel).
var player: Battler = null
var enemies: Array[Battler] = []

var _acted: Array[bool] = [] # quem ja agiu nesta rodada
var _enemy_cursor: int = 0 # qual inimigo ataca a seguir

var _state: State = State.BUSY
var _target_index: int = 0
var _current_button: String = ""
var _vp: Vector2 = Vector2(640.0, 360.0)
var _ground_y: float = 240.0

var _canvas: CanvasLayer
var _stage: Node2D
var _hud: Control
var _command: ActionCommand
var _cursor: Polygon2D
var _fade_rect: ColorRect
var _banner: Label
var _target_label: Label
var _slots: Dictionary = {}
var _charge_tween: Tween = null
var _active_ring: Line2D
var _critical_edges: Node2D
var _fx_actor: Battler
var _trail_clock := 0.0
var _trail_last := Vector2.ZERO

@export_group("Sons de Batalha")
@export var som_dano_inimigo: AudioStream
@export var som_dano_aliado: AudioStream
@export var som_cura: AudioStream
@export var som_magia: AudioStream
@export var som_pulo: AudioStream
@export var som_morte_inimigo: AudioStream
@export var som_morte_aliado: AudioStream
@export var som_vitoria: AudioStream
@export var som_derrota: AudioStream


@export_group("Volumes SFX (dB)")
@export_range(-40.0, 6.0, 0.5) var vol_dano_inimigo: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_dano_aliado: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_cura: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_magia: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_pulo: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_morte_inimigo: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_morte_aliado: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_vitoria: float = 0.0
@export_range(-40.0, 6.0, 0.5) var vol_derrota: float = 0.0

var _ultimo_sfx_msec: Dictionary = {}

func _tocar_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	# Evita estourar o volume quando a rajada acerta vários inimigos no mesmo frame
	var agora := Time.get_ticks_msec()
	var id := stream.get_instance_id()
	if agora - int(_ultimo_sfx_msec.get(id, -1000)) < 40:
		return
	_ultimo_sfx_msec[id] = agora

	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.volume_db = volume_db
	sfx.bus = "SFX"
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

## Chame ANTES de adicionar a cena à arvore.
func setup(new_encounter: BattleEncounter) -> void:
	encounter = new_encounter


func _ready() -> void:
	if encounter == null:
		# Rodando a cena sozinha (F6): encontro de teste.
		encounter = BattleEncounter.new()
		encounter.enemy_ids = ["slime", "slime", "slime_red"]
	_vp = get_viewport().get_visible_rect().size
	_ground_y = _vp.y * 0.66
	_build_layers()
	_build_hud()
	_build_polish()
	_spawn_party()
	_spawn_enemies()
	_refresh_hud()
	_run_battle()
	MusicPlayer.stop_music()
	if encounter.enemy_ids == ["monstro_02", "monstro_03"]:
		MusicPlayer.stream = preload("res://assets/audio/boss.ogg")
	else:
		MusicPlayer.stream = preload("res://assets/audio/fight.ogg")
	MusicPlayer.start_music()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


# ===========================================================================
# Fluxo principal
# ===========================================================================
func _run_battle() -> void:
	await _intro()
	var result := "victory"
	while true:
		_start_round()
		var acted_any := false
		var finished := false
		while _can_anyone_act():
			# 1) um personagem ataca
			var index: int = await _wait_for_action()
			acted_any = true
			# _acted[index] = true
			player = party[index]
			var action: BattleAction = PlayerData.get_action_for_member(index)
			await _execute_action(action)
			_refresh_hud()
			if _alive_enemies().is_empty():
				result = "victory"
				finished = true
				break
			# 2) um inimigo ataca um personagem sorteado
			await _enemy_turn()
			if _party_member_defeated():
				result = "defeat"
				finished = true
				break
		if finished:
			break
		if not acted_any:
			# Ninguem conseguiu agir (sem fôlego): um inimigo ataca para o jogo andar.
			await _enemy_turn()
			if _party_member_defeated():
				result = "defeat"
				break
	await _outro(result)
	_finish(result)


func _intro() -> void:
	_fade_rect.modulate.a = 1.0
	for e in enemies:
		e.position.x = -140.0 # ALTERADO: antes era -40.0
	_fade(0.0, 0.4)
	for e in enemies:
		e.move_to(e.home_position, 0.6)
		await _wait(0.12)
	await _wait(0.6)
	for e in enemies:
		e.play_anim("idle")
	_transition_scan(Color(0.12, 0.92, 0.88))
	_show_banner("BATALHA!", Color.WHITE)
	await _wait(0.9)
	_hide_banner()


func _outro(result: String) -> void:
	_state = State.BUSY
	_update_slots()
	_update_target_label()
	if result == "victory":
		_tocar_sfx(som_vitoria, vol_vitoria) # NOVO
		for m in _alive_party():
			m.play_anim("idle")
		_transition_scan(Color.GOLD)
		_show_banner("VITÓRIA!", Color.GOLD)
	else:
		_show_banner("DERROTA...", Color(1.0, 0.4, 0.4))
		_tocar_sfx(som_derrota, vol_derrota) # NOVO
	await _wait(1.4)
	await _fade(1.0, 0.4)


func _finish(result: String) -> void:
	for i in party.size():
		PlayerData.party_hp[i] = party[i].hp
		PlayerData.party_fp[i] = party[i].fp
	if not party.is_empty():
		PlayerData.hp = maxi(party[0].hp, 1)
		PlayerData.fp = party[0].fp
	Engine.time_scale = 1.0
	battle_finished.emit(result)
	if get_tree().current_scene == self:
		# Cena rodando sozinha (F6): reinicia para testar de novo.
		await _wait(0.3)
		PlayerData.heal_full()
		get_tree().reload_current_scene()


# ===========================================================================
# Turno do jogador
# ===========================================================================
func _start_round() -> void:
	# _acted.clear()
	for m in party:
		# _acted.append(not m.is_alive())
		if m.is_alive():
			m.fp = mini(m.fp + FP_REGEN_PER_TURN, m.max_fp)
	_refresh_hud()


func _can_anyone_act() -> bool:
	for i in party.size():
		# if _acted[i] or not party[i].is_alive():
		if not party[i].is_alive():
			continue
		var action: BattleAction = PlayerData.get_action_for_member(i)
		if action != null and action.fp_cost <= party[i].fp:
			return true
	return false


func _wait_for_action() -> int:
	_state = State.WAIT_PLAYER
	_update_slots()
	_update_target_label()
	var chosen: int = await action_chosen
	_state = State.BUSY
	_update_slots()
	_update_target_label()
	return chosen


func _unhandled_input(event: InputEvent) -> void:
	if _state != State.WAIT_PLAYER:
		return
	# ALTERADO: aceita cima/baixo alem de esquerda/direita para navegar na coluna
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		_change_target(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		_change_target(1)
	else:
		for btn: String in PlayerData.BUTTONS:
			if event.is_action_pressed(btn):
				_try_action(btn)
				break


func _try_action(btn: String) -> void:
	var index: int = PlayerData.get_member_index_for_button(btn)
	if index < 0 or index >= party.size():
		return
	var member: Battler = party[index]
	var action: BattleAction = PlayerData.get_action_for_member(index)
	# if action == null or not member.is_alive() or _acted[index]:
	if action == null or not member.is_alive():
		return
	if action.fp_cost > member.fp:
		_pulse_slot(btn, Color(0.9, 0.2, 0.2))
		member.float_text("Sem fôlego!", Color(1.0, 0.5, 0.5))
		return
	_current_button = btn
	_pulse_slot(btn, Color(1.0, 1.0, 0.6))
	get_viewport().set_input_as_handled()
	action_chosen.emit(index)


func _change_target(dir: int) -> void:
	var alive := _alive_enemies()
	if alive.size() <= 1:
		return
	_target_index = posmod(_target_index + dir, alive.size())
	_update_target_label()


func _execute_action(action: BattleAction) -> void:
	_fx_actor = player
	_trail_last = player.position
	player.fp = maxi(0, player.fp - action.fp_cost)
	_refresh_hud()
	_command.set_buttons([_current_button])
	match action.style:
		BattleAction.Style.JUMP:
			await _do_jump(action)
		BattleAction.Style.MELEE:
			await _do_melee(action)
		BattleAction.Style.RANGED:
			await _do_ranged(action)
		BattleAction.Style.SUPPORT:
			await _do_support(action)
	player.play_anim("idle")
	_fx_actor = null


# --- Pulo: SYNC (aperta ao pousar) ------------------------------------------
func _do_jump(action: BattleAction) -> void:
	var target := _selected_enemy()
	if target == null:
		return
	# ALTERADO: para 64px à DIREITA do inimigo (eixo X) antes de saltar sobre ele
	await player.move_to(target.position + Vector2(64.0, 0.0), 0.45)
	player.hold_pose("attack", 0)
	var land := target.position + Vector2(0.0, -target.head_height)
	_tocar_sfx(som_pulo, vol_pulo) # NOVO
	# Sem await: o pulo acontece enquanto o command espera o aperto.
	player.hop_to(land, 0.55, 56.0, true)
	var result: ActionCommand.Resultado = await _command.timing_sincronizado(player.impact)
	_hit_enemy(target, _player_damage(action, result, target), result)
	await _hitstop(0.05)
	await player.hop_to(player.home_position, 0.5, 30.0)
	player.play_anim("idle")
	await _resolve_deaths()


# --- Espada: BAR (cursor na zona dourada) -----------------------------------
func _do_melee(action: BattleAction) -> void:
	var target := _selected_enemy()
	if target == null:
		return
	# ALTERADO: aproxima no eixo X, parando 32px à DIREITA do inimigo
	await player.move_to(target.position + Vector2(32.0, 0.0), 0.4)
	player.play_anim("idle")
	var result: ActionCommand.Resultado = await _command.timing_barra(1.1, 0.72, 0.045, 0.11)
	player.play_anim("attack")
	await _wait(SWORD_HIT_TIME)
	_hit_enemy(target, _player_damage(action, result, target), result)
	await _hitstop(0.05)
	await _wait(0.35)
	await player.move_to(player.home_position, 0.4)
	player.play_anim("idle")
	await _resolve_deaths()


# --- Rajada: MASH em todos os inimigos --------------------------------------
func _do_ranged(action: BattleAction) -> void:
	var targets := _alive_enemies()
	if targets.is_empty():
		return
	player.hold_pose("attack", 0)
	_start_charge_effect()
	var result: ActionCommand.Resultado = await _command.apertar_varias(2.0, 12)
	_stop_charge_effect()
	player.play_anim("attack")
	await _wait(SWORD_HIT_TIME)
	_tocar_sfx(som_magia, vol_magia) # NOVO
	for t in targets:
		_fire_projectile(t)
	await _wait(0.32)
	for t in targets:
		_hit_enemy(t, _player_damage(action, result, t), result)
	await _hitstop(0.06)
	await _wait(0.4)
	player.play_anim("idle")
	await _resolve_deaths()


# --- Curar: BAR em si mesmo -------------------------------------------------
func _do_support(action: BattleAction) -> void:
	player.play_anim("idle")
	await _wait(0.25)
	var result: ActionCommand.Resultado = await _command.timing_barra(1.4, 0.7, 0.07, 0.16)
	var amount := action.power + _bonus(result)
	# Cura quem usou e, alem dele, o aliado com menos vida (se houver outro).
	var targets: Array[Battler] = [player]
	var other: Battler = _lowest_hp_ally(player)
	if other != null:
		targets.append(other)
	for m in targets:
		_fx_burst(m, Color(0.45, 1.0, 0.35), true)
		m.heal(amount)
		m.flash(Color(0.5, 1.0, 0.6), 0.5)
		m.float_text("+%d" % amount, Color(0.5, 1.0, 0.6))
	_tocar_sfx(som_cura, vol_cura) # NOVO
	await _wait(0.7)


# ===========================================================================
# Turno dos inimigos
# ===========================================================================
func _enemy_turn() -> void:
	var alive := _alive_enemies()
	if alive.is_empty() or _alive_party().is_empty():
		return
	await _wait(0.3)
	_enemy_cursor = posmod(_enemy_cursor, alive.size())
	var e: Battler = alive[_enemy_cursor]
	_enemy_cursor += 1
	await _enemy_attack(e)
	await _wait(0.2)


func _enemy_attack(e: Battler) -> void:
	var victim: Battler = _pick_victim()
	if victim == null:
		return
	# ALTERADO: inimigo para 26px à ESQUERDA do aliado ao atacar
	var contact := victim.position + Vector2(-26.0, 0.0)
	_command.set_buttons(PlayerData.BUTTONS) # qualquer botao de batalha defende
	# ALTERADO: usa to_global() para o alerta acompanhar o zoom do palco
	_command.posicao_alerta = _stage.to_global(e.position + Vector2(0.0, -(e.head_height + 20.0)))
	_command.piscar_alerta(e.data.windup)
	await e.squash(e.data.windup)
	# Sem await: o salto acontece enquanto o jogador tenta defender.
	e.hop_attack(contact)
	var guard: ActionCommand.Resultado = await _command.defender(e.impact, 0.22, 0.07)

	var damage := maxi(0, e.attack - victim.defense)
	match guard:
		ActionCommand.Resultado.PERFEITO:
			damage = 0
		ActionCommand.Resultado.BOM:
			damage = maxi(0, damage - 1)
	if guard == ActionCommand.Resultado.PERFEITO:
		victim.fp = mini(victim.max_fp, victim.fp + 2)
	elif guard == ActionCommand.Resultado.BOM:
		victim.fp = mini(victim.max_fp, victim.fp + 1)
	_hit_player(victim, damage, guard)
	_refresh_hud()
	await _hitstop(0.06)
	_check_party_deaths()

	await _wait(0.25)
	await e.hop_to(e.home_position, 0.35, 26.0)
	e.play_anim("idle")


# ===========================================================================
# Dano e efeitos
# ===========================================================================
func _bonus(result: ActionCommand.Resultado) -> int:
	match result:
		ActionCommand.Resultado.PERFEITO:
			return 2
		ActionCommand.Resultado.BOM:
			return 1
	return 0


func _player_damage(action: BattleAction, result: ActionCommand.Resultado, target: Battler) -> int:
	return maxi(1, action.power + _bonus(result) + PlayerData.attack_bonus + player.attack - target.defense)


func _hit_enemy(target: Battler, damage: int, result: ActionCommand.Resultado) -> void:
	var impact_color := Color(0.15, 0.75, 1.0)
	if player.display_name.to_lower() == "astra":
		impact_color = Color(1.0, 0.2, 0.55)
	elif player.display_name.to_lower() == "bram":
		impact_color = Color(0.1, 1.0, 0.9)
	_fx_burst(target, impact_color)
	if result == ActionCommand.Resultado.PERFEITO:
		_fx_burst(target, Color(1.0, 0.85, 0.25), true)
		target.float_text("PERFEITO!", Color.GOLD, -30.0)
	target.take_damage(damage)
	target.play_hit()
	_tocar_sfx(som_dano_inimigo, vol_dano_inimigo) # NOVO
	var color := Color.WHITE
	if result == ActionCommand.Resultado.PERFEITO:
		color = Color(1.0, 0.92, 0.35)
	target.float_text(str(damage), color)
	if result == ActionCommand.Resultado.PERFEITO or damage >= 5:
		_shake(2.0 + damage * 0.6, 0.18)


func _hit_player(victim: Battler, damage: int, guard: ActionCommand.Resultado) -> void:
	if guard == ActionCommand.Resultado.PERFEITO:
		_fx_burst(victim, Color(0.2, 0.75, 1.0), true)
		victim.flash(Color(1.0, 1.0, 0.7), 0.3)
		victim.float_text("SUPER GUARDA!", Color(1.0, 0.92, 0.35))
		_shake(1.5, 0.1)
		return
	victim.take_damage(damage)
	victim.play_hit()
	if damage > 0:
		_fx_burst(victim, Color(1.0, 0.18, 0.25))
	if guard == ActionCommand.Resultado.BOM:
		victim.float_text("GUARDA -%d" % damage, Color(0.6, 1.0, 0.6))
	else:
		victim.float_text("-%d" % damage, Color(1.0, 0.4, 0.4))
	_shake(2.0 + damage * 0.8, 0.2)


## Personagens que chegaram a 0 de vida caem (ficam deitados ate o fim da batalha).
func _check_party_deaths() -> void:
	for m in party:
		if not m.is_alive() and not m.is_dying:
			m.die(false)
			_tocar_sfx(som_morte_aliado, vol_morte_aliado) # NOVO


func _resolve_deaths() -> void:
	var dying: Array[Battler] = []
	for e in enemies:
		if not e.is_alive():
			dying.append(e)
	if dying.is_empty():
		return
	_tocar_sfx(som_morte_inimigo, vol_morte_inimigo) # NOVO
	for e in dying:
		enemies.erase(e)
		_fx_burst(e, Color(0.65, 0.85, 1.0))
		e.die()
	await _wait(DEATH_TIME)


func _shake(strength: float, duration: float) -> void:
	var base := _stage_base_pos() # NOVO: guarda a posicao base do zoom
	var tw := create_tween()
	var steps := 6
	for i in steps:
		var off := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(_stage, "position", base + off, duration / steps) # ALTERADO
	tw.tween_property(_stage, "position", base, 0.03) # ALTERADO


func _hitstop(duration: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func _start_charge_effect() -> void:
	_stop_charge_effect()
	_charge_tween = create_tween().set_loops()
	_charge_tween.tween_property(player.sprite, "modulate", Color(1.0, 0.9, 0.3), 0.12)
	_charge_tween.tween_property(player.sprite, "modulate", player._tint, 0.12)


func _stop_charge_effect() -> void:
	if _charge_tween != null:
		_charge_tween.kill()
		_charge_tween = null
	if player != null and player.sprite != null:
		player.sprite.modulate = player._tint


func _fire_projectile(target: Battler) -> void:
	var shot := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 12:
		var angle := TAU * i / 12.0
		points.append(Vector2(cos(angle), sin(angle)) * 5.0)
	shot.polygon = points
	shot.color = Color(0.15, 1.0, 0.95)
	shot.scale = Vector2(2.0, 0.65)
	shot.z_index = 70
	# ALTERADO: projetil sai da frente do personagem (esquerda) na altura do torso
	shot.position = player.position + Vector2(-16.0, -player.head_height * 0.6)
	_stage.add_child(shot)
	var end := target.position + Vector2(0.0, -target.head_height * 0.5)
	var tw := shot.create_tween()
	tw.tween_property(shot, "position", end, 0.3)
	tw.tween_callback(shot.queue_free)


# ===========================================================================
# Utilidades
# ===========================================================================
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

## ALTERADO: substitui _row_x. Calcula o Y para alinhar em coluna acima da HUD.
func _col_y(i: int, count: int, spacing: float) -> float:
	var floor_center_y := (_vp.y - 78.0) * 0.585
	return floor_center_y + (i - (count - 1) / 2.0) * spacing

## NOVO: calcula o deslocamento para o zoom ficar centrado acima da HUD.
func _stage_base_pos() -> Vector2:
	var focus := Vector2(_vp.x * 0.5, (_vp.y - 78.0) * 0.5)
	return focus * (1.0 - STAGE_ZOOM)

func _party_member_defeated() -> bool:
	for member in party:
		if not member.is_alive():
			return true
	return false


func _alive_party() -> Array[Battler]:
	var result: Array[Battler] = []
	for m in party:
		if m.is_alive():
			result.append(m)
	return result


## Quem os inimigos atacam: um personagem vivo sorteado.
func _pick_victim() -> Battler:
	var alive := _alive_party()
	if alive.is_empty():
		return null
	return alive[randi() % alive.size()]


## Aliado vivo com a menor proporcao de vida (ignora o personagem "exclude"). Null se nao houver.
func _lowest_hp_ally(exclude: Battler = null) -> Battler:
	var best: Battler = null
	var best_ratio := 2.0
	for m in _alive_party():
		if m == exclude:
			continue
		var ratio := float(m.hp) / float(maxi(m.max_hp, 1))
		if ratio < best_ratio:
			best_ratio = ratio
			best = m
	return best


func _alive_enemies() -> Array[Battler]:
	var result: Array[Battler] = []
	for e in enemies:
		if e.is_alive():
			result.append(e)
	return result


func _selected_enemy() -> Battler:
	var alive := _alive_enemies()
	if alive.is_empty():
		return null
	_target_index = clampi(_target_index, 0, alive.size() - 1)
	return alive[_target_index]


func _fade(to_alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", to_alpha, duration)
	await tw.finished


func _process(_delta: float) -> void:
	_update_polish(_delta)
	if _cursor == null:
		return
	var target: Battler = null
	if _state == State.WAIT_PLAYER:
		target = _selected_enemy()
	_cursor.visible = target != null
	if target != null:
		var bob := sin(Time.get_ticks_msec() / 1000.0 * 7.0) * 2.5
		_cursor.position = target.position + Vector2(0.0, -(target.head_height + 14.0) + bob)


# ===========================================================================
# Montagem da cena (tudo por codigo)
# ===========================================================================
func _build_layers() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 20
	add_child(_canvas)
	
	

	# Chao visto de cima: um gramado na tela inteira, com tufos de grama.
	#var grass := ColorRect.new()
	#grass.color = Color(0.36, 0.64, 0.30)
	#grass.size = _vp
	#_canvas.add_child(grass)
	#var rng := RandomNumberGenerator.new()
	#rng.seed = 7
	#for i in 70:
		#var tuft := ColorRect.new()
		#tuft.color = Color(0.30, 0.56, 0.25) if i % 2 == 0 else Color(0.42, 0.70, 0.35)
		#tuft.size = Vector2(rng.randi_range(4, 9), 2.0)
		#tuft.position = Vector2(rng.randf_range(0.0, _vp.x), rng.randf_range(0.0, _vp.y))
		#_canvas.add_child(tuft)


	_stage = Node2D.new()
	_stage.y_sort_enabled = true
	_stage.scale = Vector2.ONE * STAGE_ZOOM # NOVO: aplica o zoom no palco
	_stage.position = _stage_base_pos()     # NOVO: centraliza o zoom na arena
	_canvas.add_child(_stage)
	
	# NOVO: substitui o gramado verde pela cena de fundo.
	var arena_path: String = encounter.get_meta("arena_scene", "res://scenes/battle/battle_arena.tscn")
	if ResourceLoader.exists(arena_path):
		var arena: Node2D = load(arena_path).instantiate()
		arena.z_index = -10 # mantem o cenario atras dos personagens (0) e do cursor (60)
		_stage.add_child(arena)
	else:
		push_warning("Cenario nao encontrado em: " + arena_path)

	_cursor = Polygon2D.new()
	_cursor.polygon = PackedVector2Array([Vector2(-6.0, -9.0), Vector2(6.0, -9.0), Vector2(0.0, 0.0)])
	_cursor.color = Color(1.0, 0.9, 0.2)
	_cursor.z_index = 60
	_cursor.visible = false
	_stage.add_child(_cursor)

	_hud = Control.new()
	_hud.size = _vp
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_hud)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.size = _vp
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_fade_rect)

	# O command precisa ficar numa camada acima da batalha.
	_command = ActionCommand.new()
	_command.camada = 25
	add_child(_command)


func _build_hud() -> void:
	# HUD cyberpunk: reservas individuais, sem alterar a lógica de combate.
	var count := PlayerData.BUTTONS.size()
	var gap := 6.0
	var slot_h := 80.0
	var width := (_vp.x - 12.0 - gap * (count - 1)) / count
	for i in count:
		var btn: String = PlayerData.BUTTONS[i]
		var slot := ColorRect.new()
		slot.position = Vector2(6.0 + i * (width + gap), _vp.y - slot_h - 6.0)
		slot.size = Vector2(width, slot_h)
		slot.color = SLOT_COLOR
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud.add_child(slot)
		var frame := Line2D.new()
		frame.points = PackedVector2Array([Vector2(0, 9), Vector2(9, 0), Vector2(width - 1, 0), Vector2(width - 1, slot_h - 9), Vector2(width - 10, slot_h - 1), Vector2(0, slot_h - 1), Vector2(0, 9)])
		frame.width = 1.0
		frame.default_color = Color(0.12, 0.92, 0.88)
		slot.add_child(frame)
		var strip := ColorRect.new()
		strip.color = BUTTON_COLORS[btn]
		strip.position = Vector2(0, 10)
		strip.size = Vector2(3.0, slot_h - 20.0)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(strip)
		var accent := ColorRect.new()
		accent.color = Color(1.0, 0.18, 0.48)
		accent.position = Vector2(width - 35.0, slot_h - 3.0)
		accent.size = Vector2(25.0, 2.0)
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(accent)
		var label := _make_label(slot, "", 12, Color(0.48, 1.0, 0.96), Vector2(8, 2))
		var hp_text := _make_label(slot, "", 10, Color(1.0, 0.66, 0.78), Vector2(8, 19))
		var fp_text := _make_label(slot, "", 10, Color(0.48, 1.0, 0.96), Vector2(8, 38))
		var action_text := _make_label(slot, "", 10, Color.WHITE, Vector2(8, 57))
		var bar_w := width - 16.0
		var hp_fill := _make_bar(slot, Vector2(8, 32), bar_w, Color(1.0, 0.20, 0.45))
		var fp_fill := _make_bar(slot, Vector2(8, 51), bar_w, Color(0.12, 0.92, 0.88))
		_slots[btn] = {"panel": slot, "label": label, "hp": hp_fill, "fp": fp_fill, "hp_text": hp_text, "fp_text": fp_text, "action_text": action_text}

	_target_label = _make_label(_hud, "", 12, Color.WHITE, Vector2(0.0, _vp.y - slot_h - 28.0))
	_target_label.custom_minimum_size = Vector2(_vp.x, 0.0)
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_banner = _make_label(_hud, "", 30, Color.WHITE, Vector2(0.0, _vp.y * 0.28))
	_banner.custom_minimum_size = Vector2(_vp.x, 0.0)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.modulate.a = 0.0


func _make_label(parent: Node, text: String, font_size: int, color: Color, pos: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	parent.add_child(label)
	return label


func _make_bar(parent: Node, pos: Vector2, width: float, color: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.13, 0.22, 0.95)
	bg.position = pos
	bg.size = Vector2(width, 5.0)
	parent.add_child(bg)
	var fill := ColorRect.new()
	fill.color = color
	fill.size = Vector2(width, 5.0)
	fill.set_meta("full_width", width)
	bg.add_child(fill)
	for i in range(1, 12):
		var tick := ColorRect.new()
		tick.color = Color(0.06, 0.09, 0.15, 0.85)
		tick.position = Vector2(width * i / 12.0, 0)
		tick.size = Vector2(1, 5)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(tick)
	return fill


func _set_bar(fill: ColorRect, ratio: float) -> void:
	var full: float = fill.get_meta("full_width")
	fill.size.x = full * clampf(ratio, 0.0, 1.0)


func _refresh_hud() -> void:
	if party.is_empty():
		return
	_update_slots()


func _update_slots() -> void:
	if party.is_empty():
		return
	for i in PlayerData.BUTTONS.size():
		var btn: String = PlayerData.BUTTONS[i]
		var entry: Dictionary = _slots[btn]
		var label: Label = entry["label"]
		var panel: ColorRect = entry["panel"]
		var hp_fill: ColorRect = entry["hp"]
		var fp_fill: ColorRect = entry["fp"]
		var head := ""
		var member_index := PlayerData.get_member_index_for_button(btn)
		if member_index < 0 or member_index >= party.size():
			label.text = head + "-\n" + PlayerData.button_hint(btn)
			panel.modulate.a = 0.3
			continue
		var member: Battler = party[member_index]
		var action: BattleAction = PlayerData.get_action_for_member(member_index)
		_set_bar(hp_fill, float(member.hp) / float(maxi(member.max_hp, 1)))
		_set_bar(fp_fill, float(member.fp) / float(maxi(member.max_fp, 1)))
		var line2 := "-"
		if action != null:
			line2 = action.display_name
		line2 += "  " + PlayerData.button_hint(btn).split(" / ")[0]
		if action != null and action.fp_cost > 0:
			line2 += "  -%d" % action.fp_cost
		label.text = member.display_name.to_upper()
		var hp_text: Label = entry["hp_text"]
		var fp_text: Label = entry["fp_text"]
		var action_text: Label = entry["action_text"]
		hp_text.text = "VIDA %d/%d" % [member.hp, member.max_hp]
		fp_text.text = "FÔLEGO %d/%d" % [member.fp, member.max_fp]
		action_text.text = line2
		# var acted: bool = i < _acted.size() and _acted[i]
		# var usable := member.is_alive() and not acted and action != null and action.fp_cost <= member.fp
		var usable := member.is_alive() and action != null and action.fp_cost <= member.fp
		if _state == State.WAIT_PLAYER and usable:
			panel.modulate.a = 1.0
		else:
			panel.modulate.a = 0.72


func _pulse_slot(btn: String, color: Color) -> void:
	var entry: Dictionary = _slots[btn]
	var panel: ColorRect = entry["panel"]
	panel.color = color
	var tw := create_tween()
	tw.tween_property(panel, "color", SLOT_COLOR, 0.25)


func _update_target_label() -> void:
	var t := _selected_enemy()
	if _state != State.WAIT_PLAYER or t == null:
		_target_label.text = ""
		return
	var info := "%s   %d/%d" % [t.display_name, t.hp, t.max_hp]
	if _alive_enemies().size() > 1:
		info = "<   " + info + "   >"
	_target_label.text = info


func _show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.15)


func _hide_banner() -> void:
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 0.0, 0.25)


# ===========================================================================
# Personagens
# ===========================================================================
func _make_frames(texture_path: String, frame_size: int, anims: Dictionary) -> SpriteFrames:
	var texture: Texture2D = load(texture_path)
	return SpriteSheet.build_frames(texture, frame_size, anims)


func _spawn_party() -> void:
	var count := mini(PlayerData.party_data.size(), PlayerData.BUTTONS.size())
	for i in count:
		var d: BattlerData = PlayerData.party_data[i]
		var m := Battler.new()
		m.display_name = d.nome
		m.is_player = true
		m.max_hp = d.hp_max
		m.hp = clampi(PlayerData.party_hp[i], 1, d.hp_max) # quem caiu volta com pelo menos 1 de vida
		m.max_fp = d.fp_max
		m.fp = clampi(PlayerData.party_fp[i], 0, d.fp_max)
		m.defense = PlayerData.defense
		m.attack = 1 if d.nome == "Kai" else 0
		m.head_height = 24.0 * 1.15	
		# Formação em bloco escalonado 2x2 no lado direito, evitando uma fileira.
		var party_row: int = floori(float(i) / 2.0)
		var party_col: int = i % 2
		var party_center_y := (_vp.y - 78.0) * 0.60
		m.home_position = Vector2(
			_vp.x * 0.60 + party_col * 64.0,
			party_center_y + (party_row - 0.5) * 62.0 + party_col * 6.0
		)
		m.position = m.home_position
		_stage.add_child(m)

		var tint: Color = d.tint
		var party_frames: SpriteFrames
		if d.nome in ["Kai", "Astra", "Bram"]:
			party_frames = _build_companion_battle_frames(d.nome)
		elif d.idle_sheet != null and d.walk_sheet != null:
			party_frames = _build_townsperson_battle_frames(d.idle_sheet, d.walk_sheet)
		else:
			var sheet: Texture2D = d.sheet
			if sheet == null:
				sheet = load(PLAYER_TEXTURE)
				tint = PARTY_TEST_TINTS[i]
			party_frames = SpriteSheet.build_frames(sheet, PLAYER_FRAME_SIZE, PLAYER_ANIMS)
		# Os novos sprites têm quadros de 48x48; flip horizontal faz a party olhar para os inimigos.
		if d.nome in ["Kai", "Astra", "Bram"]:
			m.setup_sprite(party_frames, -23.0, true, tint, 0.96 * 1.15)
		else:
			m.setup_sprite(party_frames, -19.0, true, tint, 1.2 * 1.15)
		
		m.create_hp_bar(28.0, 3.0) # barrinha de vida embaixo dos pes
		# ALTERADO: renderiza a fonte maior e aplica escala inversa para nao pixelar com o zoom
		var name_label := _make_label(m, d.nome, roundi(9 * STAGE_ZOOM), Color.WHITE, Vector2(-30.0, 9.0))
		name_label.custom_minimum_size = Vector2(60.0 * STAGE_ZOOM, 0.0)
		name_label.scale = Vector2.ONE / STAGE_ZOOM
		name_label.add_theme_constant_override("outline_size", roundi(3 * STAGE_ZOOM))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.hp_changed.connect(_refresh_hud)
		party.append(m)
	player = party[0]


func _build_companion_battle_frames(character_name: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var path := "res://assets/companions/battle/%s/" % character_name
	_add_townsperson_animation(frames, "idle", load(path + "idle.png"), true, 6.0)
	_add_townsperson_animation(frames, "move", load(path + "run.png"), true, 12.0)
	_add_townsperson_animation(frames, "attack", load(path + "attack1.png"), false, 12.0)
	_add_townsperson_animation(frames, "hurt", load(path + "hurt.png"), false, 8.0)
	_add_townsperson_animation(frames, "death", load(path + "death.png"), false, 8.0)
	return frames


func _build_townsperson_battle_frames(idle_texture: Texture2D, walk_texture: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	_add_townsperson_animation(frames, "idle", idle_texture, true, 6.0)
	_add_townsperson_animation(frames, "move", walk_texture, true, 10.0)
	_add_townsperson_animation(frames, "attack", idle_texture, false, 8.0)
	_add_townsperson_animation(frames, "death", idle_texture, false, 5.0, 1)
	return frames


func _add_townsperson_animation(frames: SpriteFrames, animation_name: String,
		texture: Texture2D, looping: bool, fps: float, max_frames: int = -1) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_loop(animation_name, looping)
	frames.set_animation_speed(animation_name, fps)
	var count := int(texture.get_width() / 48)
	if max_frames > 0:
		count = mini(count, max_frames)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * 48, 0, 48, 48)
		frames.add_frame(animation_name, atlas)


var _monster_frames: Dictionary = {} # sheet_path -> SpriteFrames (evita remontar para cada cópia)


func _get_monster_frames(data: EnemyData) -> SpriteFrames:
	if not _monster_frames.has(data.sheet_path):
		_monster_frames[data.sheet_path] = _make_frames(data.sheet_path, data.frame_size, MONSTER_ANIMS)
	return _monster_frames[data.sheet_path]


func _spawn_enemies() -> void:
	# ALTERADO: usa SLIME_ANIMS (lateral) olhando para a direita
	var slime_frames := _make_frames(SLIME_TEXTURE, 32, SLIME_ANIMS)
	var count := encounter.enemy_ids.size()
	for i in count:
		var enemy_id: String = encounter.enemy_ids[i]
		if encounter.enemy_ids == ["monstro_02", "monstro_03"]:
			enemy_id = "ogro_final_grande" if i == 0 else "ogro_final_pequeno"
		var data: EnemyData = EnemyDatabase.get_enemy(enemy_id)
		var e := Battler.new()
		e.data = data
		e.display_name = data.display_name
		var hp_mult: float = encounter.get_meta("hp_mult", 1.0)
		var def_bonus: int = encounter.get_meta("defense_bonus", 0)
		e.max_hp = roundi(data.max_hp * hp_mult)
		e.hp = e.max_hp
		e.attack = data.attack
		e.defense = data.defense + def_bonus
		e.head_height = data.head_height * data.sprite_scale * 1.15
		# Formação inimiga também escalonada, com posições alternadas em profundidade.
		var enemy_row: int = floori(float(i) / 2.0)
		var enemy_col: int = i % 2
		var enemy_center_y := (_vp.y - 78.0) * 0.585
		e.home_position = Vector2(
			_vp.x * 0.36 + enemy_col * 34.0,
			enemy_center_y + (enemy_row - (ceil(float(count) / 2.0) - 1.0) / 2.0) * 58.0 + enemy_col * 14.0
		)
		e.position = e.home_position
		_stage.add_child(e)
		
		var frames: SpriteFrames = slime_frames
		if data.sheet_path != "":
			frames = _get_monster_frames(data)
		e.setup_sprite(frames, data.sprite_offset_y, data.face_left, data.tint, data.sprite_scale * 1.15)
		e.create_hp_bar(34.0, -(e.head_height + 9.0))
		enemies.append(e)


# Efeitos apenas visuais: sem await, sem alterar dano ou action commands.
func _fx_burst(target: Battler, tint: Color, ring: bool = false) -> void:
	var center := target.position + Vector2(0.0, -target.head_height * 0.5)
	var fx := Node2D.new()
	fx.position = center
	fx.z_index = 65
	_stage.add_child(fx)
	var tw := fx.create_tween().set_parallel(true)
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var direction := Vector2(cos(angle), sin(angle))
		var spark := Polygon2D.new()
		spark.polygon = PackedVector2Array([Vector2(-2, -1), Vector2(3, -1), Vector2(3, 1), Vector2(-2, 1)])
		spark.color = tint.lerp(Color.WHITE, 0.25 if i % 3 == 0 else 0.0)
		spark.rotation = angle
		spark.position = direction * 4.0
		fx.add_child(spark)
		tw.tween_property(spark, "position", direction * (18.0 + float(i % 3) * 5.0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if ring:
		var outline := Line2D.new()
		outline.width = 1.5
		outline.default_color = tint
		for i in range(25):
			var angle := TAU * float(i) / 24.0
			outline.add_point(Vector2(cos(angle), sin(angle)) * 10.0)
		fx.add_child(outline)
		tw.tween_property(outline, "scale", Vector2(2.2, 2.2), 0.32)
	tw.tween_property(fx, "modulate:a", 0.0, 0.36)
	tw.finished.connect(fx.queue_free)


# Polimento visual: não altera entradas, dano ou tempo de acerto.
func _build_polish() -> void:
	_active_ring = Line2D.new()
	_active_ring.width = 1.5
	_active_ring.default_color = Color(0.15, 0.95, 1.0, 0.85)
	_active_ring.z_index = -1
	for i in range(33):
		var angle := TAU * float(i) / 32.0
		_active_ring.add_point(Vector2(cos(angle) * 18.0, sin(angle) * 5.0))
	_stage.add_child(_active_ring)
	_active_ring.hide()
	_critical_edges = Node2D.new()
	_hud.add_child(_critical_edges)
	for i in range(4):
		var edge := Line2D.new()
		var corner := Vector2(3.0 if i % 2 == 0 else _vp.x - 3.0, 3.0 if i < 2 else _vp.y - 3.0)
		var dx := 1.0 if i % 2 == 0 else -1.0
		var dy := 1.0 if i < 2 else -1.0
		edge.points = PackedVector2Array([corner + Vector2(dx * 28.0, 0), corner, corner + Vector2(0, dy * 20.0)])
		edge.width = 2.0
		edge.default_color = Color(0.12, 0.92, 0.88, 0.7)
		_hud.add_child(edge)
		var warning := edge.duplicate() as Line2D
		warning.width = 4.0
		warning.default_color = Color(1.0, 0.12, 0.22)
		_critical_edges.add_child(warning)
	_critical_edges.hide()

func _update_polish(delta: float) -> void:
	if not is_instance_valid(_active_ring):
		return
	var critical := false
	for m in party:
		if m.is_alive() and float(m.hp) / float(maxi(m.max_hp, 1)) < 0.25:
			critical = true
	_critical_edges.visible = critical
	_critical_edges.modulate.a = 0.35 + 0.3 * sin(Time.get_ticks_msec() * 0.004)
	_active_ring.visible = is_instance_valid(_fx_actor)
	if not is_instance_valid(_fx_actor):
		return
	_active_ring.position = _fx_actor.position
	_trail_clock += delta
	if _trail_clock < 0.055 or _fx_actor.position.distance_to(_trail_last) < 5.0:
		return
	_trail_clock = 0.0
	_trail_last = _fx_actor.position
	var source := _fx_actor.sprite
	if not is_instance_valid(source) or source.sprite_frames == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = source.sprite_frames.get_frame_texture(source.animation, source.frame)
	ghost.offset = source.offset
	ghost.flip_h = source.flip_h
	ghost.scale = source.scale
	ghost.position = _fx_actor.position + source.position
	ghost.modulate = Color(0.25, 0.85, 1.0, 0.28)
	ghost.z_index = -1
	_stage.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tw.finished.connect(ghost.queue_free)

func _transition_scan(tint: Color) -> void:
	var scan := ColorRect.new()
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scan.color = Color(tint.r, tint.g, tint.b, 0.45)
	scan.size = Vector2(_vp.x, 3.0)
	_hud.add_child(scan)
	var tw := scan.create_tween().set_parallel(true)
	tw.tween_property(scan, "position:y", _vp.y, 0.45)
	tw.tween_property(scan, "modulate:a", 0.0, 0.45)
	tw.finished.connect(scan.queue_free)
