extends CanvasLayer

@export var color_slot_normal: Texture2D
@export var color_slot_selected: Texture2D
@export var grenade_icon: Texture2D
@export var detection_undetectable: Texture2D
@export var detection_enemy_nearby: Texture2D
@export var detection_visible: Texture2D
@export var detection_chase: Texture2D
@export var health_alive: Texture2D
@export var health_dead: Texture2D
@export var win_screen_image: Texture2D
@export var lose_screen_image: Texture2D

# Audio
@export var ui_select_sound: AudioStream
@export var ui_confirm_sound: AudioStream

@onready var color_slot_1 := $HUD/ColorSlot1
@onready var color_slot_2 := $HUD/ColorSlot2
@onready var color_slot_3 := $HUD/ColorSlot3
@onready var color_slot_4 := $HUD/ColorSlot4
@onready var color_icon_1 := $HUD/ColorSlot1/ColorIcon
@onready var color_icon_2 := $HUD/ColorSlot2/ColorIcon
@onready var color_icon_3 := $HUD/ColorSlot3/ColorIcon
@onready var color_icon_4 := $HUD/ColorSlot4/ColorIcon
@onready var item_icon := $HUD/ItemIcon
@onready var detection_indicator := $HUD/DetectionIndicator
@onready var health_indicator := $HUD/HealthIndicator
@onready var pause_menu := $PauseMenu
@onready var resume_button := $PauseMenu/Panel/ResumeButton
@onready var volume_slider := $PauseMenu/Panel/VolumeSlider
@onready var main_menu_button := $PauseMenu/Panel/MainMenuButton
@onready var win_screen := $WinScreen
@onready var lose_screen := $LoseScreen
@onready var audio_player := AudioStreamPlayer.new()

var color_slots := []
var color_icons := []
var current_color_index := 0
var is_paused := false
var has_grenade := true
var level_colors := []

func _ready():
	add_child(audio_player)
	
	# Start game music
	MusicManager.play_game_music()
	
	color_slots = [color_slot_1, color_slot_2, color_slot_3, color_slot_4]
	color_icons = [color_icon_1, color_icon_2, color_icon_3, color_icon_4]
	
	resume_button.pressed.connect(_on_resume_pressed)
	resume_button.mouse_entered.connect(_on_button_hover)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	main_menu_button.mouse_entered.connect(_on_button_hover)
	volume_slider.value_changed.connect(_on_volume_changed)
	volume_slider.drag_ended.connect(_on_slider_interact)
	volume_slider.min_value = 0
	volume_slider.max_value = 100
	volume_slider.value = GameManager.master_volume * 100
	
	pause_menu.visible = false
	win_screen.visible = false
	lose_screen.visible = false
	
	GameManager.game_ui_ref = self
	
	setup_level_colors()
	update_item_slot()
	update_detection(0)
	update_health(true)

func setup_level_colors():
	level_colors = GameManager.get_level_colors(GameManager.current_level)
	
	for i in range(min(4, level_colors.size())):
		color_icons[i].color = level_colors[i]
	
	select_color(0)

func select_color(index: int):
	if index < 0 or index >= 4:
		return
	
	current_color_index = index
	
	for i in range(4):
		if i == index:
			color_slots[i].texture = color_slot_selected
		else:
			color_slots[i].texture = color_slot_normal

func get_selected_color() -> Color:
	if current_color_index < level_colors.size():
		return level_colors[current_color_index]
	return Color.WHITE

func update_item_slot():
	if has_grenade:
		item_icon.visible = true
		item_icon.texture = grenade_icon
	else:
		item_icon.visible = false

func use_grenade():
	has_grenade = false
	update_item_slot()

func refill_grenade():
	has_grenade = true
	update_item_slot()

func has_grenade_available() -> bool:
	return has_grenade

func update_detection(level: int):
	match level:
		0:
			detection_indicator.texture = detection_undetectable
		1:
			detection_indicator.texture = detection_enemy_nearby
		2:
			detection_indicator.texture = detection_visible
		3:
			detection_indicator.texture = detection_chase

func update_health(alive: bool):
	if alive:
		health_indicator.texture = health_alive
	else:
		health_indicator.texture = health_dead

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		if not win_screen.visible and not lose_screen.visible:
			toggle_pause()

func toggle_pause():
	is_paused = !is_paused
	pause_menu.visible = is_paused
	
	if is_paused:
		get_tree().paused = true
		pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	else:
		get_tree().paused = false
		pause_menu.process_mode = Node.PROCESS_MODE_INHERIT

func _on_resume_pressed():
	play_sound(ui_select_sound)
	toggle_pause()

func _on_main_menu_pressed():
	play_sound(ui_confirm_sound)
	get_tree().paused = false
	MusicManager.stop_music()
	GameManager.return_to_menu()

func _on_volume_changed(value: float):
	GameManager.set_master_volume(value / 100.0)

func _on_slider_interact(_value_changed: bool):
	play_sound(ui_select_sound)

func _on_button_hover():
	play_sound(ui_select_sound)

func show_win_screen():
	win_screen.visible = true
	MusicManager.stop_music()

func show_lose_screen():
	lose_screen.visible = true
	MusicManager.stop_music()

func _unhandled_input(event):
	if win_screen.visible or lose_screen.visible:
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_R:
				play_sound(ui_confirm_sound)
				get_tree().paused = false
				GameManager.restart_level()
			else:
				play_sound(ui_select_sound)
				get_tree().paused = false
				GameManager.return_to_menu()

func play_sound(sound: AudioStream):
	if sound and audio_player:
		audio_player.stream = sound
		audio_player.play()
