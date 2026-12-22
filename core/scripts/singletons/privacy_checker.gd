extends ConfirmationDialog

signal accepted  # emitido quando o jogador aceita (OK)

const CONFIG_PATH: String = "user://privacy.cfg"
const CONFIG_SECTION: String = "privacy"
const CONFIG_KEY: String = "accepted"

@onready var privacy_check: CheckBox = $VBoxContainer/HBoxContainerPrivacy/CheckBox
@onready var privacy_label: RichTextLabel = $VBoxContainer/HBoxContainerPrivacy/RichTextLabel
@onready var terms_check: CheckBox = $VBoxContainer/HBoxContainerTerms/CheckBox
@onready var terms_label: RichTextLabel = $VBoxContainer/HBoxContainerTerms/RichTextLabel

func _ready() -> void:
	hide()
	# Impede fechar o diálogo clicando fora ou com ESC
	exclusive = true
	dialog_close_on_escape = false

	privacy_label.bbcode_enabled = true
	terms_label.bbcode_enabled = true
	
	# Texto traduzido + link clicável
	privacy_label.text = tr("PRIVACY_POLICY_ACCEPT") + " [url=https://jameselison.github.io/escape-the-press-privacy/]https://jameselison.github.io/escape-the-press-privacy/[/url]"
	terms_label.text = tr("SERVICE_POLICY_ACCEPT") + " [url=https://jameselison.github.io/escape-the-press-privacy/termos-de-servico.html]https://jameselison.github.io/escape-the-press-privacy/termos-de-servico.html[/url]"
	
	privacy_label.meta_clicked.connect(_on_meta_clicked)
	terms_label.meta_clicked.connect(_on_meta_clicked)

	privacy_check.toggled.connect(_on_check_toggled)
	terms_check.toggled.connect(_on_check_toggled)

	confirmed.connect(_on_confirmed)
	canceled.connect(_on_canceled)
	close_requested.connect(_on_canceled)

	_update_ok_button()

# Chamado pelo MainMenu. Retorna true se o diálogo foi mostrado.
func show_if_needed() -> bool:
	if _has_accepted():
		return false
	privacy_check.button_pressed = false
	terms_check.button_pressed = false
	_update_ok_button()
	popup_centered()
	return true

func _on_check_toggled(_pressed: bool) -> void:
	_update_ok_button()

func _update_ok_button() -> void:
	get_ok_button().disabled = not (privacy_check.button_pressed and terms_check.button_pressed)

func _on_meta_clicked(meta: Variant) -> void:
	OS.shell_open(str(meta))

func _on_confirmed() -> void:
	if not (privacy_check.button_pressed and terms_check.button_pressed):
		popup_centered.call_deferred()
		return
	_save_accepted()
	accepted.emit()

func _on_canceled() -> void:
	get_tree().quit()

func _has_accepted() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return false
	return bool(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, false))

func _save_accepted() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(CONFIG_SECTION, CONFIG_KEY, true)
	cfg.save(CONFIG_PATH)
