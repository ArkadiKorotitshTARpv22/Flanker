# Grenade.gd
extends RigidBody2D

@export var explosion_delay := 1.5
@export var explosion_radius := 250.0
@export var distraction_duration := 6.0
@export var bounce_damping := 0.65

var player_color := Color.RED
var timer := 0.0
var sprite: Sprite2D

func _ready():
	sprite = Sprite2D.new()
	sprite.texture = preload("res://paint_blob.png")
	sprite.modulate = player_color
	sprite.scale = Vector2.ONE * 0.4
	add_child(sprite)
	
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 10
	collision.shape = shape
	add_child(collision)
	
	gravity_scale = 0.0
	linear_damp = 2.0
	angular_damp = 5.0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.65
	
	collision_layer = 0
	collision_mask = 1
	
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	
	flash_warning()

func _physics_process(delta):
	timer += delta
	if timer >= explosion_delay:
		explode()

func _on_body_entered(_body):
	linear_velocity *= bounce_damping
	var bounce_variation = Vector2(randf_range(-30, 30), randf_range(-30, 30))
	linear_velocity += bounce_variation

func flash_warning():
	var tween = create_tween().set_loops()
	tween.tween_property(sprite, "modulate:a", 0.3, 0.3)
	tween.tween_property(sprite, "modulate:a", 1.0, 0.3)

func explode():
	var explosion_pos = global_position
	var parent = get_tree().current_scene
	
	for i in range(15):
		var dot := Sprite2D.new()
		dot.texture = preload("res://paint_blob.png")
		dot.modulate = player_color
		
		var angle = (i / 15.0) * TAU
		var distance = randf_range(40, 90)
		var offset = Vector2(cos(angle), sin(angle)) * distance
		offset += Vector2(randf_range(-20, 20), randf_range(-20, 20))
		
		dot.global_position = explosion_pos + offset
		dot.scale = Vector2.ZERO
		dot.rotation = randf_range(0, TAU)
		dot.z_index = -1  # Below player
		
		var area := Area2D.new()
		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = randf_range(15, 25)
		collision.shape = shape
		area.add_child(collision)
		area.set_meta("splatter_color", player_color)
		
		dot.add_child(area)
		parent.add_child(dot)
		
		var final_scale = Vector2.ONE * randf_range(0.7, 1.4)
		var tween = create_tween()
		tween.tween_property(dot, "scale", final_scale, randf_range(0.15, 0.35)).set_ease(Tween.EASE_OUT)
	
	distract_enemies(explosion_pos)
	
	create_explosion_flash(parent, explosion_pos)
	
	queue_free()

func create_explosion_flash(parent: Node, pos: Vector2):
	var flash := Sprite2D.new()
	flash.texture = preload("res://paint_blob.png")
	flash.modulate = player_color
	flash.global_position = pos
	flash.scale = Vector2.ONE * 0.5
	flash.z_index = 10
	parent.add_child(flash)
	
	var tween = create_tween()
	tween.tween_property(flash, "scale", Vector2.ONE * 3.0, 0.3).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(flash, "modulate:a", 0.0, 0.3)
	tween.tween_callback(flash.queue_free)

func distract_enemies(explosion_pos: Vector2):
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy.has_method("get_distracted"):
			continue
			
		var distance = enemy.global_position.distance_to(explosion_pos)
		if distance < explosion_radius:
			var distraction_strength = 1.0 - (distance / explosion_radius)
			var distraction_time = distraction_duration * (0.5 + distraction_strength * 0.5)
			enemy.get_distracted(explosion_pos, distraction_time)
