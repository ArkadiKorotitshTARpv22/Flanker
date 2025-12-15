extends Control

@export var char_per_second := 30.0
@export var text_sound: AudioStream

@onready var text_label := $TextLabel
@onready var audio_player := AudioStreamPlayer.new()

var texts := []
var current_text_index := 0
var current_char_index := 0
var time_per_char := 0.0
var char_timer := 0.0
var current_full_text := ""
var waiting_for_input := false

func _ready():
	add_child(audio_player)
	
	MusicManager.play_cutscene_music()
	
	texts = GameManager.get_cutscene_text(GameManager.current_level)
	
	if texts.is_empty():
		_finish_cutscene()
		return
	
	time_per_char = 1.0 / char_per_second
	_start_next_text()

func _process(delta):
	if waiting_for_input:
		return
	
	char_timer += delta
	
	var played_sound_this_frame = false
	while char_timer >= time_per_char and current_char_index < current_full_text.length():
		current_char_index += 1
		text_label.text = current_full_text.substr(0, current_char_index)
		char_timer -= time_per_char
		
		if not played_sound_this_frame and text_sound:
			audio_player.stream = text_sound
			audio_player.play()
			played_sound_this_frame = true
	
	if current_char_index >= current_full_text.length():
		waiting_for_input = true

func _input(event):
	if event is InputEventKey and event.pressed:
		if waiting_for_input:
			_advance_text()
		else:
			current_char_index = current_full_text.length()
			text_label.text = current_full_text
			waiting_for_input = true
	
	elif event is InputEventMouseButton and event.pressed:
		if waiting_for_input:
			_advance_text()
		else:
			current_char_index = current_full_text.length()
			text_label.text = current_full_text
			waiting_for_input = true

func _advance_text():
	current_text_index += 1
	if current_text_index >= texts.size():
		_finish_cutscene()
	else:
		_start_next_text()

func _start_next_text():
	current_full_text = texts[current_text_index]
	current_char_index = 0
	text_label.text = ""
	char_timer = 0.0
	waiting_for_input = false

func _finish_cutscene():
	MusicManager.stop_music()
	GameManager.load_level_scene(GameManager.current_level)
