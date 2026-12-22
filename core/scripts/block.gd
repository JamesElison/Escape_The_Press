extends AnimatableBody2D

const BLOCK_SCENE = preload("res://core/entities/enemies/block.tscn")
const ESPECIAL_BLOCK = preload("res://core/entities/effects/especial_block.tscn")
const GRID_SIZE: float = 64.0
const PARTICLES_SCENE = preload("res://core/entities/effects/block_explosion_particles.tscn")
const BLOCK_ANIMATIONS_SCENE = preload("res://core/entities/effects/block_animations.tscn")

var affected_block: bool = false: set = set_affected_block
var droped_block: bool = false: set = set_droped_block
var animate_on_press_hit: bool = false
var block_color: int = -1: set = set_block_color
var is_moving: bool = false
var has_landed: bool = false
var is_being_destroyed: bool = false
var is_mystery_active: bool = false

@export var fall_speed: float = 600.0
var spawn_position: Vector2

@onready var block_color_change_sound = $BlockColorChangeSound
@onready var block_explode_sound = $BlockExplodeSound
@onready var block_explode_group_sound = $BlockExplodeGroupSound
@onready var block_move_up_sound = $BlockMoveUpSound
@onready var block_move_down_sound = $BlockMoveDownSound
@onready var block_sprite = $BlockSprite
@onready var block_timer = $BlockTimer
@onready var shine_timer = $ShineTimer
@onready var block_anim = $BlockAnim
@onready var coin_anim = $CoinAnim
@onready var mystery_label = $MysteryLabel
@onready var fluid_fx = $Fluid_Tube_Right

# Referência dinâmica opcional para o AnimatedSprite2D interno do bloco (se o tema usar)
var animated_block_node: AnimatedSprite2D = null
var especial_instance: Node2D = null

const COLOR_FILENAMES = [
	"red_block.png", "green_block.png", "blue_block.png", "white_block.png",
	"cyan_block.png", "magenta_block.png", "yellow_block.png",
	"black_block.png"
]
const BRIGHT_FILENAMES = [
	"red_block_bright.png", "green_block_bright.png", "blue_block_bright.png", "white_block.png",
	"cyan_block_bright.png", "magenta_block_bright.png", "yellow_block_bright.png",
	"black_block.png"
]

func _ready() -> void:
	especific_fx()
	update_theme_sounds()
	if is_instance_valid(mystery_label):
		mystery_label.hide()
		
	if block_color == -1:
		var valid_grid_colors = [0, 1, 2, 4, 5, 6]
		block_color = valid_grid_colors[randi() % valid_grid_colors.size()]
	else:
		set_block_color(block_color)
	
	add_to_group("blocks")
	sync_to_physics = false
	
	if GameManager.ongoing and is_instance_valid(coin_anim):
		coin_anim.play("coin_subtraction")
	
	var press_node = get_tree().current_scene.find_child("Press", true, false)


func get_block_texture_path(idx: int, bright: bool = false) -> String:
	var launcher_theme = GameManager.get_current_launcher_theme()
	var folder = launcher_theme.block_folder
	var clamped_idx = clamp(idx, 0, COLOR_FILENAMES.size() - 1)
	var filename = BRIGHT_FILENAMES[clamped_idx] if bright else COLOR_FILENAMES[clamped_idx]
	
	var full_path = folder + filename
	if ResourceLoader.exists(full_path):
		return full_path
	return "res://core/assets/sprites/set_objects/" + filename

func set_block_color(val: int) -> void:
	block_color = val
	if is_node_ready() and val >= 0:
		var launcher_theme = GameManager.get_current_launcher_theme()
		if launcher_theme and launcher_theme.use_animated_blocks:
			_setup_animated_block_visuals(val)
		else:
			if block_sprite:
				block_sprite.show()
				if animated_block_node:
					animated_block_node.hide()
				var tex_path = get_block_texture_path(val)
				if ResourceLoader.exists(tex_path):
					block_sprite.texture = load(tex_path)
	if is_node_ready():
		_update_especial_block()

func _update_especial_block() -> void:
	var precisa: bool = block_color in [3, 7] and not is_being_destroyed  # 3 = branco, 7 = preto

	if precisa and not is_instance_valid(especial_instance):
		especial_instance = ESPECIAL_BLOCK.instantiate()
		add_child(especial_instance)
		especial_instance.position = Vector2.ZERO
		especial_instance.z_index = 1  # desenha por cima do sprite do bloco
	elif not precisa and is_instance_valid(especial_instance):
		especial_instance.queue_free()
		especial_instance = null

func _setup_animated_block_visuals(color_idx: int) -> void:
	if not animated_block_node:
		# Procura ou instancia o nó de animação interna do bloco se houver na cena
		animated_block_node = find_child("AnimatedBlockSprite", true, false)
		if not animated_block_node:
			# Se não existir fixo na cena, podemos instanciar o conjunto de animações ou criar um
			var anim_instance = BLOCK_ANIMATIONS_SCENE.instantiate()
			add_child(anim_instance)
			anim_instance.name = "AnimatedBlockSpriteContainer"
			anim_instance.position = Vector2.ZERO
			for child in anim_instance.get_children():
				child.hide()

	if block_sprite:
		block_sprite.hide()

	# Esconde todos os outros e exibe apenas o AnimatedSprite2D correspondente ao índice da cor (0 a 7)
	var container = find_child("AnimatedBlockSpriteContainer", true, false)
	if container:
		for child in container.get_children():
			if child is AnimatedSprite2D:
				child.hide()
		
		var color_str = str(color_idx)
		var target_sprite = container.find_child(color_str, true, false)
		if target_sprite and target_sprite is AnimatedSprite2D:
			target_sprite.show()
			animated_block_node = target_sprite
			if target_sprite.sprite_frames and target_sprite.sprite_frames.has_animation("6_block_flame"):
				target_sprite.play("6_block_flame")


func especific_fx() -> void:
	var active_launcher_id = GameManager.temporary_launcher if GameManager.temporary_launcher != "" else GameManager.equipped_launcher

	if is_instance_valid(fluid_fx) and (active_launcher_id == "marble"):
		fluid_fx.show()
	else:
		fluid_fx.hide()


func set_mystery(active: bool) -> void:
	is_mystery_active = active
	if is_instance_valid(mystery_label):
		if active:
			mystery_label.show()
			if is_instance_valid(block_anim) and block_anim.has_animation("mystery"):
				block_anim.play("mystery")
		else:
			mystery_label.hide()
			if is_instance_valid(block_anim) and block_anim.is_playing():
				block_anim.stop()

func update_theme_sounds() -> void:
	var launcher_theme = GameManager.get_current_launcher_theme()
	if launcher_theme:
		if launcher_theme.explode_sound:
			if block_explode_sound:
				block_explode_sound.stream = launcher_theme.explode_sound
			if block_explode_group_sound:
				block_explode_group_sound.stream = launcher_theme.explode_sound

func _physics_process(delta: float) -> void:
	if droped_block and not has_landed:
		var movement = Vector2.DOWN * fall_speed * delta
		var collision = move_and_collide(movement)
		
		if collision:
			var collider = collision.get_collider()
			if collider.name == "Floor" or (collider is AnimatableBody2D and collider.has_landed):
				has_landed = true
				affected_block = true

func play_impact_animation() -> void:
	if block_anim and block_anim.has_animation("affected"):
		block_anim.play("affected")

func set_affected_block(val: bool) -> void:
	if affected_block == val:
		return
	affected_block = val
	if affected_block:
		play_impact_animation()
		EventBus.camera_shake_requested.emit(40.0, 0.2)
		affected_block = false

func set_droped_block(val: bool) -> void:
	if droped_block == val:
		return
		
	droped_block = val
	
	if droped_block:
		spawn_position = global_position
		play_impact_animation()
		
		await get_tree().create_timer(0.3).timeout
		
		if block_sprite:
			block_sprite.position = Vector2.ZERO
		
		var main_scene = get_tree().current_scene
		if get_parent() != main_scene:
			reparent(main_scene, true)
		
		await get_tree().create_timer(0.5).timeout
		spawn_replacement_block()
		
		if block_timer:
			block_timer.start(5.0)

func spawn_replacement_block() -> void:
	var press_node = get_tree().current_scene.find_child("Press", true, false)
	
	if press_node and BLOCK_SCENE:
		var new_block = BLOCK_SCENE.instantiate()
		var container = press_node.find_child("Block", true, false)
		if not container:
			container = press_node
			
		container.add_child(new_block)
		new_block.global_position = spawn_position
		
		if press_node.has_method("add_collision_exception_with"):
			press_node.add_collision_exception_with(new_block)


func play_color_change_sound() -> void:
	if block_color_change_sound:
		await get_tree().create_timer(0.10).timeout
		block_color_change_sound.play()

func destroy_with_delay() -> void:
	if is_being_destroyed:
		return
	is_being_destroyed = true
	
	_update_especial_block()
	
	coin_anim.play("coin_addition")
	
	if fluid_fx:
		fluid_fx.hide()
	
	# Direciona para a conta provisória da partida
	GameManager.add_match_coins(10)
	
	if not play_block_animation():
		spawn_particles()
	
	if block_sprite:
		block_sprite.hide()
	if animated_block_node and animated_block_node is AnimatedSprite2D:
		animated_block_node.hide()
		
	if is_instance_valid(mystery_label):
		mystery_label.hide()
	
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	
	var launcher_theme = GameManager.get_current_launcher_theme()
	if block_explode_sound:
		if launcher_theme and launcher_theme.explode_sound:
			block_explode_sound.stream = launcher_theme.explode_sound
		else:
			block_explode_sound.stream = null

	if block_explode_sound and block_explode_sound.stream:
		await get_tree().create_timer(0.10).timeout
		block_explode_sound.play()
		
		play_impact_animation()
		
		var destroyed_position = global_position
		contaminate_neighbors()
		
		await get_tree().create_timer(block_explode_sound.stream.get_length()).timeout
		trigger_column_rise(destroyed_position)
		queue_free()
		return

	play_impact_animation()
	
	var destroyed_position = global_position
	contaminate_neighbors()
	
	await get_tree().create_timer(0.5).timeout
		
	trigger_column_rise(destroyed_position)
	queue_free()

func play_block_animation() -> bool:
	var launcher_theme = GameManager.get_current_launcher_theme()
	if not launcher_theme or block_color < 0:
		return false

	# Tratamento específico para o tema de bombeiro com AnimatedSprite2D e a animação "6_flame"
	if launcher_theme.use_animated_blocks:
		if not BLOCK_ANIMATIONS_SCENE:
			return false
			
		var anim_container = BLOCK_ANIMATIONS_SCENE.instantiate()
		get_tree().current_scene.add_child(anim_container)
		anim_container.global_position = global_position
		
		for child in anim_container.get_children():
			if child is AnimatedSprite2D:
				child.hide()
				
		var color_str = str(block_color)
		var target_sprite = anim_container.find_child(color_str, true, false)
		
		if not target_sprite or not target_sprite is AnimatedSprite2D:
			anim_container.queue_free()
			return false
			
		target_sprite.show()
		
		if target_sprite.sprite_frames and target_sprite.sprite_frames.has_animation("6_flame"):
			target_sprite.play("6_flame")
			target_sprite.animation_finished.connect(func(): anim_container.queue_free())
			return true
		else:
			anim_container.queue_free()
			return false

	# Comportamento padrão para os demais temas
	if launcher_theme.block_animation_name == "":
		return false
		
	if not BLOCK_ANIMATIONS_SCENE:
		return false
		
	var anim_container = BLOCK_ANIMATIONS_SCENE.instantiate()
	get_tree().current_scene.add_child(anim_container)
	anim_container.global_position = global_position
	
	for child in anim_container.get_children():
		if child is AnimatedSprite2D:
			child.hide()
			
	var color_str = str(block_color)
	var target_sprite = anim_container.find_child(color_str, true, false)
	
	if not target_sprite or not target_sprite is AnimatedSprite2D:
		anim_container.queue_free()
		return false
		
	target_sprite.show()
	
	var anim_name = launcher_theme.block_animation_name
	if target_sprite.sprite_frames and target_sprite.sprite_frames.has_animation(anim_name):
		target_sprite.play(anim_name)
		target_sprite.animation_finished.connect(func(): anim_container.queue_free())
		return true
	else:
		anim_container.queue_free()
		return false

func spawn_particles() -> void:
	var launcher_theme = GameManager.get_current_launcher_theme()
	if not launcher_theme or not launcher_theme.block_particles:
		return
		
	if not PARTICLES_SCENE or block_color < 0:
		return
		
	var particle_instance = PARTICLES_SCENE.instantiate()
	get_tree().current_scene.add_child(particle_instance)
	particle_instance.global_position = global_position
	
	if particle_instance.has_method("setup"):
		particle_instance.setup(get_block_texture_path(block_color))

func contaminate_neighbors() -> void:
	var space_state = get_world_2d().direct_space_state
	var check_offsets = [
		Vector2.UP * GRID_SIZE,
		Vector2.DOWN * GRID_SIZE,
		Vector2.LEFT * GRID_SIZE,
		Vector2.RIGHT * GRID_SIZE
	]
	
	var group_sound_played: bool = false
	
	for offset in check_offsets:
		var query = PhysicsPointQueryParameters2D.new()
		query.position = global_position + offset
		query.collide_with_bodies = true
		
		var results = space_state.intersect_point(query)
		for result in results:
			var collider = result.collider
			if collider != self and "block_color" in collider:
				if collider.block_color == self.block_color and not collider.get("is_being_destroyed"):
					if block_explode_group_sound and not group_sound_played:
						block_explode_group_sound.play()
						group_sound_played = true
						
					get_tree().create_timer(0.1).timeout.connect(collider.destroy_with_delay)

func trigger_column_rise(from_position: Vector2) -> void:
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = from_position + Vector2.DOWN * GRID_SIZE
	query.collide_with_bodies = true
	
	var results = space_state.intersect_point(query)
	for result in results:
		var collider = result.collider
		if collider is AnimatableBody2D and "block_color" in collider and not collider.get("is_being_destroyed"):
			if collider.has_method("apply_upward_gravity"):
				collider.apply_upward_gravity()

func apply_upward_gravity() -> void:
	while is_moving:
		await get_tree().physics_frame
	if is_being_destroyed or droped_block:
		return

	var space_state = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = global_position + Vector2.UP * GRID_SIZE
	query.collide_with_bodies = true
	
	var results = space_state.intersect_point(query)
	var space_above_free = true
	
	for result in results:
		var collider = result.collider
		if collider != self and not collider.get("is_being_destroyed"):
			space_above_free = false
			break
			
	if space_above_free:
		is_moving = true
		var tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.tween_property(self, "position:y", position.y - GRID_SIZE, 0.12)
		await tween.finished
		is_moving = false
		var nova_posicao = global_position
		
		if block_move_down_sound:
			await get_tree().create_timer(0.10).timeout
			block_move_down_sound.play()
		
		trigger_column_rise(nova_posicao + Vector2.DOWN * GRID_SIZE)
		apply_upward_gravity()
	else:
		check_top_match()
		check_line_matches()

func check_top_match() -> void:
	if is_being_destroyed:
		return
		
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = global_position + Vector2.UP * GRID_SIZE
	query.collide_with_bodies = true
	
	var results = space_state.intersect_point(query)
	for result in results:
		var collider = result.collider
		if collider != self and "block_color" in collider and not collider.get("is_being_destroyed"):
			if collider.block_color == self.block_color:
				destroy_with_delay()
				if collider.has_method("destroy_with_delay"):
					collider.destroy_with_delay()
				break

func check_line_matches() -> void:
	if is_being_destroyed or block_color < 0:
		return

	var space_state = get_world_2d().direct_space_state
	var blocks_to_destroy = []

	# 1. CHECAGEM HORIZONTAL
	var horizontal_group = [self]
	
	var current_pos = global_position + (Vector2.LEFT * GRID_SIZE)
	while true:
		var found = _get_matching_block_at(current_pos, space_state)
		if found and not found in horizontal_group:
			horizontal_group.append(found)
			current_pos += (Vector2.LEFT * GRID_SIZE)
		else:
			break
			
	current_pos = global_position + (Vector2.RIGHT * GRID_SIZE)
	while true:
		var found = _get_matching_block_at(current_pos, space_state)
		if found and not found in horizontal_group:
			horizontal_group.append(found)
			current_pos += (Vector2.RIGHT * GRID_SIZE)
		else:
			break

	if horizontal_group.size() >= 3:
		for b in horizontal_group:
			if not b in blocks_to_destroy:
				blocks_to_destroy.append(b)

	# 2. CHECAGEM VERTICAL
	var vertical_group = [self]
	
	current_pos = global_position + (Vector2.UP * GRID_SIZE)
	while true:
		var found = _get_matching_block_at(current_pos, space_state)
		if found and not found in vertical_group:
			vertical_group.append(found)
			current_pos += (Vector2.UP * GRID_SIZE)
		else:
			break
			
	current_pos = global_position + (Vector2.DOWN * GRID_SIZE)
	while true:
		var found = _get_matching_block_at(current_pos, space_state)
		if found and not found in vertical_group:
			vertical_group.append(found)
			current_pos += (Vector2.DOWN * GRID_SIZE)
		else:
			break

	if vertical_group.size() >= 3:
		for b in vertical_group:
			if not b in blocks_to_destroy:
				blocks_to_destroy.append(b)

	if blocks_to_destroy.size() >= 3:
		for b in blocks_to_destroy:
			if is_instance_valid(b) and b.has_method("destroy_with_delay"):
				b.destroy_with_delay()

func _get_matching_block_at(target_pos: Vector2, space_state: PhysicsDirectSpaceState2D) -> Node2D:
	var query = PhysicsPointQueryParameters2D.new()
	query.position = target_pos
	query.collide_with_bodies = true
	var results = space_state.intersect_point(query)
	
	for result in results:
		var collider = result.collider
		if collider != self and "block_color" in collider and not collider.get("is_being_destroyed"):
			if collider.block_color == self.block_color:
				return collider
	return null

func shift_down() -> void:
	while is_moving:
		await get_tree().physics_frame
	if is_being_destroyed or droped_block:
		return
	is_moving = true

	GameManager.remove_match_coins(10)

	if block_move_down_sound:
		await get_tree().create_timer(0.10).timeout
		block_move_down_sound.play()

	play_impact_animation()
	coin_anim.play("coin_subtraction")

	var tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", position.y + GRID_SIZE, 0.15)
	await tween.finished
	is_moving = false

	await get_tree().create_timer(0.05).timeout
	check_line_matches()
	notify_neighbors_to_check()

func notify_neighbors_to_check() -> void:
	if is_being_destroyed:
		return
	var space_state = get_world_2d().direct_space_state
	var offsets = [
		Vector2.LEFT * GRID_SIZE,
		Vector2.RIGHT * GRID_SIZE,
		Vector2.UP * GRID_SIZE,
		Vector2.DOWN * GRID_SIZE
	]
	for offset in offsets:
		var query = PhysicsPointQueryParameters2D.new()
		query.position = global_position + offset
		query.collide_with_bodies = true
		var results = space_state.intersect_point(query)
		for result in results:
			var collider = result.collider
			if collider != self and collider.has_method("check_line_matches") and not collider.get("is_being_destroyed"):
				collider.check_line_matches()

func _on_block_timer_timeout() -> void:
	queue_free()

func fade_to_color(new_color_index: int) -> void:
	block_color = new_color_index
	if animated_block_node and animated_block_node is AnimatedSprite2D:
		_setup_animated_block_visuals(new_color_index)
	elif block_sprite:
		var tex_path = get_block_texture_path(new_color_index)
		if ResourceLoader.exists(tex_path):
			block_sprite.texture = load(tex_path)
	
	check_line_matches()
