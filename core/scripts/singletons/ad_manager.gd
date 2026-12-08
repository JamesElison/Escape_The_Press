extends Node

signal rewarded_earned(purpose: String)
signal rewarded_dismissed(purpose: String)
# Avisa o botão "Configurações de privacidade" quando ele deve (ou não) aparecer
signal privacy_options_availability_changed(is_required: bool)

# --- CONSENTIMENTO (UMP) ---
# Use apenas em testes. Em produção, tudo isto deve ficar como está.
const UMP_DEBUG_FORCE_EEA := false             # simula usuário na Europa (precisa do id do aparelho)
const UMP_DEBUG_RESET_CONSENT := false        # apaga a escolha salva, para ver a mensagem de novo
const UMP_TEST_DEVICE_HASHED_IDS: Array[String] = ["4C1DBEE219187C6BF4F280B894FE4D1C"]  # o id aparece no logcat

var _ads_started := false
var _ads_initializing := false
var _init_listener: OnInitializationCompleteListener
var _privacy_options_required := false

var _rewarded_purpose: String = "coins"
var _earned_in_current_rewarded: bool = false

var interstitial_ad: InterstitialAd
var rewarded_ad: RewardedAd

var interstitial_load_callback := InterstitialAdLoadCallback.new()
var interstitial_content_callback := FullScreenContentCallback.new()
var rewarded_load_callback := RewardedAdLoadCallback.new()
var rewarded_content_callback := FullScreenContentCallback.new()
var rewarded_listener := OnUserEarnedRewardListener.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	_setup_callbacks()
	
	# Fora do Android/iOS (ex.: editor no PC) não existe UMP: segue direto.
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		_start_ads()
		return
	
	_gather_consent()

# --- FLUXO DO UMP (consentimento / privacidade) ---
func _gather_consent() -> void:
	var request := ConsentRequestParameters.new()
	request.tag_for_under_age_of_consent = false
	
	if UMP_DEBUG_FORCE_EEA:
		var debug_settings := ConsentDebugSettings.new()
		debug_settings.debug_geography = DebugGeography.Values.EEA
		debug_settings.test_device_hashed_ids = UMP_TEST_DEVICE_HASHED_IDS
		request.consent_debug_settings = debug_settings
	
	var info: ConsentInformation = UserMessagingPlatform.consent_information
	if UMP_DEBUG_RESET_CONSENT:
		info.reset()
	
	info.update(request, _on_consent_info_updated, _on_consent_info_update_failed)

func _on_consent_info_updated() -> void:
	var info: ConsentInformation = UserMessagingPlatform.consent_information
	# Status: 0=UNKNOWN, 1=NOT_REQUIRED, 2=REQUIRED, 3=OBTAINED
	print("[UMP] Status do consentimento: ", info.get_consent_status(),
			" | formulário disponível: ", info.get_is_consent_form_available())
	_refresh_privacy_options_status()
	
	if info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED \
			and info.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_consent_form_loaded, _on_consent_form_load_failed)
	else:
		_start_ads_if_allowed()

func _on_consent_info_update_failed(form_error: FormError) -> void:
	print("[UMP] Falha ao atualizar consentimento: ", _form_error_text(form_error))
	# O SDK mantém o status da sessão anterior, se existir.
	_refresh_privacy_options_status()
	_start_ads_if_allowed()

func _on_consent_form_loaded(consent_form: ConsentForm) -> void:
	consent_form.show(_on_consent_form_dismissed)

func _on_consent_form_load_failed(form_error: FormError) -> void:
	print("[UMP] Falha ao carregar o formulário: ", _form_error_text(form_error))
	_start_ads_if_allowed()

func _on_consent_form_dismissed(form_error: FormError) -> void:
	if form_error:
		print("[UMP] Erro ao exibir o formulário: ", _form_error_text(form_error))
	_refresh_privacy_options_status()
	_start_ads_if_allowed()

func _can_request_ads() -> bool:
	var info: ConsentInformation = UserMessagingPlatform.consent_information
	var status := info.get_consent_status()
	return status == ConsentInformation.ConsentStatus.OBTAINED \
			or status == ConsentInformation.ConsentStatus.NOT_REQUIRED

func _start_ads_if_allowed() -> void:
	if _can_request_ads():
		_start_ads()
	else:
		print("[UMP] Anúncios ainda não liberados pelo status de consentimento.")

func _start_ads() -> void:
	if _ads_started or _ads_initializing:
		return
	_ads_initializing = true
	
	# Editor/desktop: comportamento antigo (não há SDK real nem UMP)
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		MobileAds.initialize()
		if is_inside_tree():
			await get_tree().process_frame
		_on_mobile_ads_ready()
		return
	
	# Android: só carrega anúncios DEPOIS que o SDK avisar que terminou de inicializar.
	# (Carregar antes derruba o app: "MobileAds.initialize must be called before using the SDK")
	_init_listener = OnInitializationCompleteListener.new()
	_init_listener.on_initialization_complete = _on_mobile_ads_initialized
	MobileAds.initialize(_init_listener)

func _on_mobile_ads_initialized(_status: InitializationStatus) -> void:
	print("[ADS] MobileAds inicializado.")
	_on_mobile_ads_ready()

func _on_mobile_ads_ready() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_ads_started = true
	_load_interstitial()
	_load_rewarded()

# --- PONTO DE ENTRADA DE PRIVACIDADE ---
func is_privacy_options_required() -> bool:
	return _privacy_options_required

func show_privacy_options() -> void:
	if not _privacy_options_required:
		return
	UserMessagingPlatform.show_privacy_options_form(_on_privacy_options_dismissed)

func _on_privacy_options_dismissed(form_error: FormError) -> void:
	if form_error:
		print("[UMP] Erro nas opções de privacidade: ", _form_error_text(form_error))
	_refresh_privacy_options_status()
	_start_ads_if_allowed()

func _refresh_privacy_options_status() -> void:
	var info: ConsentInformation = UserMessagingPlatform.consent_information
	var required: bool = info.get_privacy_options_requirement_status() \
			== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
	if required != _privacy_options_required:
		_privacy_options_required = required
		privacy_options_availability_changed.emit(required)

func _form_error_text(form_error) -> String:
	if form_error == null:
		return ""
	var msg = form_error.get("message")
	return str(msg) if msg != null else str(form_error)

func _setup_callbacks() -> void:
	# Callbacks do Interstitial
	interstitial_load_callback.on_ad_loaded = _on_interstitial_loaded
	interstitial_load_callback.on_ad_failed_to_load = _on_interstitial_failed_to_load
	interstitial_content_callback.on_ad_dismissed_full_screen_content = _on_interstitial_dismissed
	interstitial_content_callback.on_ad_failed_to_show_full_screen_content = _on_interstitial_failed_to_show

	# Callbacks do Rewarded
	rewarded_load_callback.on_ad_loaded = _on_rewarded_loaded
	rewarded_load_callback.on_ad_failed_to_load = _on_rewarded_failed_to_load
	rewarded_content_callback.on_ad_dismissed_full_screen_content = _on_rewarded_dismissed
	rewarded_content_callback.on_ad_failed_to_show_full_screen_content = _on_rewarded_failed_to_show

	# Listener de Recompensa do Rewarded
	rewarded_listener.on_user_earned_reward = _on_user_earned_reward

func _on_interstitial_loaded(ad: InterstitialAd) -> void:
	interstitial_ad = ad
	if interstitial_ad:
		interstitial_ad.full_screen_content_callback = interstitial_content_callback
	print("Interstitial carregado com sucesso!")

func _on_interstitial_failed_to_load(error: LoadAdError) -> void:
	interstitial_ad = null
	print("Falha ao carregar Interstitial: ", error.message if error else "")

func _on_interstitial_dismissed() -> void:
	interstitial_ad = null
	_load_interstitial()

func _on_interstitial_failed_to_show(_error = null) -> void:
	interstitial_ad = null
	_load_interstitial()

func _on_rewarded_loaded(ad: RewardedAd) -> void:
	rewarded_ad = ad
	if rewarded_ad:
		rewarded_ad.full_screen_content_callback = rewarded_content_callback
	print("Rewarded Ad carregado com sucesso!")

func _on_rewarded_failed_to_load(error: LoadAdError) -> void:
	rewarded_ad = null
	print("Falha ao carregar Rewarded: ", error.message if error else "")

func _on_rewarded_dismissed() -> void:
	var finished_purpose := _rewarded_purpose
	var earned := _earned_in_current_rewarded
	rewarded_ad = null
	_earned_in_current_rewarded = false
	_rewarded_purpose = "coins"
	_load_rewarded()
	rewarded_dismissed.emit(finished_purpose)
	if finished_purpose == "launcher_choice":
		call_deferred("_emit_rewarded_earned_safe", finished_purpose)
	elif earned and finished_purpose != "coins":
		call_deferred("_emit_rewarded_earned_safe", finished_purpose)

func _on_rewarded_failed_to_show(_error = null) -> void:
	var finished_purpose := _rewarded_purpose
	rewarded_ad = null
	_earned_in_current_rewarded = false
	_rewarded_purpose = "coins"
	_load_rewarded()
	if finished_purpose == "launcher_choice":
		call_deferred("_emit_rewarded_earned_safe", finished_purpose)

func _emit_rewarded_earned_safe(purpose: String) -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	rewarded_earned.emit(purpose)

func _on_user_earned_reward(_reward) -> void:
	print("Recompensa garantida pelo AdMob!")
	_earned_in_current_rewarded = true
	if _rewarded_purpose == "coins" and is_instance_valid(GameManager):
		GameManager.grant_ad_reward()

# --- INTERSTITIAL (Derrotas e Vitórias) ---
func _load_interstitial() -> void:
	if not _ads_started:
		return
	var unit_id := "ca-app-pub-3940256099942544/1033173712" # ID de Teste do Google
	if OS.get_name() == "iOS":
		unit_id = "ca-app-pub-3940256099942544/4411468910"
		
	InterstitialAdLoader.new().load(unit_id, AdRequest.new(), interstitial_load_callback)

func show_interstitial() -> void:
	if is_instance_valid(GameManager) and GameManager.is_premium:
		return
		
	if interstitial_ad:
		interstitial_ad.show()
	else:
		print("Interstitial AdMob ainda não carregou.")
		_load_interstitial()


# --- REWARDED (Recompensa de 2.000 coins a cada 15 casas) ---
func _load_rewarded() -> void:
	if not _ads_started:
		return
	var unit_id := "ca-app-pub-3940256099942544/5224354917" # ID de Teste do Google
	if OS.get_name() == "iOS":
		unit_id = "ca-app-pub-3940256099942544/1712485313"
		
	RewardedAdLoader.new().load(unit_id, AdRequest.new(), rewarded_load_callback)

func show_rewarded(purpose: String = "coins") -> void:
	_rewarded_purpose = purpose
	_earned_in_current_rewarded = false
	if rewarded_ad:
		rewarded_ad.show(rewarded_listener)
	else:
		print("Rewarded Ad ainda não carregou.")
		var fallback_purpose := _rewarded_purpose
		_rewarded_purpose = "coins"
		_load_rewarded()
		if fallback_purpose == "launcher_choice":
			call_deferred("_emit_rewarded_earned_safe", fallback_purpose)
