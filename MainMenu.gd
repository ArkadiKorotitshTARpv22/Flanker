extends Control

@export var ui_select_sound: AudioStream
@export var ui_confirm_sound: AudioStream

@onready var play_button := $PlayButton
@onready var options_button := $OptionsButton
@onready var quit_button := $QuitButton
@onready var pause_menu := $PauseMenu
@onready var volume_slider := $PauseMenu/Panel/VolumeSlider
@onready var back_button := $PauseMenu/Panel/BackButton
@onready var audio_player := AudioStreamPlayer.new()

func _ready():
	add_child(audio_player)
	
	MusicManager.play_menu_music()
	
	play_button.pressed.connect(_on_play_pressed)
	play_button.mouse_entered.connect(_on_button_hover)
	options_button.pressed.connect(_on_options_pressed)
	options_button.mouse_entered.connect(_on_button_hover)
	quit_button.pressed.connect(_on_quit_pressed)
	quit_button.mouse_entered.connect(_on_button_hover)
	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_button_hover)
	volume_slider.value_changed.connect(_on_volume_changed)
	volume_slider.drag_ended.connect(_on_slider_interact)
	
	volume_slider.min_value = 0
	volume_slider.max_value = 100
	volume_slider.value = GameManager.master_volume * 100
	
	pause_menu.visible = false

func _on_play_pressed():
	play_sound(ui_confirm_sound)
	GameManager.go_to_level_select()

func _on_options_pressed():
	play_sound(ui_select_sound)
	pause_menu.visible = true

func _on_quit_pressed():
	play_sound(ui_select_sound)
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func _on_back_pressed():
	play_sound(ui_select_sound)
	pause_menu.visible = false

func _on_volume_changed(value: float):
	GameManager.set_master_volume(value / 100.0)

func _on_slider_interact(_value_changed: bool):
	play_sound(ui_select_sound)

func _on_button_hover():
	play_sound(ui_select_sound)

func play_sound(sound: AudioStream):
	if sound and audio_player:
		audio_player.stream = sound
		audio_player.play()
