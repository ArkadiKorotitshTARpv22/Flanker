# Enemy.gd
extends CharacterBody2D

@export var patrol_speed := 100.0
@export var chase_speed := 180.0
@export var lose_sight_time := 3.0
@export var calm_sprite: Texture2D
@export var chase_sprite: Texture2D
@export var dead_sprite: Texture2D
@export_enum("melee", "ranged") var attack_type: String = "melee"
@export var patrol_points: Array[Vector2] = []
@export var shoot_cooldown := 1.5
@export var shoot_accuracy := 0.85
@export var max_shot_spread := 0.3
@export var detection_range := 300.0
@export var rotation_speed := 5.0
@export var investigation_range := 400.0
@export var vision_range := 600.0
@export var vision_angle := 90.0  # Degrees

# Audio
@export var shoot_sound: AudioStream
@export var death_sound: AudioStream
@export var walk_sound: AudioStream
@export var alert_sound: AudioStream

var player: CharacterBody2D = null
var chasing := false
var last_known_pos := Vector2.ZERO
var lose_timer := 0.0
var current_patrol_index := 0
var strafe_direction := 1.0
var strafe_timer := 0.0
var shoot_timer := 0.0
var distracted := false
var distraction_timer := 0.0
var distraction_point := Vector2.ZERO
var target_rotation := 0.0
var keep_shooting_timer := 0.0  # Keep shooting at last position
var last_shot_direction := Vector2.RIGHT

@onready var vision := $VisionCone
@onready var sprite := $Sprite2D
@onready var hurtbox := $HurtBox
@onready var audio_player := AudioStreamPlayer2D.new()
@onready var walk_audio := AudioStreamPlayer2D.new()

func _ready():
	add_child(audio_player)
	add_child(walk_audio)
	walk_audio.stream = walk_sound
	walk_audio.volume_db = -10
	
	sprite.texture = calm_sprite
	
	if patrol_points.size() == 0:
		patrol_points = [global_position + Vector2(200, 0), global_position + Vector2(0, 200)]
	
	target_rotation = rotation
	
	GameManager.register_enemy()
	add_to_group("enemies")
	
	if hurtbox:
		hurtbox.area_entered.connect(_on_hurt)

func _physics_process(delta):
	# Smooth rotation
	rotation = lerp_angle(rotation, target_rotation, rotation_speed * delta)
	
	# Update walking sound
	if velocity.length() > 10:
		if not walk_audio.playing:
			walk_audio.play()
	else:
		walk_audio.stop()
	
	# Check for player visibility every frame
	check_player_visibility()
	
	if distracted:
		investigate_distraction(delta)
	elif chasing:
		chase_player(delta)
	else:
		patrol(delta)
	
	# Handle shooting for ranged enemies
	if attack_type == "ranged" and chasing:
		shoot_timer -= delta
		
		# Keep shooting timer - continues shooting even when player hides
		if keep_shooting_timer > 0:
			keep_shooting_timer -= delta
			
			if shoot_timer <= 0:
				shoot_in_direction(last_shot_direction)
				shoot_timer = shoot_cooldown
		elif player != null and can_see_player():
			if shoot_timer <= 0:
				shoot_at_player()
				shoot_timer = shoot_cooldown
	
	update_player_detection()

func check_player_visibility():
	var player_ref = GameManager.player_ref
	if not player_ref or not is_instance_valid(player_ref):
		return
	
	# Check if player is hidden (alpha < 0.5)
	if player_ref.body.modulate.a <= 0.5:
		if chasing and keep_shooting_timer <= 0:
			# Player just hid, keep shooting for a bit
			keep_shooting_timer = 2.0  # Keep shooting for 2 seconds
			last_shot_direction = (last_known_pos - global_position).normalized()
		
		if chasing:
			lose_timer -= get_physics_process_delta_time()
			if lose_timer <= 0:
				chasing = false
				player = null
				sprite.texture = calm_sprite
				keep_shooting_timer = 0.0
		return
	
	# Get global positions
	var enemy_global_pos = global_position
	var player_global_pos = player_ref.global_position
	var to_player = player_global_pos - enemy_global_pos
	var distance = to_player.length()
	
	# Check if in vision range
	if distance > vision_range:
		return
	
	# Check angle (vision cone) using GLOBAL rotation
	var angle_to_player = to_player.angle()
	var angle_diff = abs(wrapf(angle_to_player - global_rotation, -PI, PI))
	var vision_cone_angle = deg_to_rad(vision_angle / 2.0)
	
	if angle_diff > vision_cone_angle:
		return
	
	# Check if walls block vision
	if not can_see_through_walls(player_global_pos):
		return
	
	# Can see player! Start or continue chase
	if not chasing:
		player = player_ref
		chasing = true
		distracted = false
		sprite.texture = chase_sprite
		lose_timer = lose_sight_time
		keep_shooting_timer = 0.0
		play_sound(alert_sound)
	else:
		lose_timer = lose_sight_time
		keep_shooting_timer = 0.0
		last_known_pos = player_global_pos

func update_player_detection():
	var player_ref = GameManager.player_ref
	if player_ref == null or not is_instance_valid(player_ref):
		return
	
	var distance_to_player = global_position.distance_to(player_ref.global_position)
	
	if chasing:
		player_ref.set_being_chased(true)
	elif distance_to_player < detection_range:
		player_ref.set_enemy_nearby(true)

func can_see_through_walls(target_pos: Vector2) -> bool:
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(global_position, target_pos)
	query.exclude = [self]
	query.collision_mask = 1
	
	var result = space_state.intersect_ray(query)
	return result.is_empty()

func can_see_player() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	
	if player.body.modulate.a <= 0.5:
		return false
	
	return can_see_through_walls(player.global_position)

func shoot_at_player():
	if player == null or not is_instance_valid(player):
		return
	
	var to_player = (player.global_position - global_position).normalized()
	last_shot_direction = to_player
	shoot_in_direction(to_player)

func shoot_in_direction(direction: Vector2):
	play_sound(shoot_sound)
	
	var spread = (1.0 - shoot_accuracy) * max_shot_spread
	var angle_offset = randf_range(-spread, spread)
	var shot_direction = direction.rotated(angle_offset)
	
	# Raycast to check hit
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + shot_direction * 2000
	)
	query.exclude = [self]
	query.collision_mask = 0b11
	
	var result = space_state.intersect_ray(query)
	if result:
		var hit_object = result.collider
		if hit_object and hit_object.has_method("take_damage"):
			hit_object.take_damage()
	
	create_bullet_tracer(shot_direction, result.position if result else global_position + shot_direction * 1000)

func create_bullet_tracer(_direction: Vector2, end_pos: Vector2):
	var tracer = Line2D.new()
	tracer.add_point(global_position)
	tracer.add_point(end_pos)
	tracer.width = 2
	tracer.default_color = Color.YELLOW
	tracer.z_index = 10
	get_tree().current_scene.add_child(tracer)
	
	var tween = create_tween()
	tween.tween_property(tracer, "modulate:a", 0.0, 0.15)
	tween.tween_callback(tracer.queue_free)

func chase_player(delta):
	strafe_timer -= delta
	if strafe_timer <= 0:
		strafe_direction *= -1
		strafe_timer = randf_range(0.8, 1.5)
	
	if player != null and is_instance_valid(player) and player.body.modulate.a > 0.5:
		var target = player.global_position
		var to_player = target - global_position
		var distance = to_player.length()
		
		target_rotation = to_player.angle()
		
		if attack_type == "melee":
			var desired_distance = 80.0
			if distance > desired_distance:
				var forward = to_player.normalized()
				var strafe = Vector2(-forward.y, forward.x) * strafe_direction * 0.6
				velocity = (forward * 0.8 + strafe * 0.2) * chase_speed
			else:
				var strafe = Vector2(-to_player.y, to_player.x).normalized() * strafe_direction
				velocity = strafe * chase_speed * 0.7
		else:
			var desired_distance = 250.0
			if distance > desired_distance + 50:
				velocity = to_player.normalized() * chase_speed * 0.6
			elif distance < desired_distance - 50:
				velocity = -to_player.normalized() * chase_speed * 0.5
			else:
				var strafe = Vector2(-to_player.y, to_player.x).normalized() * strafe_direction
				velocity = strafe * chase_speed * 0.4
		
		move_and_slide()
		last_known_pos = target
	else:
		var to_last = last_known_pos - global_position
		if to_last.length() > 20:
			velocity = to_last.normalized() * chase_speed
			move_and_slide()
			target_rotation = to_last.angle()
		
		lose_timer -= delta
		if lose_timer <= 0:
			chasing = false
			player = null
			sprite.texture = calm_sprite
			keep_shooting_timer = 0.0

func patrol(_delta):
	if patrol_points.size() == 0:
		return
	
	var target = patrol_points[current_patrol_index]
	var to_target = target - global_position
	
	if to_target.length() < 20:
		current_patrol_index = (current_patrol_index + 1) % patrol_points.size()
		target = patrol_points[current_patrol_index]
		to_target = target - global_position
	
	target_rotation = to_target.angle()
	velocity = to_target.normalized() * patrol_speed
	move_and_slide()

func get_distracted(distraction_pos: Vector2, duration: float = 5.0):
	distracted = true
	distraction_point = distraction_pos
	distraction_timer = duration
	chasing = false
	player = null
	sprite.texture = chase_sprite
	keep_shooting_timer = 0.0
	play_sound(alert_sound)

func investigate_distraction(delta):
	distraction_timer -= delta
	
	if distraction_timer <= 0:
		distracted = false
		sprite.texture = calm_sprite
		return
	
	var to_distraction = distraction_point - global_position
	if to_distraction.length() > 30:
		target_rotation = to_distraction.angle()
		velocity = to_distraction.normalized() * chase_speed * 0.7
		move_and_slide()

func investigate_death(death_pos: Vector2):
	if not chasing:
		get_distracted(death_pos, 8.0)

func _on_hurt(area):
	if area.name == "AttackArea":
		die()

func die():
	sprite.visible = false
	vision.monitoring = false
	vision.monitorable = false
	hurtbox.monitoring = false
	hurtbox.monitorable = false
	set_physics_process(false)
	walk_audio.stop()
	
	play_sound(death_sound)
	
	var death_pos = global_position
	var parent = get_tree().current_scene
	var death_velocity = velocity * 0.3
	
	notify_nearby_enemies_of_death(death_pos)
	call_deferred("spawn_death_effects", parent, death_velocity)
	
	GameManager.enemy_killed()
	
	await get_tree().create_timer(0.1).timeout
	queue_free()

func notify_nearby_enemies_of_death(death_pos: Vector2):
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if enemy != self and is_instance_valid(enemy):
			var distance = enemy.global_position.distance_to(death_pos)
			if distance < investigation_range and enemy.has_method("investigate_death"):
				enemy.investigate_death(death_pos)

func spawn_death_effects(parent: Node, death_velocity: Vector2):
	spawn_splatter(parent)
	spawn_body(parent, death_velocity)

func spawn_splatter(parent: Node):
	for i in 8:
		var dot := Sprite2D.new()
		dot.texture = preload("res://paint_blob.png")
		dot.modulate = Color("800000")
		dot.global_position = global_position + Vector2(
			randf_range(-60, 60),
			randf_range(-60, 60)
		)
		dot.scale = Vector2.ZERO
		dot.rotation = randf_range(0, TAU)
		dot.z_index = 0
		
		var area := Area2D.new()
		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = randf_range(15, 25)
		collision.shape = shape
		area.add_child(collision)
		area.set_meta("splatter_color", Color("800000"))
		
		dot.add_child(area)
		parent.add_child(dot)
		
		var final_scale = Vector2.ONE * randf_range(0.6, 0.9)
		var tween = create_tween()
		tween.tween_property(dot, "scale", final_scale, randf_range(0.2, 0.4)).set_ease(Tween.EASE_OUT)

func spawn_body(parent: Node, slide_velocity: Vector2):
	var body_sprite := Sprite2D.new()
	body_sprite.texture = dead_sprite if dead_sprite else sprite.texture
	body_sprite.global_position = global_position
	body_sprite.rotation = rotation
	body_sprite.scale = Vector2.ONE * 0.4
	body_sprite.z_index = 0
	parent.add_child(body_sprite)
	
	var slide_distance = slide_velocity.normalized() * randf_range(30, 60)
	var tween = create_tween()
	tween.tween_property(body_sprite, "global_position", global_position + slide_distance, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func play_sound(sound: AudioStream):
	if sound and audio_player:
		audio_player.stream = sound
		audio_player.play()
