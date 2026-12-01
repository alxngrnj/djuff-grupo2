extends Node
## Autoload "BattleLauncher": abre a cena de batalha POR CIMA do mundo atual,
## congela o mundo enquanto dura e devolve o resultado ("victory" ou "defeat").
##
## Uso:  var result: String = await BattleLauncher.start_battle(encounter)

signal battle_started
signal battle_ended(result: String)

const BATTLE_SCENE_PATH := "res://scenes/battle/battle.tscn"
const ENCOUNTER_SHADER_PATH := "res://scripts/battle/encounter_transition.gdshader"

var in_battle: bool = false

var _battle = null # sem tipo: usamos o sinal/método da cena por nome


func start_battle(encounter: BattleEncounter) -> String:
	if in_battle:
		return ""
	in_battle = true
	Sound.play_music_context("battle")

	var world: Node = get_tree().current_scene
	if world != null:
		world.process_mode = Node.PROCESS_MODE_DISABLED

	var transition: Dictionary = await _show_encounter_transition()
	var packed: PackedScene = load(BATTLE_SCENE_PATH)
	_battle = packed.instantiate()
	_battle.setup(encounter)
	get_tree().root.add_child(_battle)
	battle_started.emit()

	var fade_out: Tween = transition["overlay"].create_tween()
	fade_out.tween_property(transition["effect"], "modulate:a", 0.0, 0.18)
	await fade_out.finished
	transition["overlay"].queue_free()

	var result: String = await _battle.battle_finished

	_battle.queue_free()
	_battle = null
	in_battle = false

	if result == "defeat":
		PlayerData.reset_after_defeat()
		get_tree().change_scene_to_file(Global.SCENE_MAIN_MENU)
	elif world != null and is_instance_valid(world):
		world.process_mode = Node.PROCESS_MODE_INHERIT
		Sound.play_music_context("world")

	battle_ended.emit(result)
	return result


func _show_encounter_transition() -> Dictionary:
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS

	var effect := ColorRect.new()
	effect.name = "PotionVortex"
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = load(ENCOUNTER_SHADER_PATH) as Shader
	material.set_shader_parameter("progress", 0.0)
	effect.material = material
	overlay.add_child(effect)

	get_tree().root.add_child(overlay)
	Sound.play_sfx_file("encounter")

	var reveal: Tween = overlay.create_tween()
	var vortex := reveal.tween_property(material, "shader_parameter/progress", 1.0, 0.48)
	vortex.set_trans(Tween.TRANS_CUBIC)
	vortex.set_ease(Tween.EASE_IN)
	await reveal.finished
	await get_tree().create_timer(0.06).timeout

	return {
		"overlay": overlay,
		"effect": effect,
	}
