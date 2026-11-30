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
		call_deferred("_init_and_connect_billing")
	else:
		push_warning("Singleton 'GodotGooglePlayBilling' não encontrado neste ambiente.")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if payment_plugin:
			_refresh_ready_state()
			if _is_ready_to_purchase and payment_plugin.has_method("queryPurchases"):
				payment_plugin.queryPurchases("inapp", false)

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
	if payment_plugin.has_signal("purchase_updated") and not payment_plugin.purchase_updated.is_connected(_on_purchases_updated_any):
		payment_plugin.purchase_updated.connect(_on_purchases_updated_any)
	elif payment_plugin.has_signal("purchases_updated") and not payment_plugin.purchases_updated.is_connected(_on_purchases_updated_any):
		payment_plugin.purchases_updated.connect(_on_purchases_updated_any)

	if payment_plugin.has_signal("query_purchases_response") and not payment_plugin.query_purchases_response.is_connected(_on_query_purchases_response_any):
		payment_plugin.query_purchases_response.connect(_on_query_purchases_response_any)

	if payment_plugin.has_signal("acknowledge_purchase_response") and not payment_plugin.acknowledge_purchase_response.is_connected(_on_acknowledge_purchase_response):
		payment_plugin.acknowledge_purchase_response.connect(_on_acknowledge_purchase_response)

func _init_and_connect_billing() -> void:
	if not payment_plugin:
		return

	print("[IAP] Chamando initPlugin() e startConnection()...")
	if payment_plugin.has_method("initPlugin"):
		payment_plugin.initPlugin()
	if payment_plugin.has_method("startConnection"):
		payment_plugin.startConnection()

	await get_tree().create_timer(1.0, true).timeout
	_refresh_ready_state()

func _refresh_ready_state() -> void:
	if not payment_plugin:
		_is_ready_to_purchase = false
		return

	var plugin_ready := false
	if payment_plugin.has_method("isReady"):
		plugin_ready = bool(payment_plugin.isReady())
	elif payment_plugin.has_method("getConnectionState"):
		# 2 = CONNECTED no ConnectionState do BillingClient
		plugin_ready = (int(payment_plugin.getConnectionState()) == 2)

	if plugin_ready and not _is_ready_to_purchase:
		print("[IAP] isReady() retornou true! Atualizando _is_ready_to_purchase=true")
		_on_connected()
	elif not plugin_ready:
		print("[IAP] Aguardando conexão do Billing... isReady=", plugin_ready)

func _ensure_ready_for_purchase() -> bool:
	if _is_ready_to_purchase and payment_plugin:
		return true
	if not payment_plugin:
		return false

	_refresh_ready_state()
	if _is_ready_to_purchase:
		return true

	print("[IAP] Tentando reconectar antes da compra via startConnection()...")
	if payment_plugin.has_method("startConnection"):
		payment_plugin.startConnection()
	await get_tree().create_timer(0.8, true).timeout
	_refresh_ready_state()
	return _is_ready_to_purchase

func _on_connect_error(response_code: int, debug_message: String) -> void:
	_is_ready_to_purchase = false
	print("[IAP] ERRO de conexão | código=", response_code, " | msg=", debug_message)

func _on_disconnected() -> void:
	_is_ready_to_purchase = false
	print("[IAP] Billing desconectado.")

func _on_connected(_arg1 = null, _arg2 = null) -> void:
	_is_ready_to_purchase = true
	print("[IAP] Conectado ao Google Play Billing! _is_ready_to_purchase=true")
	if payment_plugin:
		if payment_plugin.has_method("queryPurchases"):
			payment_plugin.queryPurchases("inapp", false)

		var product_ids := PackedStringArray([REMOVE_ADS_PRODUCT_ID])
		for prod_id in LAUNCHER_TO_PRODUCT_ID.values():
			product_ids.append(str(prod_id))
		if payment_plugin.has_method("queryProductDetails"):
			payment_plugin.queryProductDetails(product_ids, "inapp")

func _on_product_details_response(response: Dictionary) -> void:
	print("[IAP] query_product_details_response: ", response)

func _on_acknowledge_purchase_response(response: Dictionary) -> void:
	print("[IAP] acknowledge_purchase_response: ", response)

func get_launcher_product_id(launcher_id: String) -> String:
	return str(LAUNCHER_TO_PRODUCT_ID.get(launcher_id, ""))

func buy_ad_free() -> void:
	print("[IAP] buy_ad_free() chamado | is_ad_free_purchased=", is_ad_free_purchased, " | ready=", _is_ready_to_purchase, " | plugin=", payment_plugin)
	if is_ad_free_purchased:
		_set_ad_free_purchased(true)
		return

	var ready := await _ensure_ready_for_purchase()
	if not payment_plugin or not ready:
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
		_grant_iap_launcher(launcher_id, true)
		return

	var ready := await _ensure_ready_for_purchase()
	if not payment_plugin or not ready:
		push_warning("Google Play Billing ainda não conectado ou indisponível neste ambiente.")
		return

	_pending_launcher_id = launcher_id
	print("[IAP] Chamando purchase() para: ", product_id)
	var result = payment_plugin.purchase(product_id, "", "", false)
	print("[IAP] Retorno de purchase(): ", result)

func _extract_purchases_from_args(arg1, arg2 = null) -> Array:
	if arg1 is Dictionary:
		var code := int(arg1.get("response_code", arg1.get("responseCode", -1)))
		if code == 0:
			var list = arg1.get("purchases", [])
			if list is Array:
				return list
	elif arg1 is Array:
		return arg1
	elif arg2 is Array:
		if arg1 == null or int(arg1) == 0:
			return arg2
	return []

func _on_query_purchases_response_any(arg1, arg2 = null) -> void:
	print("[IAP] query_purchases_response: ", arg1, " | ", arg2)
	var purchases := _extract_purchases_from_args(arg1, arg2)
	if not purchases.is_empty():
		_process_purchases_list(purchases)

func _on_purchases_updated_any(arg1, arg2 = null) -> void:
	print("[IAP] on_purchase_updated: ", arg1, " | ", arg2)
	var purchases := _extract_purchases_from_args(arg1, arg2)
	if not purchases.is_empty():
		_process_purchases_list(purchases)
	elif payment_plugin and _is_ready_to_purchase:
		payment_plugin.queryPurchases("inapp", false)

func _get_purchase_state(purchase: Dictionary) -> int:
	if purchase.has("purchase_state"):
		return int(purchase["purchase_state"])
	if purchase.has("purchaseState"):
		return int(purchase["purchaseState"])
	if purchase.has("original_json"):
		var raw_json = JSON.parse_string(str(purchase["original_json"]))
		if raw_json is Dictionary and raw_json.has("purchaseState"):
			return int(raw_json["purchaseState"])
	return -1

func _get_purchase_products(purchase: Dictionary) -> Array:
	var raw_products = purchase.get("product_ids", purchase.get("products", purchase.get("productIds", purchase.get("skus", []))))
	var result: Array = []
	if raw_products is Array or raw_products is PackedStringArray:
		for p in raw_products:
			result.append(str(p))
	return result

func _is_purchase_acknowledged(purchase: Dictionary) -> bool:
	if purchase.has("is_acknowledged"):
		return bool(purchase["is_acknowledged"])
	if purchase.has("isAcknowledged"):
		return bool(purchase["isAcknowledged"])
	return false

func _get_purchase_token(purchase: Dictionary) -> String:
	if purchase.has("purchase_token"):
		return str(purchase["purchase_token"])
	if purchase.has("purchaseToken"):
		return str(purchase["purchaseToken"])
	return ""

func _process_purchases_list(purchases: Array) -> void:
	print("[IAP] Processando lista de compras. Quantidade: ", purchases.size())
	var found_ad_free := false

	for purchase in purchases:
		if not (purchase is Dictionary):
			continue

		var state := _get_purchase_state(purchase)
		var products := _get_purchase_products(purchase)
		var is_ack := _is_purchase_acknowledged(purchase)
		var token := _get_purchase_token(purchase)
		print("[IAP] Compra item -> state=", state, " | ack=", is_ack, " | products=", products)

		# No BillingClient JSON original, 0 = PURCHASED; em alguns wrappers, 1 = PURCHASED.
		if state != 0 and state != 1:
			continue

		if REMOVE_ADS_PRODUCT_ID in products:
			found_ad_free = true
			if not is_ack and token != "" and payment_plugin and payment_plugin.has_method("acknowledgePurchase"):
				print("[IAP] Confirmando (acknowledgePurchase) remove_ads...")
				payment_plugin.acknowledgePurchase(token)

		for prod_str in products:
			if PRODUCT_ID_TO_LAUNCHER.has(prod_str):
				if not is_ack and token != "" and payment_plugin and payment_plugin.has_method("acknowledgePurchase"):
					print("[IAP] Confirmando (acknowledgePurchase) lançador: ", prod_str)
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

	print("[IAP] Lançador concedido/sincronizado: ", launcher_id, " | equip_now=", equip_now)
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
	print("[IAP] _set_ad_free_purchased(", purchased, ") | changed=", changed)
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
