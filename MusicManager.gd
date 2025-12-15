# MusicManager.gd
extends Node

var menu_music: AudioStream = preload("res://exited.wav")
var game_music: AudioStream = preload("res://Basiceed.wav")
var cutscene_music: AudioStream = preload("res://FunkyMusic1765746027783.mp3")

var menu_player := AudioStreamPlayer.new()
var game_player := AudioStreamPlayer.new()
var cutscene_player := AudioStreamPlayer.new()

enum MusicType { NONE, MENU, GAME, CUTSCENE }
var current_music := MusicType.NONE

func _ready():
	add_child(menu_player)
	add_child(game_player)
	add_child(cutscene_player)
	
	menu_player.volume_db = -5
	game_player.volume_db = -8
	cutscene_player.volume_db = -8
	
	play_menu_music()

func play_menu_music():
	if current_music == MusicType.MENU and menu_player.playing:
		return
	
	stop_all()
	current_music = MusicType.MENU
	if menu_music:
		menu_player.stream = menu_music
		menu_player.play()

func play_game_music():
	if current_music == MusicType.GAME and game_player.playing:
		return
	
	stop_all()
	current_music = MusicType.GAME
	if game_music:
		game_player.stream = game_music
		game_player.play()

func play_cutscene_music():
	if current_music == MusicType.CUTSCENE and cutscene_player.playing:
		return
	
	stop_all()
	current_music = MusicType.CUTSCENE
	if cutscene_music:
		cutscene_player.stream = cutscene_music
		cutscene_player.play()

func stop_all():
	menu_player.stop()
	game_player.stop()
	cutscene_player.stop()

func stop_music():
	stop_all()
	current_music = MusicType.NONE
