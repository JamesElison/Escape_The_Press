extends TextureButton

signal themeshop_closed
signal biome_shop_closed
signal difficulty_menu_closed
signal language_menu_closed
signal about_menu_closed
signal credits_closed
signal secret_menu_closed

@export var menu_ui: Control  # Aponta para a tela de Menu
@export var theme_shop_ui: Control  # Aponta para a loja de temas (ThemeShop)
@export var biome_shop_ui: Control
@export var difficulty_menu_ui: Control  # Aponta para o menu de dificuldade
@export var language_menu_ui: Control
@export var about_menu_ui: Control
@export var secret_menu_ui: Control
@export var credits_ui: Control
@export var play_game_button: Control
@export var pause_button: Control
@export var turn_left_button: Control
@export var turn_right_button: Control
@export var level_label: Control

const ALPHA_MUTED: float = 1.0  # valor original: 130.0 / 255.0 (efeito desativado)
const ALPHA_FULL: float = 1.0

const TEX_MENU: Texture2D = preload("res://core/assets/HUD/menu_button.png")
const TEX_BACK: Texture2D = preload("res://core/assets/HUD/back_button.png")

# Coloque em false para silenciar os prints de debug.
const DEBUG_PRINT: bool = true

enum Submenu {
	NONE,
	THEME_SHOP,
	BIOME_SHOP,
	DIFFICULTY,
	LANGUAGE,
	ABOUT,
	SECRET,
	CREDITS,
}

# O Menu principal está aberto?
var menu_is_open: bool = false
# Qual submenu está aberto agora (NONE = nenhum).
var current_submenu: Submenu = Submenu.NONE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)

	set_alpha()
	_update_texture()

	# Resolve as referências que não foram atribuídas no Inspector.
	menu_ui = _find_ui(menu_ui, "Menu")
	theme_shop_ui = _find_ui(theme_shop_ui, "ThemeShop")
	biome_shop_ui = _find_ui(biome_shop_ui, "BiomeShop")
	difficulty_menu_ui = _find_ui(difficulty_menu_ui, "DifficultyMenu")
	language_menu_ui = _find_ui(language_menu_ui, "LanguageMenu")
	about_menu_ui = _find_ui(about_menu_ui, "AboutMenu")
	secret_menu_ui = _find_ui(secret_menu_ui, "SecretMenu")
	credits_ui = _find_ui(credits_ui, "Credits")

	# Sinais emitidos pelo Menu principal.
	if is_instance_valid(menu_ui):
		_safe_connect(menu_ui, "opened", _on_menu_opened)
		_safe_connect(menu_ui, "closed", _on_menu_closed)
		_safe_connect(menu_ui, "themeshop_opened", _on_submenu_opened.bind(Submenu.THEME_SHOP))
		_safe_connect(menu_ui, "biome_shop_opened", _on_submenu_opened.bind(Submenu.BIOME_SHOP))
		_safe_connect(menu_ui, "difficulty_menu_opened", _on_submenu_opened.bind(Submenu.DIFFICULTY))
		_safe_connect(menu_ui, "language_menu_opened", _on_submenu_opened.bind(Submenu.LANGUAGE))
		_safe_connect(menu_ui, "about_menu_opened", _on_submenu_opened.bind(Submenu.ABOUT))
		_safe_connect(menu_ui, "secret_menu_opened", _on_submenu_opened.bind(Submenu.SECRET))
		_safe_connect(menu_ui, "credits_opened", _on_submenu_opened.bind(Submenu.CREDITS))

	# Sinais de fechamento emitidos por cada submenu
	# (mantém o estado coerente quando o submenu é fechado por outro caminho).
	if is_instance_valid(theme_shop_ui):
		_safe_connect(theme_shop_ui, "closed", _on_submenu_closed.bind(Submenu.THEME_SHOP))
		_safe_connect(theme_shop_ui, "themeshop_closed", _on_submenu_closed.bind(Submenu.THEME_SHOP))
	if is_instance_valid(biome_shop_ui):
		_safe_connect(biome_shop_ui, "closed", _on_submenu_closed.bind(Submenu.BIOME_SHOP))
	if is_instance_valid(difficulty_menu_ui):
		_safe_connect(difficulty_menu_ui, "difficulty_menu_closed", _on_submenu_closed.bind(Submenu.DIFFICULTY))
	if is_instance_valid(language_menu_ui):
		_safe_connect(language_menu_ui, "language_menu_closed", _on_submenu_closed.bind(Submenu.LANGUAGE))
	if is_instance_valid(about_menu_ui):
		_safe_connect(about_menu_ui, "about_menu_closed", _on_submenu_closed.bind(Submenu.ABOUT))
	if is_instance_valid(secret_menu_ui):
		_safe_connect(secret_menu_ui, "secret_menu_closed", _on_submenu_closed.bind(Submenu.SECRET))
	if is_instance_valid(credits_ui):
		_safe_connect(credits_ui, "credits_closed", _on_submenu_closed.bind(Submenu.CREDITS))


# ---------------------------------------------------------------------------
# Utilitários
# ---------------------------------------------------------------------------

func _update_texture() -> void:
	if menu_is_open or current_submenu != Submenu.NONE:
		texture_normal = TEX_BACK
	else:
		texture_normal = TEX_MENU

# Devolve a referência atual se válida; senão procura um irmão com esse nome.
func _find_ui(current: Control, node_name: String) -> Control:
	if is_instance_valid(current):
		return current
	return get_node_or_null("../" + node_name) as Control


# Conecta um sinal somente se ele existir e ainda não estiver conectado.
func _safe_connect(source: Object, signal_name: StringName, callback: Callable) -> void:
	if not source.has_signal(signal_name):
		return
	if not source.is_connected(signal_name, callback):
		source.connect(signal_name, callback)


func _debug(message: String) -> void:
	if DEBUG_PRINT:
		print(message)


func set_alpha() -> void:
	var parent_node := get_parent()
	if parent_node and parent_node.name == "MapHUD":
		self_modulate.a = ALPHA_FULL
	else:
		self_modulate.a = ALPHA_MUTED


func _set_hud_visible(value: bool) -> void:
	if play_game_button:
		play_game_button.visible = value
	if pause_button:
		pause_button.visible = value
		if value and pause_button.has_method("sync_state"):
			pause_button.sync_state()
	if turn_left_button:
		turn_left_button.visible = value
	if turn_right_button:
		turn_right_button.visible = value
	if level_label:
		level_label.visible = value


func _get_submenu_ui(submenu: Submenu) -> Control:
	match submenu:
		Submenu.THEME_SHOP:
			return theme_shop_ui
		Submenu.BIOME_SHOP:
			return biome_shop_ui
		Submenu.DIFFICULTY:
			return difficulty_menu_ui
		Submenu.LANGUAGE:
			return language_menu_ui
		Submenu.ABOUT:
			return about_menu_ui
		Submenu.SECRET:
			return secret_menu_ui
		Submenu.CREDITS:
			return credits_ui
	return null


func _emit_submenu_closed(submenu: Submenu) -> void:
	match submenu:
		Submenu.THEME_SHOP:
			themeshop_closed.emit()
		Submenu.BIOME_SHOP:
			biome_shop_closed.emit()
		Submenu.DIFFICULTY:
			difficulty_menu_closed.emit()
		Submenu.LANGUAGE:
			language_menu_closed.emit()
		Submenu.ABOUT:
			about_menu_closed.emit()
		Submenu.SECRET:
			secret_menu_closed.emit()
		Submenu.CREDITS:
			credits_closed.emit()


func _submenu_name(submenu: Submenu) -> String:
	match submenu:
		Submenu.THEME_SHOP:
			return "theme shop"
		Submenu.BIOME_SHOP:
			return "biome shop"
		Submenu.DIFFICULTY:
			return "difficulty menu"
		Submenu.LANGUAGE:
			return "language menu"
		Submenu.ABOUT:
			return "about menu"
		Submenu.SECRET:
			return "secret menu"
		Submenu.CREDITS:
			return "credits"
	return ""


# Fecha o submenu indicado e avisa quem escuta o botão.
func _close_submenu(submenu: Submenu) -> void:
	# Zera o estado ANTES de fechar/emitir, para que qualquer listener
	# síncrono já veja o valor correto.
	current_submenu = Submenu.NONE

	var ui := _get_submenu_ui(submenu)
	if is_instance_valid(ui):
		if ui.has_method("close"):
			ui.close()
		else:
			ui.hide()

	_emit_submenu_closed(submenu)


# ---------------------------------------------------------------------------
# Clique do botão
# ---------------------------------------------------------------------------

func _on_pressed() -> void:
	if not is_instance_valid(menu_ui) or not menu_ui.has_method("open") or not menu_ui.has_method("close"):
		return

	# Há um submenu aberto: fecha e volta para o Menu principal.
	if current_submenu != Submenu.NONE:
		var closing := current_submenu
		_close_submenu(closing)
		menu_ui.open()
		_debug("Open Menu from " + _submenu_name(closing))
		return

	if menu_is_open:
		menu_ui.close()
		_debug("Close Menu")
	else:
		menu_ui.open()
		_debug("Open Menu")


# ---------------------------------------------------------------------------
# Reações aos sinais
# ---------------------------------------------------------------------------

func _on_menu_opened() -> void:
	menu_is_open = true
	self_modulate.a = ALPHA_FULL
	_set_hud_visible(false)
	_update_texture()


#func _on_menu_closed() -> void:
	#menu_is_open = false
	#set_alpha()
	#_set_hud_visible(true)
	#_update_texture()

func _on_menu_closed() -> void:
	menu_is_open = false
	if current_submenu != Submenu.NONE:
		return
	set_alpha()
	_set_hud_visible(true)
	_update_texture()


func _on_submenu_opened(submenu: Submenu) -> void:
	current_submenu = submenu
	_update_texture()


func _on_submenu_closed(submenu: Submenu) -> void:
	if current_submenu == submenu:
		current_submenu = Submenu.NONE
	_update_texture()
