extends Control

signal opened
signal closed

const PACK_AMOUNTS: Array[int] = [
	10000, 20000, 30000, 40000, 50000,
	60000, 70000, 80000, 90000, 100000
]
const USD_PER_10K: float = 0.20

@onready var menu_bgm = $MenuBGM
@onready var menu_button_sound = $MenuButtonSound
@onready var coin_label = $CoinPanel/CoinLabel # Label que mostra as moedas em tempo real
@onready var pack_option: OptionButton = $PackOpition
@onready var coin_cents: Label = $CoinCents
@onready var buy_button: Button = $BuyButton
@onready var confirmation_dialog: ConfirmationDialog = $ConfirmationDialog
@onready var back_button: Button = get_node_or_null("BackButton")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_pack_options()
	_update_coin_display(GameManager.coins if GameManager else 0)
	_update_selected_pack_price()

	if is_instance_valid(pack_option) and not pack_option.item_selected.is_connected(_on_pack_option_item_selected):
		pack_option.item_selected.connect(_on_pack_option_item_selected)

	if is_instance_valid(buy_button) and not buy_button.pressed.is_connected(_on_buy_button_pressed):
		buy_button.pressed.connect(_on_buy_button_pressed)

	if is_instance_valid(confirmation_dialog):
		if not confirmation_dialog.confirmed.is_connected(_on_confirmation_dialog_confirmed):
			confirmation_dialog.confirmed.connect(_on_confirmation_dialog_confirmed)
		if not confirmation_dialog.canceled.is_connected(_on_confirmation_dialog_canceled):
			confirmation_dialog.canceled.connect(_on_confirmation_dialog_canceled)

	if is_instance_valid(back_button) and not back_button.pressed.is_connected(_on_back_button_pressed):
		back_button.pressed.connect(_on_back_button_pressed)

	if EventBus and EventBus.has_signal("coins_updated"):
		if not EventBus.coins_updated.is_connected(_update_coin_display):
			EventBus.coins_updated.connect(_update_coin_display)

	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap):
		if iap.has_signal("coin_pack_purchased") and not iap.coin_pack_purchased.is_connected(_on_coin_pack_purchased):
			iap.coin_pack_purchased.connect(_on_coin_pack_purchased)
		if iap.has_signal("purchase_failed") and not iap.purchase_failed.is_connected(_on_purchase_failed):
			iap.purchase_failed.connect(_on_purchase_failed)

func _populate_pack_options() -> void:
	if not is_instance_valid(pack_option):
		return
	pack_option.clear()
	for i in range(PACK_AMOUNTS.size()):
		var amount := PACK_AMOUNTS[i]
		pack_option.add_item(_format_number(amount), amount)
	pack_option.select(0)

func _get_selected_coin_amount() -> int:
	if not is_instance_valid(pack_option) or pack_option.selected < 0:
		return PACK_AMOUNTS[0]
	return pack_option.get_item_id(pack_option.selected)

func _on_pack_option_item_selected(_index: int) -> void:
	if is_instance_valid(menu_button_sound):
		menu_button_sound.play()
	_update_selected_pack_price()

func _update_selected_pack_price() -> void:
	if not is_instance_valid(coin_cents):
		return
	var selected_coins := _get_selected_coin_amount()
	var price_usd := (float(selected_coins) / 10000.0) * USD_PER_10K
	coin_cents.text = "USD %.2f" % price_usd

func _on_buy_button_pressed() -> void:
	if is_instance_valid(menu_button_sound):
		menu_button_sound.play()

	if is_instance_valid(confirmation_dialog):
		confirmation_dialog.popup_centered()
	else:
		_on_confirmation_dialog_confirmed()

func _on_confirmation_dialog_confirmed() -> void:
	var selected_coins := _get_selected_coin_amount()
	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap) and iap.has_method("buy_coin_pack"):
		if is_instance_valid(buy_button):
			buy_button.disabled = true
		iap.buy_coin_pack(selected_coins)

func _on_confirmation_dialog_canceled() -> void:
	if is_instance_valid(confirmation_dialog):
		confirmation_dialog.hide()

func _on_coin_pack_purchased(_product_id: String, _coins_amount: int) -> void:
	if is_instance_valid(buy_button):
		buy_button.disabled = false
	_update_coin_display(GameManager.coins if GameManager else 0)

func _on_purchase_failed(_product_id: String, _response_code: int, _debug_message: String) -> void:
	if is_instance_valid(buy_button):
		buy_button.disabled = false

func _update_coin_display(new_coins: int) -> void:
	if is_instance_valid(coin_label):
		coin_label.text = _format_number(new_coins)

func _format_number(value: int) -> String:
	var texts := str(value)
	var regex := RegEx.create_from_string("(\\d)(?=(\\d{3})+$)")
	return regex.sub(texts, "$1.", true)

func open() -> void:
	_update_coin_display(GameManager.coins if GameManager else 0)
	_update_selected_pack_price()
	if is_instance_valid(buy_button):
		buy_button.disabled = false
	if is_instance_valid(menu_bgm) and GameManager and not GameManager.is_bgm_muted and not menu_bgm.playing:
		menu_bgm.play()
	show()
	get_tree().paused = true
	opened.emit()

func close() -> void:
	if is_instance_valid(menu_bgm) and menu_bgm.playing:
		menu_bgm.stop()
	hide()
	get_tree().paused = false
	closed.emit()

func _on_back_button_pressed() -> void:
	if is_instance_valid(menu_button_sound):
		menu_button_sound.play()
	close()
