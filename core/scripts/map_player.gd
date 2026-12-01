extends Area2D

signal arrived_at_stop(stop_area: Area2D)
signal in_transit(stop_area: Area2D)

@onready var fx_stream = $FXStream
@onready var sprite = $Sprite
@onready var fx_sprite = $FXSprite
@onready var shape = $Shape
@onready var anim = $Anim

func _ready() -> void:
	update_launcher_sprite()
	if EventBus and not EventBus.launcher_changed.is_connected(update_launcher_sprite):
		EventBus.launcher_changed.connect(update_launcher_sprite)

func _exit_tree() -> void:
	if EventBus and EventBus.launcher_changed.is_connected(update_launcher_sprite):
		EventBus.launcher_changed.disconnect(update_launcher_sprite)

func update_launcher_sprite(_launcher_id: String = "") -> void:
	if not is_instance_valid(sprite) or not GameManager:
		return
	var launcher_theme = GameManager.get_current_launcher_theme()
	if launcher_theme and launcher_theme.launcher_map_texture:
		sprite.texture = launcher_theme.launcher_map_texture


func enter_the_level_anim() -> void:
	if is_instance_valid(anim):
		anim.play("enter_the_level")


func _on_area_entered(area: Area2D) -> void:
	if area.name.begins_with("StopArea"):
		arrived_at_stop.emit(area)


func _on_area_exited(area: Area2D) -> void:
	if area.name.begins_with("StopArea"):
		in_transit.emit(area)
