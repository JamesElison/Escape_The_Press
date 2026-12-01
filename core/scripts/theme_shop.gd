extends Control

signal opened
signal closed

const SHOP_ITEM_SCENE = preload("res://core/scenes/set_elements/shop_item.tscn")
const COIN_UNLOCK_PRICE := 100000

@onready var theme_shop_music = $ThemeShopMusic
@onready var vbox_container = $ThemeShopScroll/ThemeShopVBox
@onready var confirmation_dialog = $ConfirmationDialog

var _pending_purchase_item: Dictionary = {}
var _confirm_countdown_token: int = 0
var _awaiting_iap_purchase_in_shop: bool = false

var items_catalog: Array[Dictionary] = [
	{
		"id": "marble",
		"title_key": "THEME_SHOP_TITLE_MARBLE",
		"price": "N/A",  # Padrão inicial
		"texture_path": "res://core/assets/HUD/texture_path/0_marble_720x256_v2.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/"
	},
	{
		"id": "120mm",
		"title_key": "THEME_SHOP_TITLE_120MM",
		"price": 100000,   # Preço de exemplo para compra na lojinha
		"texture_path": "res://core/assets/HUD/texture_path/1_120mm_720x256.png",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/1_120mm_type/"
	},
	{
		"id": "piercing",
		"title_key": "THEME_SHOP_TITLE_PIERCING",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/2_piercing_720x256.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/2_piercing_type/"
	},
	{
		"id": "mini_plasma",
		"title_key": "THEME_SHOP_TITLE_MINI_PLASMA",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/3_mini_plasma_720x256_v2.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/3_mini_plasma_type/"
	},
	{
		"id": "flame",
		"title_key": "THEME_SHOP_TITLE_FLAME_THROWER",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/4_flame_720x256.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/4_flame_type/"
	},
	{
		"id": "high_voltage",
		"title_key": "THEME_SHOP_TITLE_HIGH_VOLTAGE",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/5_high_voltage_720x256.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/5_high_voltage_type/"
	},
	{
		"id": "fire_fighter",
		"title_key": "THEME_SHOP_TITLE_FIRE_FIGHTER",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/6_fire_fighter_720x256.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/6_fire_fighter/"
	},
	{
		"id": "laser_beam",
		"title_key": "THEME_SHOP_TITLE_LASER_BEAM",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/7_laser_beam_720x256.jpg",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/7_laser_beam/"
	},
	{
		"id": "ice_cube",
		"title_key": "THEME_SHOP_TITLE_ICE_CUBE",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/8_ice_cube_720x256.png",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/8_ice_cube/"
	},
	{
		"id": "dart",
		"title_key": "THEME_SHOP_TITLE_DART",
		"price": 100000,
		"texture_path": "res://core/assets/HUD/texture_path/9_dart_720x256.png",
		"projectile_dir": "res://core/assets/sprites/set_objects/specific_projectiles/9_dart/"
	}
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	
	if not "marble" in GameManager.unlocked_launchers:
		GameManager.unlocked_launchers.append("marble")

	if is_instance_valid(confirmation_dialog):
		if not confirmation_dialog.confirmed.is_connected(_on_confirmation_dialog_confirmed):
			confirmation_dialog.confirmed.connect(_on_confirmation_dialog_confirmed)
		if not confirmation_dialog.canceled.is_connected(_on_confirmation_dialog_canceled):
			confirmation_dialog.canceled.connect(_on_confirmation_dialog_canceled)

	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap) and iap.has_signal("launcher_purchased"):
		if not iap.launcher_purchased.is_connected(_on_iap_launcher_purchased):
			iap.launcher_purchased.connect(_on_iap_launcher_purchased)
		
	populate_shop()

func populate_shop() -> void:
	if not is_instance_valid(vbox_container):
		return
	for child in vbox_container.get_children():
		child.queue_free()
		
	for item_data in items_catalog:
		var localized_item := item_data.duplicate()
		var title_key: String = item_data.get("title_key", "")
		if title_key != "":
			localized_item["title"] = tr(title_key)
			
		var item_node = SHOP_ITEM_SCENE.instantiate()
		vbox_container.add_child(item_node)
		item_node.setup(localized_item)
		
		item_node.buy_requested.connect(_on_item_buy_requested)
		item_node.equip_requested.connect(_on_item_equip_requested)

func refresh_all_items() -> void:
	if not is_instance_valid(vbox_container):
		return
	for child in vbox_container.get_children():
		if is_instance_valid(child) and child.has_method("update_state"):
			child.update_state()

func _on_item_buy_requested(item_data: Dictionary) -> void:
	var price = item_data.get("price", COIN_UNLOCK_PRICE)
	var item_id: String = str(item_data.get("id", ""))
	var is_unlocked = (item_id == "marble") or (item_id in GameManager.unlocked_launchers)
	
	if GameManager.is_choosing_temporary_launcher and not is_unlocked:
		_apply_bonus_temporary_launcher_and_return_to_map(item_id)
		return
	
	# Garanta que preços "N/A" ou string não quebrem a lógica caso passem por aqui
	if typeof(price) == TYPE_STRING:
		price = COIN_UNLOCK_PRICE

	var coin_cost := int(price)

	# Se tiver >= 100.000 moedas, compra diretamente com moedas sem abrir confirmação de IAP
	if GameManager.coins >= coin_cost:
		if GameManager.remove_coins(coin_cost):
			_complete_launcher_unlock_and_equip(item_id)
		return

	# Se tiver < 100.000 moedas, abre a caixa de confirmação com trava de contagem de 10 a 0
	_pending_purchase_item = item_data.duplicate()
	if is_instance_valid(confirmation_dialog):
		_confirm_countdown_token += 1
		var current_token := _confirm_countdown_token

		confirmation_dialog.cancel_button_text = tr("CD_CANCEL")

		var ok_btn: Button = confirmation_dialog.get_ok_button()
		if is_instance_valid(ok_btn):
			ok_btn.disabled = true
			ok_btn.text = "10"
		else:
			confirmation_dialog.ok_button_text = "10"

		confirmation_dialog.popup_centered()

		for count in ["10", "9", "8", "7", "6", "5", "4", "3", "2", "1", "0"]:
			if current_token != _confirm_countdown_token or not is_instance_valid(confirmation_dialog) or not confirmation_dialog.visible:
				return
			if not is_inside_tree():
				return
			if is_instance_valid(ok_btn):
				ok_btn.disabled = true
				ok_btn.text = count
			else:
				confirmation_dialog.ok_button_text = count
			await get_tree().create_timer(1.0, true).timeout

		if current_token != _confirm_countdown_token or not is_instance_valid(confirmation_dialog) or not confirmation_dialog.visible:
			return
		if is_instance_valid(ok_btn):
			ok_btn.text = tr("CD_OK")
			ok_btn.disabled = false
		else:
			confirmation_dialog.ok_button_text = tr("CD_OK")
	else:
		_on_confirmation_dialog_confirmed()

func _on_confirmation_dialog_confirmed() -> void:
	_confirm_countdown_token += 1
	var ok_btn: Button = confirmation_dialog.get_ok_button() if is_instance_valid(confirmation_dialog) else null
	if is_instance_valid(ok_btn):
		ok_btn.disabled = false

	var item_id: String = str(_pending_purchase_item.get("id", ""))
	_pending_purchase_item.clear()

	if item_id == "":
		return

	var iap := get_node_or_null("/root/InAppManager")
	if is_instance_valid(iap) and iap.has_method("buy_launcher"):
		_awaiting_iap_purchase_in_shop = true
		iap.buy_launcher(item_id)
	else:
		push_warning("InAppManager indisponível para compra de lançador.")

func _on_confirmation_dialog_canceled() -> void:
	_confirm_countdown_token += 1
	var ok_btn: Button = confirmation_dialog.get_ok_button() if is_instance_valid(confirmation_dialog) else null
	if is_instance_valid(ok_btn):
		ok_btn.disabled = false
	_pending_purchase_item.clear()
	_awaiting_iap_purchase_in_shop = false
	if is_instance_valid(confirmation_dialog):
		confirmation_dialog.hide()

func _on_iap_launcher_purchased(launcher_id: String) -> void:
	if launcher_id == "":
		return
	if not (launcher_id in GameManager.unlocked_launchers):
		GameManager.unlocked_launchers.append(launcher_id)
	GameManager.equip_launcher_scenario(launcher_id)
	refresh_all_items()
	EventBus.launcher_changed.emit(launcher_id)
	if visible and _awaiting_iap_purchase_in_shop and is_inside_tree():
		_awaiting_iap_purchase_in_shop = false
		await get_tree().create_timer(0.3, true).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		close()
		_reload_game_play_area()
	else:
		_awaiting_iap_purchase_in_shop = false

func _complete_launcher_unlock_and_equip(item_id: String) -> void:
	if item_id == "":
		return
	if not (item_id in GameManager.unlocked_launchers):
		GameManager.unlocked_launchers.append(item_id)
		
	GameManager.equip_launcher_scenario(item_id)
	refresh_all_items()
	EventBus.launcher_changed.emit(item_id)
	if is_inside_tree():
		await get_tree().create_timer(0.3, true).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	close()
	_reload_game_play_area()

func _on_item_equip_requested(item_data: Dictionary) -> void:
	var item_id: String = str(item_data.get("id", ""))
	var is_unlocked = (item_id == "marble") or (item_id in GameManager.unlocked_launchers)
	
	if GameManager.is_choosing_temporary_launcher and not is_unlocked:
		_apply_bonus_temporary_launcher_and_return_to_map(item_id)
		return
	
	GameManager.equip_launcher_scenario(item_id)
	refresh_all_items()
	EventBus.launcher_changed.emit(item_id)
	close()
	if not GameManager.is_choosing_temporary_launcher:
		_reload_game_play_area()

func _reload_game_play_area() -> void:
	if not is_inside_tree():
		return
	# Recarrega a cena atual para aplicar as alterações de visual do novo lançador
	get_tree().paused = false
	get_tree().reload_current_scene()

func _apply_bonus_temporary_launcher_and_return_to_map(item_id: String) -> void:
	if item_id == "":
		return
		
	GameManager.equip_temporary_launcher(item_id, 1)
	GameManager.is_choosing_temporary_launcher = false
	GameManager.set_level_from_stop(GameManager.current_level)
	
	refresh_all_items()
	EventBus.launcher_changed.emit(item_id)
	
	if is_instance_valid(theme_shop_music) and theme_shop_music.playing:
		theme_shop_music.stop()
		
	hide()
	if is_inside_tree():
		get_tree().paused = false
	closed.emit()


func toggle_shop() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if not is_inside_tree():
		return
	_pending_purchase_item.clear()
	_awaiting_iap_purchase_in_shop = false
	if is_instance_valid(theme_shop_music) and not GameManager.is_bgm_muted:
		theme_shop_music.play()
	populate_shop()
	refresh_all_items()
	show()
	get_tree().paused = true
	opened.emit()

func close() -> void:
	_confirm_countdown_token += 1
	_pending_purchase_item.clear()
	_awaiting_iap_purchase_in_shop = false
	if is_instance_valid(confirmation_dialog):
		confirmation_dialog.hide()
	GameManager.is_choosing_temporary_launcher = false
	if is_instance_valid(theme_shop_music):
		theme_shop_music.stop()
	hide()
	if is_inside_tree():
		get_tree().paused = false
	closed.emit()
