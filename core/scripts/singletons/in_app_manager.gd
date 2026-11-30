extends Node

signal ad_free_purchased
signal ad_free_state_changed(is_purchased: bool)
signal launcher_purchased(launcher_id: String)

const PURCHASES_SAVE_PATH := "user://purchases.dat"
const REMOVE_ADS_PRODUCT_ID := "remove_mandatory_ads_5usd" # ID exato criado no Play Console

const LAUNCHER_TO_PRODUCT_ID := {
	"120mm": "launcher_120mm",
	"piercing": "launcher_piercing",
	"mini_plasma": "launcher_mini_plasma",
	"flame": "launcher_flame_thrower",
	"high_voltage": "launcher_high_voltage",
	"fire_fighter": "launcher_fire_fighter",
	"laser_beam": "launcher_laser_beam",
	"ice_cube": "launcher_ice_cube",
	"dart": "launcher_dart"
}

const PRODUCT_ID_TO_LAUNCHER := {
	"launcher_120mm": "120mm",
	"launcher_piercing": "piercing",
	"launcher_mini_plasma": "mini_plasma",
	"launcher_flame_thrower": "flame",
	"launcher_high_voltage": "high_voltage",
	"launcher_fire_fighter": "fire_fighter",
	"launcher_laser_beam": "laser_beam",
	"launcher_ice_cube": "ice_cube",
	"launcher_dart": "dart"
}

var payment_plugin = null
var is_ad_free_purchased: bool = false
var unlocked_iap_launchers: Array[String] = []
var _is_ready_to_purchase: bool = false
var _pending_launcher_id: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_local_purchases()
	_sync_game_manager_premium_state()
	_sync_game_manager_iap_launchers()

	var has_single := Engine.has_singleton("GodotGooglePlayBilling")
	print("[IAP] Tem singleton GodotGooglePlayBilling? ", has_single)

	if has_single:
		payment_plugin = Engine.get_singleton("GodotGooglePlayBilling")
		print("[IAP] Plugin carregado: ", payment_plugin)
		_connect_billing_signals()
		_init_and_connect_billing()
	else:
		push_warning("Singleton 'GodotGooglePlayBilling' não encontrado neste ambiente.")

func _connect_billing_signals() -> void:
	if not payment_plugin:
		return

	if payment_plugin.has_signal("connected") and not payment_plugin.connected.is_connected(_on_connected):
		payment_plugin.connected.connect(_on_connected)

	if payment_plugin.has_signal("disconnected") and not payment_plugin.disconnected.is_connected(_on_disconnected):
		payment_plugin.disconnected.connect(_on_disconnected)

	if payment_plugin.has_signal("connect_error") and not payment_plugin.connect_error.is_connected(_on_connect_error):
		payment_plugin.connect_error.connect(_on_connect_error)

	if payment_plugin.has_signal("query_product_details_response") and not payment_plugin.query_product_details_response.is_connected(_on_product_details_response):
		payment_plugin.query_product_details_response.connect(_on_product_details_response)

	if payment_plugin.has_signal("on_purchase_updated") and not payment_plugin.on_purchase_updated.is_connected(_on_purchases_updated_any):
		payment_plugin.on_purchase_updated.connect(_on_purchases_updated_any)
	elif payment_plugin.has_signal("purchases_updated") and not payment_plugin.purchases_updated.is_connected(_on_purchases_updated_any):
		payment_plugin.purchases_updated.connect(_on_purchases_updated_any)

	if payment_plugin.has_signal("query_purchases_response") and not payment_plugin.query_purchases_response.is_connected(_on_query_purchases_response_any):
		payment_plugin.query_purchases_response.connect(_on_query_purchases_response_any)

func _init_and_connect_billing() -> void:
	if not payment_plugin:
		return

	print("[IAP] Chamando initPlugin() e startConnection()...")
	payment_plugin.initPlugin()
	payment_plugin.startConnection()

func _on_connect_error(response_code: int, debug_message: String) -> void:
	_is_ready_to_purchase = false
	print("[IAP] ERRO de conexão | código=", response_code, " | msg=", debug_message)

func _on_disconnected() -> void:
	_is_ready_to_purchase = false
	print("[IAP] Billing desconectado.")

func _on_connected(_arg1 = null, _arg2 = null) -> void:
	_is_ready_to_purchase = true
	print("[IAP] Conectado ao Google Play Billing! _is_ready_to_purchase=true")
	payment_plugin.queryPurchases("inapp", false)

	var product_ids := PackedStringArray([REMOVE_ADS_PRODUCT_ID])
	for prod_id in LAUNCHER_TO_PRODUCT_ID.values():
		product_ids.append(str(prod_id))
	payment_plugin.queryProductDetails(product_ids, "inapp")

func _on_product_details_response(response: Dictionary) -> void:
	print("[IAP] query_product_details_response: ", response)

func get_launcher_product_id(launcher_id: String) -> String:
	return str(LAUNCHER_TO_PRODUCT_ID.get(launcher_id, ""))

func buy_ad_free() -> void:
	print("[IAP] buy_ad_free() chamado | is_ad_free_purchased=", is_ad_free_purchased, " | ready=", _is_ready_to_purchase, " | plugin=", payment_plugin)
	if is_ad_free_purchased:
		_set_ad_free_purchased(true)
		return

	if not payment_plugin or not _is_ready_to_purchase:
		push_warning("Google Play Billing ainda não conectado ou indisponível neste ambiente.")
		return

	print("[IAP] Chamando purchase() para: ", REMOVE_ADS_PRODUCT_ID)
	var result = payment_plugin.purchase(REMOVE_ADS_PRODUCT_ID, "", "", false)
	print("[IAP] Retorno de purchase(): ", result)

func buy_launcher(launcher_id: String) -> void:
	var product_id := get_launcher_product_id(launcher_id)
	print("[IAP] buy_launcher() chamado | launcher_id=", launcher_id, " | product_id=", product_id, " | ready=", _is_ready_to_purchase)

	if product_id == "":
		push_warning("Lançador sem produto IAP configurado: " + launcher_id)
		return

	if launcher_id in unlocked_iap_launchers:
		_grant_iap_launcher(launcher_id, false)
		return

	if not payment_plugin or not _is_ready_to_purchase:
		push_warning("Google Play Billing ainda não conectado ou indisponível neste ambiente.")
		return

	_pending_launcher_id = launcher_id
	print("[IAP] Chamando purchase() para: ", product_id)
	var result = payment_plugin.purchase(product_id, "", "", false)
	print("[IAP] Retorno de purchase(): ", result)

func _on_query_purchases_response_any(arg1, arg2 = null) -> void:
	print("[IAP] query_purchases_response: ", arg1, " | ", arg2)
	if arg1 is Dictionary:
		if int(arg1.get("response_code", -1)) == 0:
			var purchases: Array = arg1.get("purchases", [])
			_process_purchases_list(purchases)
	elif arg2 is Array:
		if int(arg1) == 0:
			_process_purchases_list(arg2)

func _on_purchases_updated_any(arg1, arg2 = null) -> void:
	print("[IAP] on_purchase_updated: ", arg1, " | ", arg2)
	if arg1 is Dictionary:
		if int(arg1.get("response_code", -1)) == 0:
			var purchases: Array = arg1.get("purchases", [])
			_process_purchases_list(purchases)
	elif arg1 is Array:
		_process_purchases_list(arg1)
	elif arg2 is Array:
		if arg1 == null or int(arg1) == 0:
			_process_purchases_list(arg2)

func _process_purchases_list(purchases: Array) -> void:
	var found_ad_free := false

	for purchase in purchases:
		if not (purchase is Dictionary):
			continue

		var state := int(purchase.get("purchase_state", -1))
		if state != 1:
			continue

		var products: Array = purchase.get("products", [])
		var is_ack := bool(purchase.get("is_acknowledged", false))
		var token := str(purchase.get("purchase_token", ""))

		if REMOVE_ADS_PRODUCT_ID in products:
			found_ad_free = true
			if not is_ack and token != "" and payment_plugin:
				payment_plugin.acknowledgePurchase(token)

		for product_id in products:
			var prod_str := str(product_id)
			if PRODUCT_ID_TO_LAUNCHER.has(prod_str):
				if not is_ack and token != "" and payment_plugin:
					payment_plugin.acknowledgePurchase(token)
				var launcher_id := str(PRODUCT_ID_TO_LAUNCHER[prod_str])
				var should_equip := (launcher_id == _pending_launcher_id)
				if should_equip:
					_pending_launcher_id = ""
				_grant_iap_launcher(launcher_id, should_equip)

	if found_ad_free:
		_set_ad_free_purchased(true)

func _grant_iap_launcher(launcher_id: String, equip_now: bool) -> void:
	if launcher_id == "":
		return

	var is_new := not (launcher_id in unlocked_iap_launchers)
	if is_new:
		unlocked_iap_launchers.append(launcher_id)
		save_local_purchases()

	if GameManager:
		if not (launcher_id in GameManager.unlocked_launchers):
			GameManager.unlocked_launchers.append(launcher_id)
		if equip_now:
			GameManager.equip_launcher_scenario(launcher_id)
		else:
			GameManager.save_game_data()

	if is_new or equip_now:
		launcher_purchased.emit(launcher_id)

func _sync_game_manager_iap_launchers() -> void:
	if not GameManager or unlocked_iap_launchers.is_empty():
		return

	var changed := false
	for launcher_id in unlocked_iap_launchers:
		if not (launcher_id in GameManager.unlocked_launchers):
			GameManager.unlocked_launchers.append(launcher_id)
			changed = true

	if changed:
		GameManager.save_game_data()

func _set_ad_free_purchased(purchased: bool) -> void:
	var changed := (is_ad_free_purchased != purchased)
	is_ad_free_purchased = purchased
	save_local_purchases()
	_sync_game_manager_premium_state()
	if changed and purchased:
		ad_free_purchased.emit()
	ad_free_state_changed.emit(is_ad_free_purchased)

func _sync_game_manager_premium_state() -> void:
	if GameManager:
		var should_be_premium := bool(GameManager.is_premium or is_ad_free_purchased)
		if is_ad_free_purchased:
			GameManager.is_premium = true
		elif GameManager.is_premium:
			is_ad_free_purchased = true
		if should_be_premium:
			GameManager.save_game_data()

func save_local_purchases() -> void:
	var file = FileAccess.open(PURCHASES_SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var({
			"is_ad_free_purchased": is_ad_free_purchased,
			"unlocked_iap_launchers": unlocked_iap_launchers
		})

func load_local_purchases() -> void:
	unlocked_iap_launchers.clear()
	if FileAccess.file_exists(PURCHASES_SAVE_PATH):
		var file = FileAccess.open(PURCHASES_SAVE_PATH, FileAccess.READ)
		if file:
			var data = file.get_var()
			if data is Dictionary:
				is_ad_free_purchased = bool(data.get("is_ad_free_purchased", false))
				var raw_launchers = data.get("unlocked_iap_launchers", [])
				for item in raw_launchers:
					var l_id := str(item)
					if l_id != "" and not (l_id in unlocked_iap_launchers):
						unlocked_iap_launchers.append(l_id)
			elif data is Array:
				is_ad_free_purchased = "remove_ads" in data or "ad_free" in data

# Mantém compatibilidade com chamadas existentes no menu.gd
func reset_local_purchases() -> void:
	if FileAccess.file_exists(PURCHASES_SAVE_PATH):
		var dir = DirAccess.open("user://")
		if dir:
			dir.remove("purchases.dat")
	is_ad_free_purchased = false
	unlocked_iap_launchers.clear()
	_pending_launcher_id = ""
	if GameManager:
		GameManager.is_premium = false
		GameManager.save_game_data()
	ad_free_state_changed.emit(false)
