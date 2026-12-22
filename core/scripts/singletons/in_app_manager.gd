# in_app_manager.gd (autoload "InAppManager")
extends Node

signal ad_free_purchased
signal ad_free_state_changed(is_purchased: bool)
signal launcher_purchased(launcher_id: String)

const IMPL_PATH := "res://core/scripts/singletons/in_app_manager_mobile.gd"  # Caminho para o verdadeiro in_app_manager_mobile

var _impl: Node = null

# GameManager e menu.gd leem esta propriedade
var is_ad_free_purchased: bool:
	get:
		return _impl != null and _impl.is_ad_free_purchased

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Platform.has_billing:
		return
	_impl = (load(IMPL_PATH) as GDScript).new()
	add_child(_impl)
	_impl.ad_free_purchased.connect(func(): ad_free_purchased.emit())
	_impl.ad_free_state_changed.connect(func(v: bool): ad_free_state_changed.emit(v))
	_impl.launcher_purchased.connect(func(id: String): launcher_purchased.emit(id))

func buy_ad_free() -> void:
	if _impl:
		_impl.buy_ad_free()

func buy_launcher(launcher_id: String) -> void:
	if _impl:
		_impl.buy_launcher(launcher_id)

func reset_local_purchases() -> void:
	if _impl:
		_impl.reset_local_purchases()
