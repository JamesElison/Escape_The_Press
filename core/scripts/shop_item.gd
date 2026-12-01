extends PanelContainer

signal buy_requested(item_data: Dictionary)
signal equip_requested(item_data: Dictionary)

@onready var item_accepted_sound = $ItemAccepted
@onready var item_not_accepted_sound = $ItemNotAccepted
@onready var icon_texture = $Icon
@onready var theme_label = $ThemeLabel
@onready var price_label = $PriceLabel
@onready var action_button = $BuyButton
@onready var action_button_label = $BuyButton/BuyButtonLabel

var current_item_data: Dictionary = {}

func setup(data: Dictionary) -> void:
	current_item_data = data
	
	# Exibe o título do launcher no ThemeLabel
	if theme_label:
		theme_label.text = data.get("title", "")
	
	if data.get("texture_path") != "":
		icon_texture.texture = load(data.get("texture_path"))
	
	update_state()

func update_state() -> void:
	var item_id = current_item_data.get("id", "")
	var price = current_item_data.get("price", 0)

	var is_unlocked = (item_id == "marble") or (item_id in GameManager.unlocked_launchers)
	var is_equipped = (GameManager.equipped_launcher == item_id)

	# Lançadores já desbloqueados (incluindo Marble e compras via moedas ou IAP)
	# mantêm o estado normal de desbloqueado/equipado, nunca virando bônus temporário.
	if is_unlocked:
		if is_equipped and not GameManager.is_choosing_temporary_launcher:
			price_label.text = ""
			action_button_label.text = tr("IS_EQUIPPED_LABEL")
			action_button.disabled = true
		else:
			price_label.text = tr("IS_UNLOCKED_PRICE")
			action_button_label.text = tr("IS_UNLOCKED_LABEL")
			action_button.disabled = false
		return

	# Apenas lançadores ainda não desbloqueados entram na escolha temporária
	if GameManager.is_choosing_temporary_launcher:
		price_label.text = tr("BONUS")
		action_button_label.text = tr("ENJOY")
		action_button.disabled = false
		return
	
	if typeof(price) == TYPE_INT or typeof(price) == TYPE_FLOAT:
		price_label.text = _format_number(int(price)) + tr("LOCKED_PRICE")
	else:
		price_label.text = str(price)
		
	action_button_label.text = tr("LOCKED_LABEL")
	action_button.disabled = false

func _on_action_button_pressed() -> void:
	var item_id = current_item_data.get("id", "")
	var is_unlocked = (item_id == "marble") or (item_id in GameManager.unlocked_launchers)

	if item_accepted_sound:
		item_accepted_sound.play()

	if is_unlocked:
		equip_requested.emit(current_item_data)
		return

	if GameManager.is_choosing_temporary_launcher:
		equip_requested.emit(current_item_data)
	else:
		buy_requested.emit(current_item_data)

# Função auxiliar para formatar milhares (ex: 35000 -> "35.000")
func _format_number(number: int) -> String:
	var num_str = str(number)
	var result = ""
	var length = num_str.length()
	
	for i in range(length):
		if i > 0 and (length - i) % 3 == 0:
			result += "."
		result += num_str[i]
		
	return result
