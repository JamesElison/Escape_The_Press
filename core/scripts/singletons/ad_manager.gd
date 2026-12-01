extends Node

signal rewarded_earned(purpose: String)
signal rewarded_dismissed(purpose: String)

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
	
	# Inicializa a SDK do AdMob
	MobileAds.initialize()
	
	_setup_callbacks()
	
	if is_inside_tree():
		await get_tree().process_frame
	if is_instance_valid(self) and is_inside_tree():
		_load_interstitial()
		_load_rewarded()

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
