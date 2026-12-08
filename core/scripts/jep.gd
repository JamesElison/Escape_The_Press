extends Control

@onready var card_bgm = $CardBGM
@onready var card_background = $CardBackground # Certifique-se de que o TextureRect se chama CardBackground na cena
@onready var card_fade_fx = $CardFadeFX
@onready var card_fade_anim = $CardFadeAnim

const MAIN_MENU_PATH := "res://core/scenes/set_elements/main_menu.tscn"

func _ready() -> void:
	ResourceLoader.load_threaded_request(MAIN_MENU_PATH)

	if card_fade_anim:
		card_fade_anim.play("fade_in")
		await get_tree().create_timer(8.0).timeout

		card_fade_anim.play("fade_out")
		await card_fade_anim.animation_finished

	var status := ResourceLoader.load_threaded_get_status(MAIN_MENU_PATH)
	var menu_scene: PackedScene
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		menu_scene = ResourceLoader.load_threaded_get(MAIN_MENU_PATH)
	else:
		menu_scene = load(MAIN_MENU_PATH)

	var err := get_tree().change_scene_to_packed(menu_scene)
	if err != OK:
		push_error("Erro ao trocar para main_menu: %s" % err)

	#if card_bgm and not GameManager.is_bgm_muted:
		#card_bgm.play()

	#if card_bgm and not GameManager.is_bgm_muted:
		#await card_bgm.finished
		#await card_bgm.finished
		#card_fade_anim.play("fade_out")

	#elif card_bgm and GameManager.is_bgm_muted:
		#await get_tree().create_timer(8).timeout
		#card_fade_anim.play("fade_out")
	
	#await card_fade_anim.animation_finished
	#get_tree().change_scene_to_file("res://core/scenes/set_elements/main_menu.tscn")

# Aplica as texturas e músicas específicas do ThemeData para o Card de Apresentação
#func _apply_card_theme() -> void:
	#var theme: ThemeData = GameManager.get_current_theme()
	#if theme:
		#if is_instance_valid(card_background) and theme.card_background:
			#card_background.texture = theme.card_background
		#if is_instance_valid(card_bgm) and theme.card_bgm:
			#card_bgm.stream = theme.card_bgm
