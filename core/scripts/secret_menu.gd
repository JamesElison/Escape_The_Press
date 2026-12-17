extends Control

signal opened
signal secret_menu_closed


@onready var menu_bgm = $MenuBGM
@onready var menu_button_sound = $MenuButtonSound
@onready var line_edit: LineEdit = $LineEdit
@onready var button_0 = $Button_0
@onready var button_1 = $Button_1

const RESET_MENU_SHOW_ID = "idjeprst"
const SUPER_USER_MENU_SHOW_ID = "idjepqv"
const ONE_MILLION_COINS = "idjep1m"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	
	if is_instance_valid(button_0):
		if not button_0.pressed.is_connected(_on_button_0_pressed):
			button_0.pressed.connect(_on_button_0_pressed)
	if is_instance_valid(button_1):
		if not button_1.pressed.is_connected(_on_button_1_pressed):
			button_1.pressed.connect(_on_button_1_pressed)


func toggle_shop() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if is_instance_valid(line_edit):
		line_edit.clear()
	if menu_bgm and not GameManager.is_bgm_muted and not menu_bgm.playing:
		menu_bgm.play()
	show()
	get_tree().paused = true
	opened.emit()

# Apenas fecha. Quem devolve o jogador ao Menu é o MenuButton (ou o Menu).
func close() -> void:
	if menu_bgm and menu_bgm.playing:
		AudioManager.stop_with_fade_out(menu_bgm, 1.0)
	hide()
	get_tree().paused = false
	secret_menu_closed.emit()


# Código digitado + toque no Button_0:
#   "idjepqv"  -> libera o PanelSuperUser no Menu
#   "idjeprst" -> libera o ResetPanel no Menu
# Código errado não faz nada (nem som), para não dar pistas.
func _on_button_0_pressed() -> void:
	if not is_instance_valid(line_edit):
		return
	
	# to_lower(): teclados de celular costumam colocar a 1ª letra em maiúscula
	var code: String = line_edit.text.strip_edges().to_lower()
	
	if code == SUPER_USER_MENU_SHOW_ID:
		menu_button_sound.play()
		GameManager.panel_super_user_show = true
		line_edit.clear()
	elif code == RESET_MENU_SHOW_ID:
		menu_button_sound.play()
		GameManager.reset_panel_show = true
		line_edit.clear()
	elif code == ONE_MILLION_COINS:
		menu_button_sound.play()
		GameManager.add_coins(1_000_000)
		line_edit.clear()


# Toque no Button_1: esconde os três painéis secretos de uma vez.
# O Menu reavalia tudo em check_hide_panels_status() quando for aberto de novo.
func _on_button_1_pressed() -> void:
	menu_button_sound.play()
	GameManager.secret_menu_panel_show = false
	GameManager.panel_super_user_show = false
	GameManager.reset_panel_show = false
