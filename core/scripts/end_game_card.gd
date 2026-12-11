extends Control

const WINNER_PARTICLES_SCENE = preload("res://core/entities/effects/winner_particles.tscn")

@onready var end_game_bgm = $HUD/EngGameBGM
@onready var card_fade_anim = $HUD/CardFadeAnim
@onready var winner_message_marker = $HUD/WinnerMessageMarker
@onready var end_message_label = $HUD/Label

func _ready() -> void:
	end_game_play()


func end_game_play() -> void:
	spawn_winner_particles()
	end_game_bgm.play()

	# Cada etapa só começa quando a anterior terminou (e o tempo mínimo passou)
	await _play_step("fade_in", 2.0)
	await _play_step("label_show", 8.0)
	await _play_step("fade_out", 8.0)
	await _play_step("label_hide", 2.1)
	await _play_step("credits_show_and_up")
	await _play_step("credits_hide")

	await end_game_bgm.finished

	get_tree().change_scene_to_file("res://core/scenes/set_elements/main_menu.tscn")


# Toca UMA animação e só retorna quando ela terminar por completo.
# min_duration = duração mínima da etapa (animação + pausa), como nos timers antigos.
func _play_step(anim_name: StringName, min_duration: float = 0.0) -> void:
	if not card_fade_anim.has_animation(anim_name):
		push_warning("EndGameCard: animação '%s' não existe." % str(anim_name))
		await _wait(min_duration)
		return

	var anim: Animation = card_fade_anim.get_animation(anim_name)
	var started_ms := Time.get_ticks_msec()
	card_fade_anim.play(anim_name)

	# Animação em loop nunca emite animation_finished: nesse caso vale só o tempo mínimo
	if anim.loop_mode == Animation.LOOP_NONE:
		await card_fade_anim.animation_finished

	var elapsed: float = (Time.get_ticks_msec() - started_ms) / 1000.0
	await _wait(min_duration - elapsed)


# Espera presa a este nó: se a cena for fechada no meio (botão Voltar),
# a espera é descartada sem gerar erro no log.
func _wait(seconds: float) -> void:
	if seconds > 0.0:
		await create_tween().tween_interval(seconds).finished


func spawn_winner_particles() -> void:
	if not WINNER_PARTICLES_SCENE:
		return
		
	var particle_instance = WINNER_PARTICLES_SCENE.instantiate()
	get_tree().current_scene.add_child(particle_instance)
	
	if is_instance_valid(winner_message_marker):
		particle_instance.global_position = winner_message_marker.global_position
	
	particle_instance.z_index = 100
	
	if particle_instance.has_method("setup"):
		particle_instance.setup()


func _on_back_button_pressed() -> void:
	if end_game_bgm and end_game_bgm.playing:
		AudioManager.stop_with_fade_out(end_game_bgm, 1.0)
	get_tree().change_scene_to_file("res://core/scenes/set_elements/main_menu.tscn")
