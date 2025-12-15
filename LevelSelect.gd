extends Control

@export var ui_select_sound: AudioStream
@export var ui_confirm_sound: AudioStream

@export var level_normal_texture: Texture2D
@export var level_selected_texture: Texture2D
@export var level_locked_texture: Texture2D

var selected_level := 1
var level_buttons: Array[TextureButton] = []

@onready var back_button := $TextureButton
@onready var play_button := $TextureButton2
@onready var audio_player := AudioStreamPlayer.new()

func _ready():
	add_child(audio_player)

	MusicManager.play_menu_music()

	_setup_level_buttons()

	back_button.pressed.connect(_on_back_pressed)
	back_button.mouse_entered.connect(_on_button_hover)

	play_button.pressed.connect(_on_play_pressed)
	play_button.mouse_entered.connect(_on_button_hover)

	select_level(1)

func _setup_level_buttons():
	for child in get_children():
		if child is TextureButton and child.name.begins_with("Level"):
			var level_num := child.name.trim_prefix("Level").to_int()
			if level_num <= 0:
				continue

			level_buttons.append(child)

			child.pressed.connect(_on_level_button_pressed.bind(level_num))
			child.mouse_entered.connect(_on_button_hover)

			var is_unlocked := level_num <= GameManager.levels_unlocked
			child.disabled = not is_unlocked

			if is_unlocked:
				child.texture_normal = level_normal_texture
			else:
				child.texture_normal = level_locked_texture

	level_buttons.sort_custom(func(a, b):
		return a.name < b.name
	)

func _on_level_button_pressed(level_num: int):
	select_level(level_num)
	play_sound(ui_select_sound)

func select_level(level_num: int):
	if level_num <= GameManager.levels_unlocked:
		selected_level = level_num
		update_level_button_visuals()

func update_level_button_visuals():
	for i in range(level_buttons.size()):
		var button := level_buttons[i]
		var level_num := i + 1

		if button.disabled:
			continue

		if level_num == selected_level:
			button.texture_normal = level_selected_texture
		else:
			button.texture_normal = level_normal_texture

func _on_play_pressed():
	play_sound(ui_confirm_sound)
	GameManager.start_level(selected_level)

func _on_back_pressed():
	play_sound(ui_select_sound)
	GameManager.return_to_menu()

func _on_button_hover():
	play_sound(ui_select_sound)

func play_sound(sound: AudioStream):
	if sound:
		audio_player.stream = sound
		audio_player.play()
