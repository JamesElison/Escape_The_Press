extends Control

const THEME_SHOP_SCENE := preload("res://core/scenes/set_elements/theme_shop.tscn")

@onready var map_bgm = $MapBGM
@onready var bonus_sfx = $BonusSFX
@onready var bonus_bgm = $BonusBGM
@onready var end_map_bgm = $EndMapBGM
@onready var map_background = $ScrollContainer/MapBackground
@onready var scroll_container = $ScrollContainer

# Variáveis do portal:
@onready var portal_sprite = $ScrollContainer/MapBackground/PortalSprite
@onready var portal_vortex = $ScrollContainer/MapBackground/PortalSprite/PortalVortex
@onready var portal_energy_stop = $ScrollContainer/MapBackground/PortalSprite/PortalEnergyStop
@onready var portal_area = $ScrollContainer/MapBackground/PortalSprite/PortalArea
@onready var portal_area_shape = $ScrollContainer/MapBackground/PortalSprite/PortalArea/Shape

# Variáveis de entities:
@onready var stop_container = $ScrollContainer/MapBackground/StopContainer
@onready var map_player = $ScrollContainer/MapBackground/MapPlayer

# Variáveis de MapHUD:
@onready var menu_button = $MapHUD/MenuButton
@onready var play_game_button = $MapHUD/PlayGameButton
@onready var hud_fade_fx = $MapHUD/HUDFadeFX
@onready var hud_fade_anim = $MapHUD/HUDFadeAnim
@onready var message_label = $MapHUD/MessageLabel
@onready var confirmation_dialog = $MapHUD/ConfirmationDialog
@onready var confirmation_dialog_2 = $MapHUD/ConfirmationDialog2

# Variáveis de SnowFX:
@onready var fog_overlay = $FXCanvas/FogOverlay
@onready var water_shader_rect = $FXCanvas/WaterShaderRect
@onready var snow_fx = $SnowFX

var stop_sprites: Array[Node] = []
var map_player_stoped = false
var _launcher_choice_handled_level: int = -1

const START_Y: float = 8760.0
const SPACING_Y: float = 180.0
const TOTAL_STOPS: int = 45

# Nível atual controlado pelo GameManager
var current_level: int = 1

func _ready() -> void:
	if GameManager:
		current_level = GameManager.current_level
		if _launcher_choice_handled_level != -1 and _launcher_choice_handled_level != current_level:
			_launcher_choice_handled_level = -1
		
	# Aplica o tema visual e sonoro do bioma atual no Mapa
	_apply_map_theme()
	
	especific_fx()
	
	setup_and_position_stops()
	
	# Verifica e gerencia a visibilidade do portal_energy_stop na casa 45
	_check_portal_energy_stop_visibility()
	
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	
	# Se acabou de vencer o nível 45, o player deve começar na parada 45 antes de ir para o portal
	if GameManager.just_beat_final_level:
		place_player_at_stop(45)
		update_camera_to_player()
		await get_tree().create_timer(0.4).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_trigger_portal_sequence()
		return
	
	# Conecta os sinais ANTES de posicionar, para o arrived_at_stop disparar
	if is_instance_valid(map_player):
		if not map_player.arrived_at_stop.is_connected(arrived_at_stop):
			map_player.arrived_at_stop.connect(arrived_at_stop)
		if not map_player.in_transit.is_connected(in_transit):
			map_player.in_transit.connect(in_transit)

	var came_from_level: bool = GameManager.map_should_animate_arrival
	GameManager.map_should_animate_arrival = false

	var start_stop: int = current_level
	if came_from_level and current_level > 1:
		start_stop = current_level - 1

	place_player_at_stop(start_stop)
	update_camera_to_player()

	if map_bgm and not GameManager.is_bgm_muted:
		map_bgm.play()

	if start_stop != current_level:
		await get_tree().create_timer(0.4).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		move_player_to_stop(current_level, 2.0)
	else:
		_ensure_stopped_at_current()

func _exit_tree() -> void:
	if is_instance_valid(AdManager) and AdManager.has_signal("rewarded_earned"):
		if AdManager.rewarded_earned.is_connected(_on_launcher_rewarded_earned):
			AdManager.rewarded_earned.disconnect(_on_launcher_rewarded_earned)

func _ensure_stopped_at_current() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if not map_player_stoped:
		arrived_at_stop(null)

func _check_portal_energy_stop_visibility() -> void:
	if portal_energy_stop:
		if current_level >= 45 or GameManager.just_beat_final_level:
			portal_energy_stop.show()
		else:
			portal_energy_stop.hide()

func especific_fx() -> void:
	if GameManager.current_biome == "sub_zero":
		fog_overlay.show()
		snow_fx.show()
	else:
		fog_overlay.hide()
		snow_fx.hide()

	if GameManager.current_biome == "seabed":
		water_shader_rect.show()
	else:
		water_shader_rect.hide()

# Aplica as texturas e músicas específicas do ThemeData para o Mapa
func _apply_map_theme() -> void:
	var theme: ThemeData = GameManager.get_current_theme()
	if theme:
		if is_instance_valid(map_background) and theme.map_background:
			map_background.texture = theme.map_background
		if is_instance_valid(map_bgm) and theme.map_bgm:
			map_bgm.stream = theme.map_bgm

# Posiciona as paradas e aplica os estados visuais (Vortex / Energy Stop)
func setup_and_position_stops() -> void:
	for i in range(1, TOTAL_STOPS + 1):
		var node_name = "StopSprite_" + str(i)
		var sprite = stop_container.get_node_or_null(node_name)
	
		if sprite:
			stop_sprites.append(sprite)
			var new_y = START_Y - ((i - 1) * SPACING_Y)
			sprite.position.y = new_y
			
			if sprite.has_method("setup_state"):
				sprite.setup_state(current_level)

# Posiciona o jogador instantaneamente
func place_player_at_stop(stop_number: int) -> void:
	var target_sprite = get_stop_by_number(stop_number)
	if target_sprite and is_instance_valid(map_player):
		map_player.position = target_sprite.position
		if map_player.has_method("update_launcher_sprite"):
			map_player.update_launcher_sprite()

# Move o jogador com rotação, interpolação suave (flutuação) e rola a tela junto
func move_player_to_stop(stop_number: int, duration: float = 2.0) -> void:
	if not is_inside_tree() or not is_instance_valid(map_player) or not is_instance_valid(scroll_container):
		return
	var target_sprite = get_stop_by_number(stop_number)
	if not target_sprite:
		return
		
	var target_pos = target_sprite.position
	var half_screen = scroll_container.size.y / 2.0
	var target_scroll = int(target_pos.y - half_screen)
	
	var direction = (target_pos - map_player.position)
	var target_rotation = direction.angle()
	
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(map_player, "rotation", target_rotation, 0.4)
	tween.tween_property(map_player, "position", target_pos, duration)
	tween.tween_property(scroll_container, "scroll_vertical", target_scroll, duration)

# Sequência especial ao vencer o nível 45: Vai até o portal e entra nele
func _trigger_portal_sequence() -> void:
	if not is_inside_tree() or not is_instance_valid(portal_sprite) or not is_instance_valid(map_player):
		return
		
	if map_bgm and not GameManager.is_bgm_muted and not map_bgm.playing:
		map_bgm.play()

	var target_pos = portal_sprite.position
	var half_screen = scroll_container.size.y / 2.0
	var target_scroll = int(target_pos.y - half_screen)
	
	# 1. Olha para o portal
	var direction = (target_pos - map_player.position)
	var target_rotation = direction.angle()
	
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(map_player, "rotation", target_rotation, 0.4)
	
	await tween.finished
	if not is_instance_valid(self) or not is_inside_tree():
		return
	
	# 2. Direciona-se até o portal vagarosamente (2.0 segundos)
	var move_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move_tween.tween_property(map_player, "position", target_pos, 2.0)
	move_tween.tween_property(scroll_container, "scroll_vertical", target_scroll, 2.0)
	
	await move_tween.finished
	if not is_instance_valid(self) or not is_inside_tree():
		return
	
	# 3. Entrou no portal: toca áudio end_map e animação hud_fade_anim ("end_map")
	if is_instance_valid(map_player):
		map_player.enter_the_level_anim()
	
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	
	if map_bgm and map_bgm.playing:
		AudioManager.stop_with_fade_out(map_bgm, 1.0)
		
	if end_map_bgm and not GameManager.is_bgm_muted:
		end_map_bgm.play()
		await end_map_bgm.finished
		if not is_instance_valid(self) or not is_inside_tree():
			return
		
	if hud_fade_anim:
		hud_fade_anim.play("fade_out")
		await hud_fade_anim.animation_finished
		if not is_instance_valid(self) or not is_inside_tree():
			return
		
	# 4. Agora sim, aplica a virada de cenário real no GameManager e vai para o card
	GameManager.finalize_cycle_advancement()
	get_tree().change_scene_to_file("res://core/scenes/levels/card.tscn")

func get_stop_by_number(number: int) -> Node2D:
	if not is_instance_valid(stop_container):
		return null
	var node_name = "StopSprite_" + str(number)
	return stop_container.get_node_or_null(node_name) as Node2D

func update_camera_to_player() -> void:
	if not is_instance_valid(map_player) or not is_instance_valid(scroll_container):
		return
	var target_y = map_player.position.y - (scroll_container.size.y / 2.0)
	scroll_container.scroll_vertical = int(target_y)

# Ao clicar no botão "Jogar"
func _on_play_game_button_pressed() -> void:
	if not is_inside_tree():
		return
	if map_player_stoped:
		if GameManager:
			GameManager.set_level_from_stop(current_level)
		if is_instance_valid(map_player):
			map_player.enter_the_level_anim()
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		get_tree().change_scene_to_file("res://core/scenes/levels/level.tscn")
	else:
		return

func arrived_at_stop(_stop_area: Area2D) -> void:
	if not is_inside_tree():
		return
	map_player_stoped = true
	
	# --- ANÚNCIOS POR MARCO DE CASA (MAPA) ---
	# (1) Interstitial nas casas 6, 12, 18, 24, 32, 38, 44
	if current_level in [6, 12, 18, 24, 32, 38, 44]:
		AdManager.show_interstitial()
		
		# (2) Rewarded nas casas 10, 30 e 40
	elif current_level in [10, 30, 40]:
		if Platform.has_ads:
			_show_rewarded_ad_prompt()

	# (3) Rewarded nas casas 15, 25 e 35
	elif current_level in [15, 25, 35]:
		if GameManager.launcher_choice_done_stop != GameManager.get_stop_key():
			if Platform.has_ads:
				_show_rewarded_ad_prompt_2()
			else:
				_grant_launcher_choice_without_ad()
	
	# --- VERIFICAÇÃO DE LANÇADOR TEMPORÁRIO (Casas 5, 20 e 45) ---
	if current_level in [5, 20, 45] and GameManager.bonus_done_stop != GameManager.get_stop_key():
		_trigger_temporary_launcher_bonus()



func in_transit(_stop_area: Area2D) -> void:
	map_player_stoped = false
	if _launcher_choice_handled_level != -1 and _launcher_choice_handled_level != current_level:
		_launcher_choice_handled_level = -1

# --- POPUP PARA ASSISTIR ANÚNCIO DE RECOMPENSA (GANHE 2000 MOEDAS) ---
func _show_rewarded_ad_prompt() -> void:
	if not is_instance_valid(confirmation_dialog):
		return
	confirmation_dialog.show()
	
	if not confirmation_dialog.confirmed.is_connected(_on_confirmation_dialog_confirmed):
		confirmation_dialog.confirmed.connect(_on_confirmation_dialog_confirmed)
		
	if not confirmation_dialog.canceled.is_connected(_on_confirmation_dialog_canceled):
		confirmation_dialog.canceled.connect(_on_confirmation_dialog_canceled)

func _grant_launcher_choice_without_ad() -> void:
	_launcher_choice_handled_level = current_level
	_on_launcher_rewarded_earned("launcher_choice")

# --- POPUP PARA ASSISTIR ANÚNCIO DE RECOMPENSA (ESCOLHA O LAUNCHER POR UMA RODADA)---
func _show_rewarded_ad_prompt_2() -> void:
	if not is_instance_valid(confirmation_dialog_2):
		return
	confirmation_dialog_2.show()
	
	if not confirmation_dialog_2.confirmed.is_connected(_on_confirmation_dialog_2_confirmed):
		confirmation_dialog_2.confirmed.connect(_on_confirmation_dialog_2_confirmed)
		
	if not confirmation_dialog_2.canceled.is_connected(_on_confirmation_dialog_2_canceled):
		confirmation_dialog_2.canceled.connect(_on_confirmation_dialog_2_canceled)


func _on_confirmation_dialog_confirmed() -> void:
	GameManager.save_game_data()
	AdManager.show_rewarded()
	_disconnect_confirmation_signals()

func _on_confirmation_dialog_canceled() -> void:
	GameManager.save_game_data()
	_disconnect_confirmation_signals()

func _disconnect_confirmation_signals() -> void:
	if not is_instance_valid(confirmation_dialog):
		return
	if confirmation_dialog.confirmed.is_connected(_on_confirmation_dialog_confirmed):
		confirmation_dialog.confirmed.disconnect(_on_confirmation_dialog_confirmed)
	if confirmation_dialog.canceled.is_connected(_on_confirmation_dialog_canceled):
		confirmation_dialog.canceled.disconnect(_on_confirmation_dialog_canceled)

func _on_confirmation_dialog_2_confirmed() -> void:
	_launcher_choice_handled_level = current_level
	GameManager.save_game_data()
	_disconnect_confirmation_2_signals()
	
	if AdManager.has_signal("rewarded_earned"):
		if AdManager.rewarded_earned.is_connected(_on_launcher_rewarded_earned):
			AdManager.rewarded_earned.disconnect(_on_launcher_rewarded_earned)
		AdManager.rewarded_earned.connect(_on_launcher_rewarded_earned, CONNECT_ONE_SHOT)
		
	AdManager.show_rewarded("launcher_choice")

func _on_confirmation_dialog_2_canceled() -> void:
	GameManager.save_game_data()
	_disconnect_confirmation_2_signals()

func _disconnect_confirmation_2_signals() -> void:
	if not is_instance_valid(confirmation_dialog_2):
		return
	if confirmation_dialog_2.confirmed.is_connected(_on_confirmation_dialog_2_confirmed):
		confirmation_dialog_2.confirmed.disconnect(_on_confirmation_dialog_2_confirmed)
	if confirmation_dialog_2.canceled.is_connected(_on_confirmation_dialog_2_canceled):
		confirmation_dialog_2.canceled.disconnect(_on_confirmation_dialog_2_canceled)

func _on_launcher_rewarded_earned(purpose: String) -> void:
	if purpose != "launcher_choice":
		return
	if not is_instance_valid(self) or not is_inside_tree():
		return
		
	_launcher_choice_handled_level = current_level
	GameManager.is_choosing_temporary_launcher = true
	
	# Esconde os botões até o jogador escolher o lançador
	_set_hud_buttons_visible(false)
	
	if map_bgm and map_bgm.playing:
		map_bgm.stop()
	
	var shop_node: Node = get_node_or_null("MapHUD/ThemeShop")
	if not is_instance_valid(shop_node):
		shop_node = find_child("ThemeShop", true, false)
		
	if not is_instance_valid(shop_node) and THEME_SHOP_SCENE:
		shop_node = THEME_SHOP_SCENE.instantiate()
		var parent_target: Node = get_node_or_null("MapHUD")
		if not is_instance_valid(parent_target):
			parent_target = self
		parent_target.add_child(shop_node)
		
	if is_instance_valid(shop_node):
		if shop_node.has_signal("closed") and not shop_node.closed.is_connected(_on_theme_shop_closed_after_bonus):
			shop_node.closed.connect(_on_theme_shop_closed_after_bonus, CONNECT_ONE_SHOT)
		if shop_node.is_inside_tree():
			if shop_node.has_method("open"):
				shop_node.open()
			else:
				shop_node.show()
				if is_inside_tree():
					get_tree().paused = true

func _set_hud_buttons_visible(value: bool) -> void:
	if is_instance_valid(menu_button):
		menu_button.visible = value
	if is_instance_valid(play_game_button):
		play_game_button.visible = value

func _on_theme_shop_closed_after_bonus() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_launcher_choice_handled_level = current_level
	GameManager.launcher_choice_done_stop = GameManager.get_stop_key()
	GameManager.save_game_data()
	map_player_stoped = true
	place_player_at_stop(current_level)
	update_camera_to_player()
	if is_instance_valid(map_player) and map_player.has_method("update_launcher_sprite"):
		map_player.update_launcher_sprite()

	# Cena do mapa de volta: mostra os botões novamente
	_set_hud_buttons_visible(true)

	if map_bgm and not GameManager.is_bgm_muted and not map_bgm.playing:
		map_bgm.play()


# --- SORTEIO E AVISO DE LANÇADOR TEMPORÁRIO (CASAS 5, 20, 45) ---
func _trigger_temporary_launcher_bonus() -> void:
	if not GameManager:
		return

	var chosen_theme: String = str(GameManager.get_next_temporary_launcher())

	if chosen_theme == "":
		return

	GameManager.bonus_done_stop = GameManager.get_stop_key()  # Antes de equipar, para entrar no save
	GameManager.equip_temporary_launcher(chosen_theme, 1)

	var launcher_title: String = chosen_theme
	if GameManager.launcher_themes_catalog.has(chosen_theme):
		var launcher_data: LauncherThemeData = GameManager.launcher_themes_catalog[chosen_theme]
		if launcher_data and launcher_data.launcher_name != "":
			launcher_title = tr(launcher_data.launcher_name)

	if is_instance_valid(message_label):
		message_label.text = tr("CONGRATULATIONS_YOU") + " " + launcher_title
		message_label.show()

	if bonus_sfx and not GameManager.is_sfx_muted:
		bonus_sfx.play()

	if bonus_bgm and not GameManager.is_bgm_muted:
		bonus_bgm.play()
