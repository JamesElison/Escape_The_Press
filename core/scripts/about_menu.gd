extends Control

signal opened
signal about_menu_closed

const PRIVACY_URL := "https://jameselison.github.io/escape-the-press-privacy/"
const TERMS_URL := "https://jameselison.github.io/escape-the-press-privacy/termos-de-servico.html"

# Plano B (aparelho sem navegador): chave de tradução + texto padrão.
#const NO_BROWSER_KEY := "ABOUT_NO_BROWSER_MESSAGE"
#const NO_BROWSER_DEFAULT := "Não foi possível abrir o navegador. O link foi copiado para a área de transferência:"

@onready var menu_music = $MenuBGM
@onready var menu_button_sound = $MenuButtonSound
@onready var menu_glass = $MenuGlass
@onready var vbox_container = $AboutMenu

@onready var button_1 = $Menu/Panel1/Button
@onready var button_2 = $Menu/Panel2/Button
@onready var button_3 = $Menu/Panel3/Button
@onready var button_4 = $Menu/Panel4/Button
@onready var confirmation_dialog: ConfirmationDialog = $ConfirmationDialog

@export var menu_ui: Control

var _fallback_dialog: AcceptDialog


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	if not is_instance_valid(menu_ui):
		if get_parent() and get_parent().has_node("Menu"):
			menu_ui = get_parent().get_node("Menu")
		elif get_node_or_null("../Menu") != null:
			menu_ui = get_node("../Menu")

	# Conecta os botões por código (se já estiverem conectados no editor, não duplica).
	_connect_button(button_1, _on_button_1_pressed)
	_connect_button(button_2, _on_button_2_pressed)
	_connect_button(button_3, _on_button_3_pressed)
	_connect_button(button_4, _on_button_4_pressed)
	
	confirmation_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	if not confirmation_dialog.confirmed.is_connected(_on_fallback_dialog_dismissed):
		confirmation_dialog.confirmed.connect(_on_fallback_dialog_dismissed)
	if not confirmation_dialog.canceled.is_connected(_on_fallback_dialog_dismissed):
		confirmation_dialog.canceled.connect(_on_fallback_dialog_dismissed)


func _connect_button(button: BaseButton, callback: Callable) -> void:
	if is_instance_valid(button) and not button.pressed.is_connected(callback):
		button.pressed.connect(callback)


func toggle_shop() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if not GameManager.is_bgm_muted and menu_music and not menu_music.playing:
		menu_music.play()
	show()
	get_tree().paused = true
	opened.emit()

# Apenas fecha. Quem devolve o jogador ao Menu é o MenuButton (ou os botões abaixo).
func close() -> void:
	if menu_music and menu_music.playing:
		menu_music.stop()
	if confirmation_dialog and confirmation_dialog.visible:
		confirmation_dialog.hide()
	hide()
	get_tree().paused = false
	about_menu_closed.emit()


# --- NAVEGAÇÃO ---

func _return_to_menu() -> void:
	close()
	if is_instance_valid(menu_ui) and menu_ui.has_method("open"):
		menu_ui.open()

func _open_credits() -> void:
	close()
	if is_instance_valid(menu_ui) and menu_ui.has_method("open_credits"):
		menu_ui.open_credits()
	elif is_instance_valid(menu_ui) and menu_ui.has_method("open"):
		menu_ui.open()


# --- LINKS EXTERNOS ---

# Tenta abrir o navegador. Se não conseguir, ativa o plano B e devolve false.
func _open_url_or_fallback(url: String) -> bool:
	var err := OS.shell_open(url)
	#var err := ERR_UNAVAILABLE  # TESTE: troque de volta por OS.shell_open(url)
	if err == OK:
		return true
	push_warning("AboutMenu: não foi possível abrir o navegador (erro %d)." % err)
	_show_no_browser_fallback(url)
	return false

# Plano B: copia o link e mostra um aviso com o endereço.
# O jogador só volta ao Menu depois de dispensar o aviso.
#func _show_no_browser_fallback(url: String) -> void:
	#DisplayServer.clipboard_set(url)
#
	#if not is_instance_valid(_fallback_dialog):
		#_fallback_dialog = AcceptDialog.new()
		#_fallback_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		#_fallback_dialog.dialog_autowrap = true
		#_fallback_dialog.confirmed.connect(_on_fallback_dialog_dismissed)
		#_fallback_dialog.canceled.connect(_on_fallback_dialog_dismissed)
		#add_child(_fallback_dialog)
#
	#_fallback_dialog.ok_button_text = _tr_or("CD_OK", "OK")
	#_fallback_dialog.dialog_text = _tr_or(NO_BROWSER_KEY, NO_BROWSER_DEFAULT) + "\n\n" + url
	#_fallback_dialog.popup_centered_ratio(0.8)

func _show_no_browser_fallback(url: String) -> void:
	DisplayServer.clipboard_set(url)

	# Texto da chave já traduzida no editor + o link
	var base_text := confirmation_dialog.dialog_text
	if base_text.is_empty():
		base_text = confirmation_dialog.get_meta("base_text", "")
	confirmation_dialog.set_meta("base_text", base_text)
	confirmation_dialog.dialog_text = tr("ABOUT_NO_BROWSER_MESSAGE") + "\n\n" + url

	confirmation_dialog.popup_centered_ratio(0.8)


func _on_fallback_dialog_dismissed() -> void:
	if visible:
		_return_to_menu()

func _tr_or(key: String, fallback: String) -> String:
	var translated := tr(key)
	return fallback if translated == key else translated


# --- BOTÕES ---

# Política de privacidade
func _on_button_1_pressed() -> void:
	menu_button_sound.play()
	if _open_url_or_fallback(PRIVACY_URL):
		_return_to_menu()

# Termos de serviço
func _on_button_2_pressed() -> void:
	menu_button_sound.play()
	if _open_url_or_fallback(TERMS_URL):
		_return_to_menu()

# Créditos
func _on_button_3_pressed() -> void:
	menu_button_sound.play()
	_open_credits()

func _on_button_4_pressed() -> void:
	pass
