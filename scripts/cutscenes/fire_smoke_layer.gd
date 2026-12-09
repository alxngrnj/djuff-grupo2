extends Control

@onready var sparks: GPUParticles2D = $Sparks

var _particle_material: ParticleProcessMaterial


func _ready() -> void:
	var source_material := sparks.process_material as ParticleProcessMaterial
	if source_material == null:
		push_error("FireSmokeLayer requires a ParticleProcessMaterial on Sparks.")
		return

	_particle_material = source_material.duplicate() as ParticleProcessMaterial
	if _particle_material == null:
		push_error("Could not duplicate the Sparks particle material.")
		return

	sparks.process_material = _particle_material
	resized.connect(_update_particle_bounds)
	_update_particle_bounds()
	sparks.emitting = true


func _update_particle_bounds() -> void:
	var viewport_size := size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	sparks.position = Vector2(viewport_size.x / 2.0, viewport_size.y)
	_particle_material.emission_box_extents = Vector3(viewport_size.x / 2.0, 8.0, 0.0)
	sparks.visibility_rect = Rect2(
		Vector2(-viewport_size.x / 2.0 - 80.0, -viewport_size.y - 100.0),
		Vector2(viewport_size.x + 160.0, viewport_size.y + 180.0)
	)
