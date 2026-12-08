extends Node

const GAME_KEY_RELEASE := "SUA_GAME_KEY"
const SECRET_KEY_RELEASE := "SUA_SECRET_KEY"
const GAME_KEY_TEST := "GAME_KEY_DO_JOGO_DE_TESTE"
const SECRET_KEY_TEST := "SECRET_KEY_DO_JOGO_DE_TESTE"

var _ga: Object = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Engine.has_singleton("GameAnalytics"):
		push_warning("Analytics: singleton GameAnalytics indisponível.")
		return

	_ga = Engine.get_singleton("GameAnalytics")

	_ga.configureBuild(str(ProjectSettings.get_setting("application/config/version", "0.0.0")))
	_ga.configureAvailableResourceCurrencies(["coins"])
	_ga.configureAvailableResourceItemTypes(["reward", "shop"])

	if OS.is_debug_build():
		_ga.init(GAME_KEY_TEST, SECRET_KEY_TEST)
	else:
		_ga.init(GAME_KEY_RELEASE, SECRET_KEY_RELEASE)


func _ok() -> bool:
	return _ga != null


# --- Consentimento (GDPR/UMP): chame com false até o jogador aceitar ---
func set_consent(allowed: bool) -> void:
	if _ok():
		_ga.setEnabledEventSubmission(allowed)


# --- Progressão ---
func level_start() -> void:
	_progression("start", 0)

func level_complete(score: int = 0) -> void:
	_progression("complete", score)

func level_fail() -> void:
	_progression("fail", 0)

func _progression(status: String, score: int) -> void:
	if not _ok() or GameManager.is_attract_mode:
		return
	var world := str(GameManager.current_biome)
	var level := "level_%02d" % GameManager.current_level
	_ga.addProgressionEvent(status, world, level, "", {"score": score})


# --- Economia (evite chamar a cada moeda coletada) ---
func coins_earned(amount: int, item_id: String) -> void:
	if _ok() and amount > 0:
		_ga.addResourceEvent("source", "coins", amount, "reward", item_id, {})

func coins_spent(amount: int, item_id: String) -> void:
	if _ok() and amount > 0:
		_ga.addResourceEvent("sink", "coins", amount, "shop", item_id, {})


# --- Anúncios (adAction: show, clicked, failed_show, reward_received) ---
func ad_event(action: String, ad_type: String, placement: String) -> void:
	if _ok():
		_ga.addAdEvent(action, ad_type, "admob", placement, {})


# --- Eventos de design (1 a 5 segmentos separados por ":") ---
func design(event_id: String, value: float = 0.0) -> void:
	if _ok():
		_ga.addDesignEventWithValue(event_id, value)


# --- Compra real (valor em centavos) ---
func purchase(currency: String, cents: int, item_id: String, product_id: String, purchase_token: String) -> void:
	if not _ok():
		return
	_ga.addBusinessEvent(currency, cents, "iap", item_id, "shop", {
		"product_id": product_id,
		"purchase_token": purchase_token,
	})
