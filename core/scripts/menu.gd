extends Control

const RESET_WARNING_KEY := "RESET_LABEL_NORMAL"
const RESET_SUCCESS_KEY := "RESET_LABEL_PRESS"
const BUY_WARNING_KEY := "BUY_GAME_LABEL"
const BUY_OPERATION_KEY := "BUY_GAME_LABEL_OPERATION"
const BUY_SUCCESS_KEY := "BUY_GAME_LABEL_ACQUIRED"
const BIOME_SHOP_SCENE := preload("res://core/scenes/set_elements/biome_shop.tscn")
const LANGUAGE_MENU_SCENE := preload("res://core/scenes/set_elements/language_menu.tscn")

signal opened
signal closed
signal themeshop_opened
signal difficulty_menu_opened
signal biome_shop_opened
signal language_menu_opened
signal about_menu_opened
signal secret_menu_opened
signal credits_opened

var _reset_countdown_token: int = 0
var _buy_countdown_token: int = 0

@onready var menu_music = $MenuMusic
@onready var menu_button_sound = $MenuButtonSound
@onready var coin_label = $CoinPanel/CoinLabel
@onready var vbox_container = $MenuScroll/MenuVBox

# Botões de controle de som, sliders e navegação
@onready var bgm_button = $MenuScroll/MenuVBox/Panel1/BGM
@onready var bgm_button_label = $MenuScroll/MenuVBox/Panel1/BGM/Label
@onready var bgm_slider = $MenuScroll/MenuVBox/PanelA/BGMHSlider
@onready var sfx_button = $MenuScroll/MenuVBox/Panel2/SFX
@onready var sfx_button_label = $MenuScroll/MenuVBox/Panel2/SFX/Label
@onready var sfx_slider = $MenuScroll/MenuVBox/PanelB/SFXHSlider
@onready var theme_button = $MenuScroll/MenuVBox/Panel3/ThemeButton
@onready var theme_button_label = $MenuScroll/MenuVBox/Panel3/ThemeButton/Label
@onready var biome_button = $MenuScroll/MenuVBox/Panel3b/BiomeButton
@onready var biome_button_label = $MenuScroll/MenuVBox/Panel3b/BiomeButton/Label
@onready var difficulty_button = $MenuScroll/MenuVBox/Panel4/DifficultyButton
@onready var difficulty_button_label = $MenuScroll/MenuVBox/Panel4/DifficultyButton/Label
@onready var language_button = $MenuScroll/MenuVBox/Panel4b/LanguageButton
@onready var language_button_label = $MenuScroll/MenuVBox/Panel4b/LanguageButton/Label
@onready var buy_coin_button = $MenuScroll/MenuVBox/Panel4c/BuyCoinButton
@onready var buy_coin_button_label = $MenuScroll/MenuVBox/Panel4c/BuyCoinLabel
@onready var panel_4_d = $MenuScroll/MenuVBox/Panel4d
@onready var buy_game_button = $MenuScroll/MenuVBox/Panel4d/BuyGameButton
@onready var buy_game_button_label = $MenuScroll/MenuVBox/Panel4d/BuyGameLabel
@onready var buy_game_label = $MenuScroll/MenuVBox/Panel4d/BuyGameLabel
@onready var panel_4_e = $MenuScroll/MenuVBox/Panel4e
@onready var privacy_option_button = $MenuScroll/MenuVBox/Panel4e/PrivacyOptionButton
@onready var reset_panel =$MenuScroll/MenuVBox/Panel5
@onready var reset_button = $MenuScroll/MenuVBox/Panel5/ResetButton
@onready var reset_button_label = $MenuScroll/MenuVBox/Panel5/ResetButton/Label
@onready var reset_label = $MenuScroll/MenuVBox/Panel5/ResetLabel
@onready var back_button = $MenuScroll/MenuVBox/Panel6/BackButton
@onready var back_button_label = $MenuScroll/MenuVBox/Panel6/BackButton/Label
@onready var panel_super_user = $MenuScroll/MenuVBox/PanelSuperUser
@onready var biome_opition = $MenuScroll/MenuVBox/PanelSuperUser/VBox/BiomeOption
@onready var buy_opition = $MenuScroll/MenuVBox/PanelSuperUser/VBox/BuyOpition
@onready var buy_button = $MenuScroll/MenuVBox/PanelSuperUser/VBox/BuyButton
@onready var buy_button_label = $MenuScroll/MenuVBox/PanelSuperUser/VBox/BuyButton/Label
@onready var secret_menu_panel = $MenuScroll/MenuVBox/Panel7
@onready var secret_menu_button = $MenuScroll/MenuVBox/Panel7/Button
@onready var about_button = $MenuScroll/MenuVBox/Panel7a/AboutButton
@onready var about_button_label = $MenuScroll/MenuVBox/Panel7a/AboutButton/Label
@onready var about_label = $MenuScroll/MenuVBox/Panel7a/AboutLabel
@onready var exit_button = $MenuScroll/MenuVBox/Panel8/ExitButton
@onready var exit_button_label = $MenuScroll/MenuVBox/Panel8/ExitButton/Label
@onready var reset_confirm = $ConfirmationDialog
@onready var buy_confirm = $ConfirmationDialog2

@export var theme_shop_ui: Control
@export var biome_shop_ui: Control
@export var difficulty_menu_ui: Control
@export var language_menu_ui: Control
@export var about_menu_ui: Control
@export var credits_ui: Control
@export var secret_menu_ui: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	
	if not "marble" in GameManager.unlocked_launchers:
		GameManager.unlocked_launchers.append("marble")
		
	# Popula o OptionButton com os biomas disponíveis no GameManager
	if is_instance_valid(biome_opition):
		biome_opition.clear()
		var current_biome_idx := 0
		for i in range(GameManager.LAUNCHER_ORDER.size()):
			var biome_id: String = GameManager.LAUNCHER_ORDER[i]
			# Formata "crystal_palace" para "Crystal Palace" na exibição
			var display_name: String = biome_id.capitalize()
			biome_opition.add_item(display_name, i)
			if biome_id == GameManager.current_biome:
				current_biome_idx = i
		biome_opition.select(current_biome_idx)
		
	# Popula o OptionButton com as casas de 1 a 45 para testes rápidos
	if is_instance_valid(buy_opition):
		buy_opition.clear()
		for i in range(1, 46):
			buy_opition.add_item("Casa " + str(i), i)
		buy_opition.select(0) # Seleciona a primeira opção por padrão
	
	# Configura os botões BGM e SFX como botões alternáveis (toggle)
	if is_instance_valid(bgm_button):
		bgm_button.toggle_mode = true
		if not bgm_button.toggled.is_connected(_on_bgm_button_toggled):
			bgm_button.toggled.connect(_on_bgm_button_toggled)

	# Configura o Slider de BGM
	if is_instance_valid(bgm_slider):
		bgm_slider.min_value = 0.0
		bgm_slider.max_value = 1.0
		bgm_slider.step = 0.05
		bgm_slider.value = GameManager.bgm_volume_linear
		if not bgm_slider.value_changed.is_connected(_on_bgm_slider_value_changed):
			bgm_slider.value_changed.connect(_on_bgm_slider_value_changed)

	if is_instance_valid(sfx_button):
		sfx_button.toggle_mode = true
		if not sfx_button.toggled.is_connected(_on_sfx_button_toggled):
			sfx_button.toggled.connect(_on_sfx_button_toggled)

	# Configura o Slider de SFX
	if is_instance_valid(sfx_slider):
		sfx_slider.min_value = 0.0
		sfx_slider.max_value = 1.0
		sfx_slider.step = 0.05
		sfx_slider.value = GameManager.sfx_volume_linear
		if not sfx_slider.value_changed.is_connected(_on_sfx_slider_value_changed):
			sfx_slider.value_changed.connect(_on_sfx_slider_value_changed)

	if is_instance_valid(theme_button):
		if not theme_button.pressed.is_connected(_on_theme_button_pressed):
			theme_button.pressed.connect(_on_theme_button_pressed)

	if is_instance_valid(biome_button):
		if not biome_button.pressed.is_connected(_on_biome_button_pressed):
			biome_button.pressed.connect(_on_biome_button_pressed)

	if is_instance_valid(difficulty_button):
		if not difficulty_button.pressed.is_connected(_on_difficulty_button_pressed):
			difficulty_button.pressed.connect(_on_difficulty_button_pressed)

	if is_instance_valid(language_button):
		if not language_button.pressed.is_connected(_on_language_button_pressed):
			language_button.pressed.connect(_on_language_button_pressed)

	if is_instance_valid(about_button):
		if not about_button.pressed.is_connected(_on_about_button_pressed):
			about_button.pressed.connect(_on_about_button_pressed)

	if is_instance_valid(reset_button):
		if not reset_button.pressed.is_connected(_on_reset_button_pressed):
			reset_button.pressed.connect(_on_reset_button_pressed)

	if is_instance_valid(back_button):
		if not back_button.pressed.is_connected(_on_back_button_pressed):
			back_button.pressed.connect(_on_back_button_pressed)

	if is_instance_valid(buy_button):
		if not buy_button.pressed.is_connected(_on_buy_button_pressed):
			buy_button.pressed.connect(_on_buy_button_pressed)

	if is_instance_valid(exit_button):
		if not exit_button.pressed.is_connected(_on_exit_button_pressed):
			exit_button.pressed.connect(_on_exit_button_pressed)

	_update_audio_buttons_visual_state()
	if is_instance_valid(buy_game_button):
		if not buy_game_button.pressed.is_connected(_on_buy_game_button_pressed):
			buy_game_button.pressed.connect(_on_buy_game_button_pressed)

	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap) and iap.has_signal("ad_free_purchased"):
		if not iap.ad_free_purchased.is_connected(_on_ad_free_purchased_from_iap):
			iap.ad_free_purchased.connect(_on_ad_free_purchased_from_iap)

	# Botão de privacidade (UMP): o painel só aparece quando o ponto de entrada é exigido
	if is_instance_valid(privacy_option_button):
		if not privacy_option_button.pressed.is_connected(_on_privacy_option_button_pressed):
			privacy_option_button.pressed.connect(_on_privacy_option_button_pressed)
	if is_instance_valid(AdManager) and AdManager.has_signal("privacy_options_availability_changed"):
		if not AdManager.privacy_options_availability_changed.is_connected(_update_privacy_option_visibility):
			AdManager.privacy_options_availability_changed.connect(_update_privacy_option_visibility)
	_update_privacy_option_visibility()

	# Menu secreto: o painel do botão só aparece depois de liberado nos Créditos
	if is_instance_valid(secret_menu_button):
		if not secret_menu_button.pressed.is_connected(_on_secret_menu_button_pressed):
			secret_menu_button.pressed.connect(_on_secret_menu_button_pressed)
	check_hide_panels_status()

	_update_buy_game_label_state()
	button_disabled()
	if Platform.is_web and is_instance_valid(exit_button):
		exit_button.get_parent().hide()   # Panel8

# Mostra/esconde os painéis secretos conforme o estado guardado no GameManager.
# Chamada no _ready(), a cada open() e pelos Créditos ao liberar o menu secreto.
func check_hide_panels_status() -> void:
	if is_instance_valid(secret_menu_panel):
		secret_menu_panel.visible = GameManager.secret_menu_panel_show
	if is_instance_valid(panel_super_user):
		panel_super_user.visible = GameManager.panel_super_user_show
	if is_instance_valid(reset_panel):
		reset_panel.visible = GameManager.reset_panel_show


func refresh_all_items() -> void:
	_update_audio_buttons_visual_state()
	# Sincroniza o seletor de bioma caso o jogador tenha avançado de ciclo
	if is_instance_valid(biome_opition):
		var idx := GameManager.LAUNCHER_ORDER.find(GameManager.current_biome)
		if idx != -1:
			biome_opition.select(idx)
	for child in vbox_container.get_children():
		if child.has_method("update_state"):
			child.update_state()

func _update_audio_buttons_visual_state() -> void:
	if is_instance_valid(bgm_button):
		bgm_button.button_pressed = GameManager.is_bgm_muted
		if is_instance_valid(bgm_button_label):
			bgm_button_label.text = tr("MENU_MUSIC_ENABLE_BUTTON") if GameManager.is_bgm_muted else tr("MENU_MUSIC_DISABLE_BUTTON")

	if is_instance_valid(bgm_slider):
		bgm_slider.value = GameManager.bgm_volume_linear
		bgm_slider.editable = not GameManager.is_bgm_muted

	if is_instance_valid(sfx_button):
		sfx_button.button_pressed = GameManager.is_sfx_muted
		if is_instance_valid(sfx_button_label):
			sfx_button_label.text = tr("MENU_SOUND_ENABLE_BUTTON") if GameManager.is_sfx_muted else tr("MENU_SOUND_DISABLE_BUTTON")

	if is_instance_valid(sfx_slider):
		sfx_slider.value = GameManager.sfx_volume_linear
		sfx_slider.editable = not GameManager.is_sfx_muted

func _on_bgm_button_toggled(toggled_on: bool) -> void:
	menu_button_sound.play()
	GameManager.is_bgm_muted = toggled_on
	GameManager.apply_audio_settings()
	GameManager.save_game_data()

	if is_instance_valid(bgm_button_label):
		bgm_button_label.text = tr("MENU_MUSIC_ENABLE_BUTTON") if toggled_on else tr("MENU_MUSIC_DISABLE_BUTTON")

	if is_instance_valid(bgm_slider):
		bgm_slider.editable = not toggled_on

	if GameManager.is_bgm_muted:
		if menu_music and menu_music.playing:
			menu_music.stop()
	else:
		if visible and menu_music and not menu_music.playing:
			menu_music.play()

func _on_bgm_slider_value_changed(value: float) -> void:
	GameManager.bgm_volume_linear = value
	GameManager.apply_audio_settings()
	GameManager.save_game_data()

func _on_sfx_button_toggled(toggled_on: bool) -> void:
	menu_button_sound.play()
	GameManager.is_sfx_muted = toggled_on
	GameManager.apply_audio_settings()
	GameManager.save_game_data()

	if is_instance_valid(sfx_button_label):
		sfx_button_label.text = tr("MENU_SOUND_ENABLE_BUTTON") if toggled_on else tr("MENU_SOUND_DISABLE_BUTTON")

	if is_instance_valid(sfx_slider):
		sfx_slider.editable = not toggled_on

func _on_sfx_slider_value_changed(value: float) -> void:
	GameManager.sfx_volume_linear = value
	GameManager.apply_audio_settings()
	GameManager.save_game_data()

func _reload_previous_area() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func toggle_shop() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if is_instance_valid(reset_label):
		reset_label.text = _get_reset_warning_text()
	_update_buy_game_label_state()
	_update_privacy_option_visibility()
	check_hide_panels_status()
	if not GameManager.is_bgm_muted and menu_music and not menu_music.playing:
		menu_music.play()
	refresh_all_items()
	show()
	get_tree().paused = true
	opened.emit()


func close() -> void:
	if menu_music and menu_music.playing:
		AudioManager.stop_with_fade_out(menu_music, 1.0)
	hide()
	get_tree().paused = false
	closed.emit()

func _on_theme_button_pressed() -> void:
	menu_button_sound.play()
	if menu_music and menu_music.playing:
		menu_music.stop()
	
	hide()
	themeshop_opened.emit()
	
	var target_shop: Node = theme_shop_ui
	
	if not is_instance_valid(target_shop):
		if get_parent() and get_parent().has_node("ThemeShop"):
			target_shop = get_parent().get_node("ThemeShop")
		elif get_node_or_null("../ThemeShop") != null:
			target_shop = get_node("../ThemeShop")

	if is_instance_valid(target_shop):
		target_shop.show()
		
		if not GameManager.is_bgm_muted:
			var shop_music = target_shop.find_child("*Music*", true, false)
			if shop_music and shop_music is AudioStreamPlayer and not shop_music.playing:
				shop_music.play()

		if target_shop.has_method("open"):
			target_shop.open()
		elif target_shop.has_method("toggle_shop"):
			target_shop.toggle_shop()

func _on_biome_button_pressed() -> void:
	if is_instance_valid(menu_button_sound):
		menu_button_sound.play()
	if menu_music and menu_music.playing:
		menu_music.stop()

	hide()
	biome_shop_opened.emit()

	var target_shop: Node = biome_shop_ui

	if not is_instance_valid(target_shop):
		if get_parent() and get_parent().has_node("BiomeShop"):
			target_shop = get_parent().get_node("BiomeShop")
		elif get_node_or_null("../BiomeShop") != null:
			target_shop = get_node("../BiomeShop")
		elif BIOME_SHOP_SCENE:
			var instantiated_shop = BIOME_SHOP_SCENE.instantiate()
			var parent_target: Node = get_parent() if get_parent() else get_tree().current_scene
			if is_instance_valid(parent_target):
				parent_target.add_child(instantiated_shop)
				target_shop = instantiated_shop
				biome_shop_ui = instantiated_shop

	if is_instance_valid(target_shop):
		target_shop.show()

		if not GameManager.is_bgm_muted:
			var shop_music = target_shop.find_child("*Music*", true, false)
			if shop_music and shop_music is AudioStreamPlayer and not shop_music.playing:
				shop_music.play()

		if target_shop.has_method("open"):
			target_shop.open()
		elif target_shop.has_method("toggle_shop"):
			target_shop.toggle_shop()

func _on_difficulty_button_pressed() -> void:
	menu_button_sound.play()
	if menu_music and menu_music.playing:
		menu_music.stop()
	
	hide()
	difficulty_menu_opened.emit()
	
	var target_shop: Node = difficulty_menu_ui
	
	if not is_instance_valid(target_shop):
		if get_parent() and get_parent().has_node("DifficultyMenu"):
			target_shop = get_parent().get_node("DifficultyMenu")
		elif get_node_or_null("../DifficultyMenu") != null:
			target_shop = get_node("../DifficultyMenu")

	if is_instance_valid(target_shop):
		target_shop.show()
		
		if not GameManager.is_bgm_muted:
			var shop_music = target_shop.find_child("*BGM*", true, false)
			if shop_music and shop_music is AudioStreamPlayer and not shop_music.playing:
				shop_music.play()

		if target_shop.has_method("open"):
			target_shop.open()
		elif target_shop.has_method("toggle_shop"):
			target_shop.toggle_shop()


# --- FUNÇÕES DO BOTÃO DE IDIOMA ---
func _on_language_button_pressed() -> void:
	menu_button_sound.play()
	if menu_music and menu_music.playing:
		menu_music.stop()
	
	hide()
	language_menu_opened.emit()
	
	var target_shop: Node = language_menu_ui
	
	if not is_instance_valid(target_shop):
		if get_parent() and get_parent().has_node("LanguageMenu"):
			target_shop = get_parent().get_node("LanguageMenu")
		elif get_node_or_null("../LanguageMenu") != null:
			target_shop = get_node("../LanguageMenu")

	if is_instance_valid(target_shop):
		target_shop.show()
		
		if not GameManager.is_bgm_muted:
			var shop_music = target_shop.find_child("*BGM*", true, false)
			if shop_music and shop_music is AudioStreamPlayer and not shop_music.playing:
				shop_music.play()

		if target_shop.has_method("open"):
			target_shop.open()
		elif target_shop.has_method("toggle_shop"):
			target_shop.toggle_shop()


# --- FUNÇÕES DO BOTÃO ABOUT E DOS CRÉDITOS ---
func _on_about_button_pressed() -> void:
	menu_button_sound.play()
	open_about_menu()

# Abre a tela About. Também pode ser chamada por outros scripts.
func open_about_menu() -> void:
	var target: Node = _resolve_overlay(about_menu_ui, "AboutMenu", "about_menu_closed")
	if not is_instance_valid(target):
		push_warning("Menu: AboutMenu não encontrado.")
		return
	about_menu_ui = target as Control

	if menu_music and menu_music.playing:
		menu_music.stop()

	hide()
	about_menu_opened.emit()
	_show_overlay(target)

# Abre a tela de Créditos. Chamada pelo AboutMenu (button_3) depois de se fechar.
func open_credits() -> void:
	var target: Node = _resolve_overlay(credits_ui, "Credits", "credits_closed")
	if not is_instance_valid(target):
		push_warning("Menu: Credits não encontrado.")
		open()  # evita deixar o jogador sem nenhuma tela
		return
	credits_ui = target as Control

	if menu_music and menu_music.playing:
		menu_music.stop()

	hide()
	credits_opened.emit()
	_show_overlay(target)

# --- FUNÇÕES DO MENU SECRETO ---
func _on_secret_menu_button_pressed() -> void:
	menu_button_sound.play()
	open_secret_menu()

func open_secret_menu() -> void:
	var target: Node = _resolve_overlay(secret_menu_ui, "SecretMenu", "secret_menu_closed")
	if not is_instance_valid(target):
		push_warning("Menu: SecretMenu não encontrado.")
		return
	secret_menu_ui = target as Control

	if menu_music and menu_music.playing:
		menu_music.stop()

	hide()
	secret_menu_opened.emit()
	_show_overlay(target)

# Usa a referência do Inspector; se faltar, procura entre os irmãos pelo nome
# ou, em último caso, por um nó que tenha open() e o sinal de fechamento esperado.
func _resolve_overlay(current: Control, node_name: String, closed_signal: String) -> Node:
	if is_instance_valid(current):
		return current
	var parent_node := get_parent()
	if parent_node == null:
		return null
	var by_name := parent_node.get_node_or_null(node_name)
	if by_name != null:
		return by_name
	for sibling in parent_node.get_children():
		if sibling != self and sibling.has_method("open") and sibling.has_signal(closed_signal):
			return sibling
	return null

func _show_overlay(target: Node) -> void:
	target.show()
	if target.has_method("open"):
		target.open()
	elif target.has_method("toggle_shop"):
		target.toggle_shop()


# --- FUNÇÕES DO BOTÃO COMPRAR MOEDA ---
func _on_buy_coin_button_pressed() -> void:
	pass



# --- FUNÇÕES DO BOTÃO DE PRIVACIDADE (UMP) ---
# Mostra o painel inteiro (não só o botão) apenas quando o UMP exige o ponto de entrada.
func _update_privacy_option_visibility(_is_required: bool = false) -> void:
	if not is_instance_valid(panel_4_e):
		return
	panel_4_e.visible = is_instance_valid(AdManager) and AdManager.is_privacy_options_required()

func _on_privacy_option_button_pressed() -> void:
	menu_button_sound.play()
	AdManager.show_privacy_options()


# --- FUNÇÕES DO BOTÃO BUY GAME ---
func button_disabled() -> void:
	if GameManager.is_premium == true or not Platform.has_billing:
		panel_4_d.hide()

func _on_buy_game_button_pressed() -> void:
	menu_button_sound.play()
	
	if is_instance_valid(buy_confirm):
		_buy_countdown_token += 1
		var current_token := _buy_countdown_token
		
		buy_confirm.cancel_button_text = tr("CD_CANCEL")
		
		var ok_btn: Button = buy_confirm.get_ok_button()
		if is_instance_valid(ok_btn):
			ok_btn.disabled = true
			ok_btn.text = "10"
		else:
			buy_confirm.ok_button_text = "10"
		
		if not buy_confirm.confirmed.is_connected(_on_buy_confirmed):
			buy_confirm.confirmed.connect(_on_buy_confirmed)
		if not buy_confirm.canceled.is_connected(_on_buy_canceled):
			buy_confirm.canceled.connect(_on_buy_canceled)
			
		buy_confirm.popup_centered()
		
		# Contagem regressiva de 10 até 1 (1.0s cada) com o botão OK desabilitado
		for count in ["10", "9", "8", "7", "6", "5", "4", "3", "2", "1"]:
			if current_token != _buy_countdown_token or not is_instance_valid(buy_confirm) or not buy_confirm.visible:
				return
			if is_instance_valid(ok_btn):
				ok_btn.disabled = true
				ok_btn.text = count
			await get_tree().create_timer(1.0, true).timeout
		
		# Finaliza a contagem e libera o botão Confirm
		if current_token != _buy_countdown_token or not is_instance_valid(buy_confirm) or not buy_confirm.visible:
			return
		if is_instance_valid(ok_btn):
			ok_btn.text = tr("CD_OK")
			ok_btn.disabled = false
		else:
			buy_confirm.ok_button_text = tr("CD_OK")
	else:
		_on_buy_confirmed()

func _on_buy_confirmed() -> void:
	_buy_countdown_token += 1
	_disconnect_buy_dialog_signals()

	if _is_game_ad_free_owned():
		_update_buy_game_label_state()
		return

	if is_instance_valid(buy_game_label):
		buy_game_label.text = tr(BUY_OPERATION_KEY)

	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap) and iap.has_method("buy_ad_free"):
		iap.buy_ad_free()
	else:
		# Fallback caso InAppManager não esteja carregado
		if is_instance_valid(buy_game_label):
			buy_game_label.text = _get_buy_warning_text()

func _on_buy_canceled() -> void:
	_buy_countdown_token += 1
	var ok_btn: Button = buy_confirm.get_ok_button() if is_instance_valid(buy_confirm) else null
	if is_instance_valid(ok_btn):
		ok_btn.disabled = false
	_disconnect_buy_dialog_signals()
	_update_buy_game_label_state()

func _disconnect_buy_dialog_signals() -> void:
	if is_instance_valid(buy_confirm):
		if buy_confirm.confirmed.is_connected(_on_buy_confirmed):
			buy_confirm.confirmed.disconnect(_on_buy_confirmed)
		if buy_confirm.canceled.is_connected(_on_buy_canceled):
			buy_confirm.canceled.disconnect(_on_buy_canceled)

func _get_buy_warning_text() -> String:
	return tr(BUY_WARNING_KEY)

func _is_game_ad_free_owned() -> bool:
	var owned := false
	if GameManager and GameManager.is_premium:
		owned = true
	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap) and iap.is_ad_free_purchased:
		owned = true
	return owned

func _update_buy_game_label_state() -> void:
	if not is_instance_valid(buy_game_label):
		return
	if _is_game_ad_free_owned():
		buy_game_label.text = tr(BUY_SUCCESS_KEY)
	else:
		buy_game_label.text = tr(BUY_WARNING_KEY)

func _on_ad_free_purchased_from_iap() -> void:
	_buy_countdown_token += 1
	_update_buy_game_label_state()


# --- FUNÇÕES DO BOTÃO RESET ---
func _on_reset_button_pressed() -> void:
	menu_button_sound.play()
	
	if is_instance_valid(reset_confirm):
		_reset_countdown_token += 1
		var current_token := _reset_countdown_token
		
		reset_confirm.cancel_button_text = tr("CD_CANCEL")
		
		var ok_btn: Button = reset_confirm.get_ok_button()
		if is_instance_valid(ok_btn):
			ok_btn.disabled = true
			ok_btn.text = "10"
		else:
			reset_confirm.ok_button_text = "10"
		
		if not reset_confirm.confirmed.is_connected(_on_reset_confirmed):
			reset_confirm.confirmed.connect(_on_reset_confirmed)
		if not reset_confirm.canceled.is_connected(_on_reset_canceled):
			reset_confirm.canceled.connect(_on_reset_canceled)
			
		reset_confirm.popup_centered()
		
		# Contagem regressiva de 10 até 1 (1.0s cada) com o botão OK desabilitado
		for count in ["10", "9", "8", "7", "6", "5", "4", "3", "2", "1"]:
			if current_token != _reset_countdown_token or not is_instance_valid(reset_confirm) or not reset_confirm.visible:
				return
			if is_instance_valid(ok_btn):
				ok_btn.disabled = true
				ok_btn.text = count
			await get_tree().create_timer(1.0, true).timeout
		
		# Finaliza a contagem e libera o botão Confirm
		if current_token != _reset_countdown_token or not is_instance_valid(reset_confirm) or not reset_confirm.visible:
			return
		if is_instance_valid(ok_btn):
			ok_btn.text = tr("CD_OK")
			ok_btn.disabled = false
		else:
			reset_confirm.ok_button_text = tr("CD_OK")
	else:
		_on_reset_confirmed()

func _on_reset_confirmed() -> void:
	_reset_countdown_token += 1
	var current_token := _reset_countdown_token
	_disconnect_reset_dialog_signals()

	if is_instance_valid(reset_label):
		reset_label.text = tr(RESET_SUCCESS_KEY)

	await get_tree().create_timer(2.0, true).timeout

	if current_token != _reset_countdown_token:
		return

	GameManager.reset_all_save_data()

	if Engine.has_singleton("InAppManager") or get_node_or_null("/root/InAppManager") != null:
		get_node("/root/InAppManager").reset_local_purchases()

	_update_audio_buttons_visual_state()

	if is_instance_valid(reset_label):
		reset_label.text = _get_reset_warning_text()

func _on_reset_canceled() -> void:
	_reset_countdown_token += 1
	var ok_btn: Button = reset_confirm.get_ok_button() if is_instance_valid(reset_confirm) else null
	if is_instance_valid(ok_btn):
		ok_btn.disabled = false
	_disconnect_reset_dialog_signals()

func _disconnect_reset_dialog_signals() -> void:
	if is_instance_valid(reset_confirm):
		if reset_confirm.confirmed.is_connected(_on_reset_confirmed):
			reset_confirm.confirmed.disconnect(_on_reset_confirmed)
		if reset_confirm.canceled.is_connected(_on_reset_canceled):
			reset_confirm.canceled.disconnect(_on_reset_canceled)

func _get_reset_warning_text() -> String:
	return tr(RESET_WARNING_KEY)


# --- FUNÇÕES DO BOTÃO DIRECT TO ---
func _on_buy_button_pressed() -> void:
	menu_button_sound.play()
	
	# 1. Define o bioma selecionado no BiomeOption antes de aplicar o nível
	if is_instance_valid(biome_opition) and biome_opition.selected >= 0:
		var biome_index: int = biome_opition.get_item_id(biome_opition.selected)
		if biome_index >= 0 and biome_index < GameManager.LAUNCHER_ORDER.size():
			GameManager.current_biome = GameManager.LAUNCHER_ORDER[biome_index]
	
	# 2. Pega o número da casa selecionada diretamente no OptionButton (buy_opition)
	var selected_level = 1
	if is_instance_valid(buy_opition):
		# O ID do item que guardamos é o próprio número da casa (1 a 45)
		selected_level = buy_opition.get_item_id(buy_opition.selected)
		
	# Salva o nível dentro do bioma recém-selecionado e recalcula a velocidade da prensa
	GameManager.set_level_from_stop(selected_level)
	
	get_tree().paused = false
	if menu_music and menu_music.playing:
		AudioManager.stop_with_fade_out(menu_music, 1.0)
	await menu_button_sound.finished
	get_tree().change_scene_to_file("res://core/scenes/levels/Map.tscn")

func _on_back_button_pressed() -> void:
	menu_button_sound.play()
	get_tree().paused = false
	if menu_music and menu_music.playing:
		AudioManager.stop_with_fade_out(menu_music, 1.0)
	await menu_button_sound.finished
	get_tree().change_scene_to_file("res://core/scenes/set_elements/main_menu.tscn")

func _on_exit_button_pressed() -> void:
	menu_button_sound.play()
	GameManager.save_game_data()
	if menu_music and menu_music.playing:
		AudioManager.stop_with_fade_out(menu_music, 1.0)
	
	# Espera curta para o som do clique (não depende do sinal "finished")
	await get_tree().create_timer(0.3, true).timeout
	
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var activity = Engine.get_singleton("AndroidRuntime").getActivity()
		activity.finishAndRemoveTask()
	else:
		get_tree().quit()
