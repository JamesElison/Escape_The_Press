extends Node2D

var is_game_over: bool = false

@onready var main_menu_music = $HUD/MainMenuMusic
@onready var start_button_sound = $HUD/StartButtonSound
@onready var menu_button_sound = $HUD/MenuButtonSound
@onready var attract_timer: Timer = $HUD/AttractTimer
@onready var message_label2 = $HUD/MessageLabel2
@onready var message_label = $HUD/MessageLabel
@onready var start_button = $HUD/StartButton
@onready var hud_version_label = $HUD/VersionLabel
@onready var hud_fade_fx = $HUD/HUDFadeFX
@onready var hud_fade_anim = $HUD/HUDFadeAnim

@onready var privacy_checker: ConfirmationDialog = $HUD/PrivacyChecker
@onready var version_checker: ConfirmationDialog = $HUD/VersionChecker

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# 1) Primeiro de tudo: aplica o 1º quadro do fade_in ANTES do primeiro desenho da cena
	if is_instance_valid(hud_fade_anim):
		hud_fade_anim.play("fade_in")
		hud_fade_anim.advance(0)

	# 2) Timer do modo demonstração (conectado antes do await, para não depender do fim do fade)
	if is_instance_valid(attract_timer):
		attract_timer.timeout.connect(_on_attract_timer_timeout)

	# 3) Texto da versão
	if is_instance_valid(hud_version_label):
		var version_name: String = str(GameManager.current_version_name)
		var template: String = tr("VERSION")
		if "%s" in template:
			hud_version_label.text = template % version_name
		else:
			hud_version_label.text = "%s %s" % [template, version_name]

		# Política de privacidade / versão
	if privacy_checker.show_if_needed():
		privacy_checker.accepted.connect(version_checker.start_check, CONNECT_ONE_SHOT)
	else:
		version_checker.start_check()

	# 4) Música só depois do fade
	if is_instance_valid(hud_fade_anim):
		await hud_fade_anim.animation_finished
		if main_menu_music and not GameManager.is_bgm_muted:
			main_menu_music.play()

func _input(event: InputEvent) -> void:
	# Sempre que o jogador tocar na tela, reinicia a contagem de 15 segundos
	if event.is_pressed() and is_instance_valid(attract_timer):
		attract_timer.start()

func _on_attract_timer_timeout() -> void:
	GameManager.is_attract_mode = true
	# Carrega a cena da partida diretamente!
	get_tree().change_scene_to_file("res://core/scenes/levels/level.tscn")

func _on_start_button_pressed() -> void:
	# 1. Desativa o botão (como start_button_2.png está no campo Disabled, ele vai manter o visual pressionado)
	start_button.disabled = true
	
	if start_button_sound and start_button_sound.stream:
		#GameManager.play_sfx_persistent(start_button_sound.stream)
		start_button_sound.play()

	# 3. Dá tempo do motor renderizar o frame com a textura trocada antes de trocar a cena
	AudioManager.stop_with_fade_out(main_menu_music, 3.0)
	await start_button_sound.finished

	GameManager.load_game_data()
	if hud_fade_anim:
		hud_fade_anim.play("fade_out")
	await hud_fade_anim.animation_finished
	get_tree().change_scene_to_file("res://core/scenes/levels/card.tscn")
