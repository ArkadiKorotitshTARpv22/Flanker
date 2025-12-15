extends CharacterBody2D

@export var move_speed: float = 280.0
@export var rotation_smooth: float = 10.0
@export var camera_follow_smooth: float = 10.0
@export var camera_mouse_influence: float = 0.4
@export var max_camera_offset: float = 180.0
@export var color_change_time := 0.25
@export var attack_cooldown := 0.25
@export var grenade_throw_speed := 600.0

@export var color_change_sound: AudioStream
@export var grenade_throw_sound: AudioStream
@export var death_sound: AudioStream
@export var knife_swing_sound: AudioStream
@export var walk_sound: AudioStream

var cam: Camera2D
var color_change_timer := 0.0
var color_target: Color = Color.WHITE
var current_color: Color = Color.WHITE
var attack_timer := 0.0
var is_hidden := false
var touching_wall_color: Color = Color.BLACK
var touching_splatter_colors: Array[Color] = []
var is_dead := false
var game_ui: CanvasLayer = null
var current_color_index := 0
var enemy_nearby := false
var being_chased := false
var was_chased := false

@onready var body := $Body
@onready var knife_pivot := $KnifePivot
@onready var knife_sprite := $KnifePivot/KnifeSprite
@onready var attack_area := $KnifePivot/AttackArea
@onready var anim := $AnimationPlayer
@onready var wall_detector := $WallDetector
@onready var splatter_detector := $SplatterDetector
@onready var audio_player := AudioStreamPlayer2D.new()
@onready var walk_audio := AudioStreamPlayer2D.new()

func _ready():
	cam = $Camera2D
	
	collision_layer = 2
	collision_mask = 1
	
	add_child(audio_player)
	add_child(walk_audio)
	walk_audio.stream = walk_sound
	walk_audio.volume_db = -10
	
	await get_tree().process_frame
	game_ui = GameManager.game_ui_ref
	
	if game_ui:
		current_color = game_ui.get_selected_color()
		body.modulate = current_color
		knife_sprite.modulate = current_color
	
	wall_detector.body_entered.connect(_on_wall_touch_enter)
	wall_detector.body_exited.connect(_on_wall_touch_exit)
	splatter_detector.area_entered.connect(_on_splatter_touch_enter)
	splatter_detector.area_exited.connect(_on_splatter_touch_exit)
	
	GameManager.player_ref = self

func _physics_process(delta):
	if is_dead:
		return
	
	handle_movement()
	handle_rotation(delta)
	
	# Update walking sound
	if velocity.length() > 10:
		if not walk_audio.playing:
			walk_audio.play()
	else:
		walk_audio.stop()
	
	move_and_slide()
	handle_camera_hotline_miami(delta)
	handle_color_change(delta)
	handle_attack(delta)
	handle_grenade()
	update_hiding_visual()
	update_detection_ui()
	
	if GameManager.level_complete and game_ui:
		show_win_screen()

func handle_movement():
	velocity = Vector2.ZERO
	if Input.is_key_pressed(KEY_W): velocity.y -= 1
	if Input.is_key_pressed(KEY_S): velocity.y += 1
	if Input.is_key_pressed(KEY_A): velocity.x -= 1
	if Input.is_key_pressed(KEY_D): velocity.x += 1
	
	if velocity != Vector2.ZERO:
		velocity = velocity.normalized() * move_speed

func handle_rotation(delta):
	var target_angle = (get_global_mouse_position() - global_position).angle()
	rotation = lerp_angle(rotation, target_angle, rotation_smooth * delta)

func handle_camera_hotline_miami(delta):
	var viewport := get_viewport()
	var screen_center = viewport.get_visible_rect().size * 0.5
	var mouse_pos = viewport.get_mouse_position()
	var mouse_delta = mouse_pos - screen_center
	var offset = mouse_delta * camera_mouse_influence
	
	if offset.length() > max_camera_offset:
		offset = offset.normalized() * max_camera_offset
	
	var desired = global_position + offset
	cam.global_position = cam.global_position.lerp(desired, camera_follow_smooth * delta)

func handle_color_change(delta):
	if game_ui:
		if Input.is_key_pressed(KEY_1):
			change_to_color(0)
		elif Input.is_key_pressed(KEY_2):
			change_to_color(1)
		elif Input.is_key_pressed(KEY_3):
			change_to_color(2)
		elif Input.is_key_pressed(KEY_4):
			change_to_color(3)
	
	if color_change_timer > 0:
		color_change_timer -= delta
		var t = 1.0 - (color_change_timer / color_change_time)
		current_color = current_color.lerp(color_target, t)
		body.modulate = current_color
		knife_sprite.modulate = current_color

func change_to_color(index: int):
	if current_color_index == index or not game_ui:
		return
	
	current_color_index = index
	game_ui.select_color(index)
	color_target = game_ui.get_selected_color()
	color_change_timer = color_change_time
	play_sound(color_change_sound)

func handle_attack(delta):
	if attack_timer > 0:
		attack_timer -= delta
	
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if attack_timer <= 0:
			anim.play("knife_swing")
			play_sound(knife_swing_sound)
			attack_timer = attack_cooldown

func handle_grenade():
	if Input.is_key_pressed(KEY_G) and game_ui:
		if game_ui.has_grenade_available():
			throw_grenade()
			game_ui.use_grenade()
			play_sound(grenade_throw_sound)

func throw_grenade():
	var grenade_scene = preload("res://Grenade.tscn")
	var grenade = grenade_scene.instantiate()
	grenade.player_color = current_color
	get_tree().current_scene.add_child(grenade)
	grenade.global_position = global_position
	var throw_direction = (get_global_mouse_position() - global_position).normalized()
	grenade.linear_velocity = throw_direction * grenade_throw_speed

func set_enemy_nearby(nearby: bool):
	enemy_nearby = nearby

func set_being_chased(chased: bool):
	being_chased = chased

func update_detection_ui():
	if not game_ui:
		return
	
	var all_enemies = get_tree().get_nodes_in_group("enemies")
	enemy_nearby = false
	being_chased = false
	
	for enemy in all_enemies:
		if not is_instance_valid(enemy):
			continue
		
		var distance = global_position.distance_to(enemy.global_position)
		if distance < enemy.detection_range:
			enemy_nearby = true
		
		if enemy.chasing:
			being_chased = true
	
	var detection_level := 0
	
	if being_chased:
		detection_level = 3
	elif not is_hidden and enemy_nearby:
		detection_level = 2
	elif is_hidden and enemy_nearby:
		detection_level = 1
	else:
		detection_level = 0
	
	game_ui.update_detection(detection_level)

func take_damage():
	if is_dead:
		return
	die()

func die():
	is_dead = true
	GameManager.player_died()
	
	play_sound(death_sound)
	
	if game_ui:
		game_ui.update_health(false)
	
	body.visible = false
	knife_sprite.visible = false
	set_physics_process(false)
	walk_audio.stop()
	
	var parent = get_tree().current_scene
	spawn_death_splatter(parent)
	
	await get_tree().create_timer(0.5).timeout
	show_lose_screen()

func spawn_death_splatter(parent: Node):
	for i in 12:
		var dot := Sprite2D.new()
		dot.texture = preload("res://paint_blob.png")
		dot.modulate = current_color
		dot.global_position = global_position + Vector2(
			randf_range(-80, 80),
			randf_range(-80, 80)
		)
		dot.scale = Vector2.ZERO
		dot.rotation = randf_range(0, TAU)
		dot.z_index = 0
		
		var area := Area2D.new()
		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = randf_range(15, 30)
		collision.shape = shape
		area.add_child(collision)
		area.set_meta("splatter_color", current_color)
		
		dot.add_child(area)
		parent.add_child(dot)
		
		var final_scale = Vector2.ONE * randf_range(0.7, 1.3)
		var tween = create_tween()
		tween.tween_property(dot, "scale", final_scale, randf_range(0.2, 0.4)).set_ease(Tween.EASE_OUT)

func show_win_screen():
	if game_ui and game_ui.has_method("show_win_screen"):
		set_physics_process(false)
		walk_audio.stop()
		game_ui.show_win_screen()

func show_lose_screen():
	if game_ui and game_ui.has_method("show_lose_screen"):
		game_ui.show_lose_screen()

func _on_wall_touch_enter(wall_body):
	if wall_body is StaticBody2D and "wall_color" in wall_body:
		touching_wall_color = wall_body.wall_color

func _on_wall_touch_exit(wall_body):
	if wall_body is StaticBody2D and "wall_color" in wall_body:
		touching_wall_color = Color.BLACK

func _on_splatter_touch_enter(area):
	if area.has_meta("splatter_color"):
		var splatter_color = area.get_meta("splatter_color")
		if splatter_color not in touching_splatter_colors:
			touching_splatter_colors.append(splatter_color)

func _on_splatter_touch_exit(area):
	if area.has_meta("splatter_color"):
		var splatter_color = area.get_meta("splatter_color")
		touching_splatter_colors.erase(splatter_color)

func update_hiding_visual():
	var touching_wall = touching_wall_color != Color.BLACK
	var colors_match = false
	
	if touching_wall:
		colors_match = abs(current_color.r - touching_wall_color.r) < 0.1 and \
					   abs(current_color.g - touching_wall_color.g) < 0.1 and \
					   abs(current_color.b - touching_wall_color.b) < 0.1
		
		for splatter_color in touching_splatter_colors:
			var splatter_matches = abs(splatter_color.r - touching_wall_color.r) < 0.1 and \
								   abs(splatter_color.g - touching_wall_color.g) < 0.1 and \
								   abs(splatter_color.b - touching_wall_color.b) < 0.1
			if not splatter_matches:
				colors_match = false
				break
	
	var not_changing = color_change_timer <= 0
	is_hidden = touching_wall and colors_match and not_changing
	
	var target_alpha = 0.3 if is_hidden else 1.0
	body.modulate.a = lerp(body.modulate.a, target_alpha, 0.15)
	knife_sprite.modulate.a = body.modulate.a

func play_sound(sound: AudioStream):
	if sound and audio_player:
		audio_player.stream = sound
		audio_player.play()
