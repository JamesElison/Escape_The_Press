# ad_manager.gd (autoload "AdManager")
extends Node

signal rewarded_earned(purpose: String)
signal rewarded_dismissed(purpose: String)
signal privacy_options_availability_changed(is_required: bool)

const IMPL_PATH := "res://core/scripts/singletons/ad_manager_mobile.gd"  # Caminho para o ad_manager_mobile

var _impl: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Platform.has_ads:
		return
	_impl = (load(IMPL_PATH) as GDScript).new()
	add_child(_impl)
	_impl.rewarded_earned.connect(func(p: String): rewarded_earned.emit(p))
	_impl.rewarded_dismissed.connect(func(p: String): rewarded_dismissed.emit(p))
	_impl.privacy_options_availability_changed.connect(
		func(r: bool): privacy_options_availability_changed.emit(r))

func is_privacy_options_required() -> bool:
	return _impl != null and _impl.is_privacy_options_required()

func show_privacy_options() -> void:
	if _impl:
		_impl.show_privacy_options()

func show_interstitial() -> void:
	if _impl:
		_impl.show_interstitial()

func show_rewarded(purpose: String = "coins") -> void:
	if _impl:
		_impl.show_rewarded(purpose)
	elif purpose == "launcher_choice":
		# Sem anúncios na web: libera a escolha do lançador temporário direto
		await get_tree().process_frame
		rewarded_earned.emit(purpose)
