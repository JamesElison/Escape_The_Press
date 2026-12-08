extends CPUParticles2D

func setup(texture_path: String = "") -> void:
	if texture_path != "":
		texture = load(texture_path)

	restart()
	emitting = true

	await get_tree().create_timer(lifetime + 0.5).timeout
	if is_instance_valid(self):
		queue_free()
