
extends Node

signal ad_free_purchased
signal ad_free_state_changed(is_purchased: bool)
signal launcher_purchased(launcher_id: String)

const PURCHASES_SAVE_PATH := "user://purchases.dat"

const REMOVE_ADS_PRODUCT_ID := "remove_mandatory_ads_5usd"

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


# --------------------------------------------------
# VARIÁVEIS
# --------------------------------------------------

var payment_plugin: BillingClient = null

var is_ad_free_purchased: bool = false
var unlocked_iap_launchers: Array[String] = []

var _is_ready_to_purchase: bool = false
var _connection_initialized: bool = false

var _product_details_loaded: bool = false
var _product_details_query_in_progress: bool = false

var _available_product_ids: Array[String] = []

var _pending_purchase_product_id: String = ""
var _pending_launcher_id: String = ""


# --------------------------------------------------
# INICIALIZAÇÃO
# --------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	load_local_purchases()

	# A sincronização com o GameManager será feita depois
	# que todos os Autoloads tiverem concluído sua inicialização.
	call_deferred("_sync_game_manager_after_startup")

	if not Engine.has_singleton("GodotGooglePlayBilling"):
		push_warning("[IAP] Google Play Billing não encontrado.")
		return

	payment_plugin = BillingClient.new()
	add_child(payment_plugin)

	_connect_billing_signals()

	print("[IAP] Iniciando conexão pelo BillingClient...")

	payment_plugin.start_connection()

func _sync_game_manager_after_startup() -> void:
	var gm = get_node_or_null("/root/GameManager")

	if not is_instance_valid(gm):
		push_warning("[IAP] GameManager não encontrado na inicialização.")
		return

	_sync_game_manager_premium_state()
	_sync_game_manager_iap_launchers()

	print("[IAP] Compras sincronizadas com o GameManager.")


func _connect_billing_signals() -> void:
	if not payment_plugin:
		return

	if not payment_plugin.connected.is_connected(_on_connected):
		payment_plugin.connected.connect(_on_connected)

	if not payment_plugin.disconnected.is_connected(_on_disconnected):
		payment_plugin.disconnected.connect(_on_disconnected)

	if not payment_plugin.connect_error.is_connected(_on_connect_error):
		payment_plugin.connect_error.connect(_on_connect_error)

	if not payment_plugin.query_product_details_response.is_connected(_on_product_details_response):
		payment_plugin.query_product_details_response.connect(_on_product_details_response)

	if not payment_plugin.on_purchase_updated.is_connected(_on_purchases_updated_any):
		payment_plugin.on_purchase_updated.connect(_on_purchases_updated_any)

	if not payment_plugin.query_purchases_response.is_connected(_on_query_purchases_response_any):
		payment_plugin.query_purchases_response.connect(_on_query_purchases_response_any)

	if not payment_plugin.acknowledge_purchase_response.is_connected(_on_acknowledge_purchase_response):
		payment_plugin.acknowledge_purchase_response.connect(_on_acknowledge_purchase_response)


# --------------------------------------------------
# CICLO DE VIDA DO APLICATIVO
# --------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if not payment_plugin:
			return

		if _check_plugin_ready_state():
			print("[IAP] Aplicativo retomado. Atualizando compras...")
			payment_plugin.query_purchases(BillingClient.ProductType.INAPP)


# --------------------------------------------------
# CONEXÃO COM GOOGLE PLAY BILLING
# --------------------------------------------------

func _on_connected() -> void:
	_is_ready_to_purchase = true
	_connection_initialized = true

	print("[IAP] Conectado ao Google Play Billing!")

	# Consulta as compras já realizadas pelo usuário.
	payment_plugin.query_purchases(BillingClient.ProductType.INAPP)

	# Consulta os detalhes dos produtos cadastrados.
	_request_product_details()


func _on_disconnected() -> void:
	_is_ready_to_purchase = false
	_connection_initialized = false

	_product_details_loaded = false
	_product_details_query_in_progress = false

	_available_product_ids.clear()

	print("[IAP] Billing desconectado.")


func _on_connect_error(response_code: int, debug_message: String) -> void:
	_is_ready_to_purchase = false
	_connection_initialized = false

	print(
		"[IAP] ERRO DE CONEXÃO | código=",
		response_code,
		" | mensagem=",
		debug_message
	)


func _check_plugin_ready_state() -> bool:
	if not payment_plugin:
		_is_ready_to_purchase = false
		return false

	if payment_plugin.is_ready():
		if not _connection_initialized:
			_on_connected()

		return true

	_is_ready_to_purchase = false
	return false


# --------------------------------------------------
# CONSULTA DOS PRODUTOS
# --------------------------------------------------

func _request_product_details() -> void:
	if not payment_plugin:
		return

	if not _is_ready_to_purchase:
		return

	if _product_details_query_in_progress:
		return

	var product_ids := PackedStringArray()

	product_ids.append(REMOVE_ADS_PRODUCT_ID)

	for product_id in LAUNCHER_TO_PRODUCT_ID.values():
		product_ids.append(str(product_id))

	_product_details_query_in_progress = true
	_product_details_loaded = false

	print("[IAP] Consultando detalhes dos produtos...")
	print("[IAP] IDs enviados: ", product_ids)

	payment_plugin.query_product_details(
		product_ids,
		BillingClient.ProductType.INAPP
	)


func _on_product_details_response(response: Dictionary) -> void:
	print("[IAP] RESPOSTA DA CONSULTA DE PRODUTOS:")
	print(response)

	_product_details_query_in_progress = false

	var response_code := int(response.get("response_code", -1))

	if response_code != BillingClient.BillingResponseCode.OK:
		_product_details_loaded = false

		push_error(
			"[IAP] Falha ao consultar produtos. Código: %s | Mensagem: %s"
			% [
				response_code,
				response.get("debug_message", "")
			]
		)

		return

	var products = response.get("product_details", [])

	_available_product_ids.clear()

	if products is Array:
		for product in products:
			if not (product is Dictionary):
				continue

			var product_id := str(
				product.get("product_id", product.get("productId", ""))
			)

			if product_id != "":
				if not product_id in _available_product_ids:
					_available_product_ids.append(product_id)

				print("[IAP] Produto encontrado: ", product_id)

	_product_details_loaded = true

	print(
		"[IAP] Total de produtos encontrados: ",
		_available_product_ids.size()
	)

	if REMOVE_ADS_PRODUCT_ID in _available_product_ids:
		print("[IAP] Produto de remoção de anúncios disponível!")
	else:
		push_warning(
			"[IAP] Produto de remoção de anúncios NÃO encontrado: "
			+ REMOVE_ADS_PRODUCT_ID
		)

	# Se o usuário tentou comprar antes da consulta terminar,
	# a compra será iniciada agora, caso o produto exista.
	_try_start_pending_purchase()


# --------------------------------------------------
# INÍCIO DE UMA COMPRA
# --------------------------------------------------

func _queue_purchase(product_id: String, launcher_id: String = "") -> void:
	_pending_purchase_product_id = product_id
	_pending_launcher_id = launcher_id
	save_local_purchases()

	if not _check_plugin_ready_state():
		push_warning("[IAP] Google Play Billing ainda não está conectado.")

		if payment_plugin:
			print("[IAP] Tentando restabelecer a conexão...")
			payment_plugin.start_connection()

		return

	_try_start_pending_purchase()


func _try_start_pending_purchase() -> void:
	if _pending_purchase_product_id == "":
		return

	if not _check_plugin_ready_state():
		return

	# Ainda aguardando os detalhes dos produtos.
	if not _product_details_loaded:
		print("[IAP] Aguardando consulta dos produtos...")

		if not _product_details_query_in_progress:
			_request_product_details()

		return

	var product_id := _pending_purchase_product_id

	# Impede a tentativa de compra de um produto inexistente
	# na resposta recebida do Google Play.
	if not product_id in _available_product_ids:
		push_error(
			"[IAP] Produto não encontrado na consulta: " + product_id
		)

		_pending_purchase_product_id = ""
		_pending_launcher_id = ""

		return

	_pending_purchase_product_id = ""

	_launch_purchase(product_id)


func _launch_purchase(product_id: String) -> void:
	if not payment_plugin:
		return

	print("[IAP] Iniciando compra: ", product_id)

	var result: Dictionary = payment_plugin.purchase(
		product_id,
		"",
		"",
		false
	)

	print("[IAP] Retorno de purchase(): ", result)

	var response_code := int(result.get("response_code", -1))

	if response_code != BillingClient.BillingResponseCode.OK:
		push_error(
			"[IAP] Não foi possível iniciar a compra. Código: %s | Mensagem: %s"
			% [
				response_code,
				result.get("debug_message", "")
			]
		)

		# Caso o produto já pertença ao usuário, atualiza
		# a lista de compras para restaurar o benefício.
		if response_code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED:
			payment_plugin.query_purchases(BillingClient.ProductType.INAPP)
		else:
			_pending_launcher_id = ""
			save_local_purchases()


# --------------------------------------------------
# COMPRAR REMOÇÃO DE ANÚNCIOS
# --------------------------------------------------

func buy_ad_free() -> void:
	print(
		"[IAP] buy_ad_free() chamado | comprado=",
		is_ad_free_purchased,
		" | ready=",
		_is_ready_to_purchase
	)

	if is_ad_free_purchased:
		_set_ad_free_purchased(true)
		return

	_queue_purchase(REMOVE_ADS_PRODUCT_ID)


# --------------------------------------------------
# COMPRAR LANÇADORES
# --------------------------------------------------

func get_launcher_product_id(launcher_id: String) -> String:
	return str(LAUNCHER_TO_PRODUCT_ID.get(launcher_id, ""))


func buy_launcher(launcher_id: String) -> void:
	var product_id := get_launcher_product_id(launcher_id)

	print(
		"[IAP] buy_launcher() chamado | launcher_id=",
		launcher_id,
		" | product_id=",
		product_id
	)

	if product_id == "":
		push_warning(
			"[IAP] Lançador sem produto IAP configurado: " + launcher_id
		)
		return

	if launcher_id in unlocked_iap_launchers:
		_grant_iap_launcher(launcher_id, true)
		return

	_queue_purchase(product_id, launcher_id)


# --------------------------------------------------
# EXTRAÇÃO DAS COMPRAS RECEBIDAS
# --------------------------------------------------

func _extract_purchases_from_args(arg1, arg2 = null) -> Array:
	if arg1 is Dictionary:
		var code := int(
			arg1.get("response_code", arg1.get("responseCode", -1))
		)

		if code == BillingClient.BillingResponseCode.OK:
			var list = arg1.get("purchases", [])

			if list is Array:
				return list

	elif arg1 is Array:
		return arg1

	elif arg2 is Array:
		if arg1 == null or int(arg1) == BillingClient.BillingResponseCode.OK:
			return arg2

	return []


func _on_query_purchases_response_any(arg1, arg2 = null) -> void:
	print("[IAP] query_purchases_response: ", arg1, " | ", arg2)

	var purchases := _extract_purchases_from_args(arg1, arg2)

	if not purchases.is_empty():
		_process_purchases_list(purchases)

	# Só remove compras com uma resposta OK do Google (mesmo com lista vazia).
	# Em caso de erro ou sem resposta válida, nada é removido.
	if arg1 is Dictionary and int(arg1.get("response_code", -1)) == BillingClient.BillingResponseCode.OK:
		_revoke_missing_purchases(purchases)


func _on_purchases_updated_any(arg1, arg2 = null) -> void:
	print("[IAP] on_purchase_updated: ", arg1, " | ", arg2)

	var purchases := _extract_purchases_from_args(arg1, arg2)

	if not purchases.is_empty():
		_process_purchases_list(purchases)
	elif payment_plugin and _is_ready_to_purchase:
		# Atualiza o estado após cancelamento ou retorno
		# sem uma lista de compras na resposta.
		payment_plugin.query_purchases(BillingClient.ProductType.INAPP)


# --------------------------------------------------
# LEITURA DOS DADOS DE UMA COMPRA
# --------------------------------------------------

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
	var raw_products = purchase.get(
		"product_ids",
		purchase.get(
			"products",
			purchase.get(
				"productIds",
				purchase.get("skus", [])
			)
		)
	)

	var result: Array = []

	if raw_products is Array or raw_products is PackedStringArray:
		for product in raw_products:
			result.append(str(product))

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


# --------------------------------------------------
# PROCESSAMENTO DAS COMPRAS
# --------------------------------------------------

func _process_purchases_list(purchases: Array) -> void:
	print(
		"[IAP] Processando lista de compras. Quantidade: ",
		purchases.size()
	)

	var found_ad_free := false

	for purchase in purchases:
		if not (purchase is Dictionary):
			continue

		var state := _get_purchase_state(purchase)
		var products := _get_purchase_products(purchase)
		var is_ack := _is_purchase_acknowledged(purchase)
		var token := _get_purchase_token(purchase)

		print(
			"[IAP] Compra item -> state=",
			state,
			" | ack=",
			is_ack,
			" | products=",
			products
		)

		# IMPORTANTE:
		# 0 = UNSPECIFIED
		# 1 = PURCHASED
		# 2 = PENDING
		#
		# Somente PURCHASED concede os benefícios.

		if state != BillingClient.PurchaseState.PURCHASED:
			if state == BillingClient.PurchaseState.PENDING:
				print("[IAP] Compra pendente. Aguardando confirmação do Google Play.")
			else:
				print("[IAP] Compra não concluída. Nenhum benefício concedido.")

			continue

		var recognized_purchase := false

		# Remoção de anúncios.
		if REMOVE_ADS_PRODUCT_ID in products:
			found_ad_free = true
			recognized_purchase = true

		# Lançadores.
		for product_id in products:
			if PRODUCT_ID_TO_LAUNCHER.has(product_id):
				recognized_purchase = true

				var launcher_id := str(
					PRODUCT_ID_TO_LAUNCHER[product_id]
				)

				var should_equip := (
					launcher_id == _pending_launcher_id
				)

				if should_equip:
					_pending_launcher_id = ""
					save_local_purchases()

				_grant_iap_launcher(launcher_id, should_equip)

		# Confirmação da compra junto ao Google Play.
		if recognized_purchase and not is_ack and token != "":
			print("[IAP] Confirmando compra com acknowledge_purchase()...")
			payment_plugin.acknowledge_purchase(token)

	if found_ad_free:
		_set_ad_free_purchased(true)


# --------------------------------------------------
# RESPOSTA DO ACKNOWLEDGE
# --------------------------------------------------

func _on_acknowledge_purchase_response(response: Dictionary) -> void:
	print("[IAP] acknowledge_purchase_response: ", response)

	var response_code := int(response.get("response_code", -1))

	if response_code == BillingClient.BillingResponseCode.OK:
		print("[IAP] Compra confirmada com sucesso pelo Google Play.")
	else:
		push_warning(
			"[IAP] Falha ao confirmar compra: "
			+ str(response.get("debug_message", ""))
		)


# --------------------------------------------------
# CONCEDER LANÇADORES
# --------------------------------------------------

func _grant_iap_launcher(launcher_id: String, equip_now: bool) -> void:
	if launcher_id == "":
		return

	var is_new := not (launcher_id in unlocked_iap_launchers)

	if is_new:
		unlocked_iap_launchers.append(launcher_id)
		save_local_purchases()

	var gm = get_node_or_null("/root/GameManager")

	if is_instance_valid(gm):
		if not launcher_id in gm.unlocked_launchers:
			gm.unlocked_launchers.append(launcher_id)

		if equip_now:
			gm.equip_purchased_launcher(launcher_id)

	print(
		"[IAP] Lançador concedido/sincronizado: ",
		launcher_id,
		" | equip_now=",
		equip_now
	)

	# Restaurações de compras antigas não são anunciadas como compra nova
	if is_new or equip_now:
		launcher_purchased.emit(launcher_id)


# --------------------------------------------------
# REMOVER COMPRAS REEMBOLSADAS / REVOGADAS
# --------------------------------------------------

func _revoke_missing_purchases(purchases: Array) -> void:
	var owned: Array = []

	for purchase in purchases:
		if purchase is Dictionary and _get_purchase_state(purchase) == BillingClient.PurchaseState.PURCHASED:
			owned.append_array(_get_purchase_products(purchase))

	var revoked: Array[String] = []

	for launcher_id in unlocked_iap_launchers:
		if not get_launcher_product_id(launcher_id) in owned:
			revoked.append(launcher_id)

	var ad_free_revoked := is_ad_free_purchased and not REMOVE_ADS_PRODUCT_ID in owned

	if revoked.is_empty() and not ad_free_revoked:
		return

	var gm = get_node_or_null("/root/GameManager")

	if not is_instance_valid(gm):
		return

	for launcher_id in revoked:
		unlocked_iap_launchers.erase(launcher_id)
		gm.unlocked_launchers.erase(launcher_id)

	if gm.equipped_launcher in revoked:
		gm.equipped_launcher = "marble"
		EventBus.launcher_changed.emit(gm.equipped_launcher)

	if ad_free_revoked:
		is_ad_free_purchased = false
		gm.is_premium = false
		ad_free_state_changed.emit(false)

	save_local_purchases()
	gm.save_game_data()

	print("[IAP] Compras revogadas. Lançadores: ", revoked, " | anúncios: ", ad_free_revoked)


func _sync_game_manager_iap_launchers() -> void:
	var gm = get_node_or_null("/root/GameManager")

	if not is_instance_valid(gm):
		return

	if unlocked_iap_launchers.is_empty():
		return

	for launcher_id in unlocked_iap_launchers:
		if not launcher_id in gm.unlocked_launchers:
			gm.unlocked_launchers.append(launcher_id)

	# Não chamar save_game_data() aqui.
	# A posse dos lançadores já é persistida pelo InAppManager
	# e também pode ser restaurada pela consulta à Play Store.


# --------------------------------------------------
# REMOÇÃO DE ANÚNCIOS
# --------------------------------------------------

func _set_ad_free_purchased(purchased: bool) -> void:
	var changed := (is_ad_free_purchased != purchased)

	is_ad_free_purchased = purchased

	save_local_purchases()
	_sync_game_manager_premium_state()

	print(
		"[IAP] _set_ad_free_purchased(",
		purchased,
		") | changed=",
		changed
	)

	if changed and purchased:
		ad_free_purchased.emit()

	ad_free_state_changed.emit(is_ad_free_purchased)


func _sync_game_manager_premium_state() -> void:
	var gm = get_node_or_null("/root/GameManager")

	if not is_instance_valid(gm):
		return

	# A compra confirmada na Play Store concede o Premium.
	if is_ad_free_purchased:
		gm.is_premium = true

	# IMPORTANTE:
	# Não salvar o GameManager nesta função.
	# O arquivo de progresso pertence ao GameManager.


# --------------------------------------------------
# SALVAMENTO LOCAL
# --------------------------------------------------

func save_local_purchases() -> void:
	var file = FileAccess.open(
		PURCHASES_SAVE_PATH,
		FileAccess.WRITE
	)

	if file:
		file.store_var({
			"is_ad_free_purchased": is_ad_free_purchased,
			"unlocked_iap_launchers": unlocked_iap_launchers,
			"pending_launcher_id": _pending_launcher_id
		})


func load_local_purchases() -> void:
	unlocked_iap_launchers.clear()

	if not FileAccess.file_exists(PURCHASES_SAVE_PATH):
		return

	var file = FileAccess.open(
		PURCHASES_SAVE_PATH,
		FileAccess.READ
	)

	if not file:
		return

	var data = file.get_var()

	if data is Dictionary:
		is_ad_free_purchased = bool(
			data.get("is_ad_free_purchased", false)
		)

		_pending_launcher_id = str(data.get("pending_launcher_id", ""))

		var raw_launchers = data.get(
			"unlocked_iap_launchers",
			[]
		)

		for item in raw_launchers:
			var launcher_id := str(item)

			if launcher_id != "" and not launcher_id in unlocked_iap_launchers:
				unlocked_iap_launchers.append(launcher_id)

	elif data is Array:
		is_ad_free_purchased = (
			"remove_ads" in data or "ad_free" in data
		)


# --------------------------------------------------
# RESET LOCAL
# --------------------------------------------------

# Mantém compatibilidade com chamadas existentes no menu.gd.

func reset_local_purchases() -> void:
	if FileAccess.file_exists(PURCHASES_SAVE_PATH):
		var dir = DirAccess.open("user://")

		if dir:
			dir.remove("purchases.dat")

	is_ad_free_purchased = false
	unlocked_iap_launchers.clear()

	_pending_purchase_product_id = ""
	_pending_launcher_id = ""

	_available_product_ids.clear()
	_product_details_loaded = false

	if GameManager:
		GameManager.is_premium = false
		GameManager.save_game_data()

	ad_free_state_changed.emit(false)
