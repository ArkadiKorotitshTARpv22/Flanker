# GameManager.gd
# CRITICAL SETUP: Project > Project Settings > Autoload
# Path: res://GameManager.gd
extends Node

var current_level := 1
var total_levels := 8
var levels_unlocked := 2

var level_colors := {
	1: [Color(0, 0, 1), Color(0, 1, 0), Color(1, 1, 0), Color(1, 1, 1)],
	2: [Color(0, 1, 0), Color(1, 0, 1), Color(1, 1, 0), Color(1, 1, 1)],
}

var level_cutscenes := {
	1: [
		"I see you have woken up.",
		"You're a failure, but only partially. Atleast that what scientists told me.",
		"Let me tell you this. We have enemies, enemies that you need to kill.",
		"You are not strong enough to blitz through them, but you have a special power.",
		"You can change colors. (1-4)",
		"I know that sounds useless, but your translucence and color changing capabilities made you quite invisible to the human eye.",
		"Change colors the way you need, we have 3 ampules for you.",
		"Kill them and prove me you're worthy of being a super soldier.",
		"Press 1 2 3 to change colors. Don't ask how, thats what scientists told me to say.",
		"And G to throw a special grenade to distract enemies.",
	],
	2: [
		"Second floor. More guards.",
		"They're getting smarter.",
		"Stay hidden. Strike fast."
	],
}

var master_volume := 1.0

var enemies_remaining := 0
var player_alive := true
var level_complete := false
var player_ref: Node = null
var game_ui_ref: Node = null

func _ready():
	load_game()

func start_level(level_num: int):
	current_level = level_num
	enemies_remaining = 0
	player_alive = true
	level_complete = false
	player_ref = null
	game_ui_ref = null
	
	if level_num in level_cutscenes:
		get_tree().change_scene_to_file("res://Cutscene.tscn")
	else:
		load_level_scene(level_num)

func load_level_scene(level_num: int):
	var level_path = "res://Level%d.tscn" % level_num
	if ResourceLoader.exists(level_path):
		get_tree().change_scene_to_file(level_path)
	else:
		push_error("Level %d not found at %s" % [level_num, level_path])

func get_cutscene_text(level_num: int) -> Array:
	return level_cutscenes.get(level_num, [])

func get_level_colors(level_num: int) -> Array:
	return level_colors.get(level_num, level_colors[1])

func register_enemy():
	enemies_remaining += 1

func enemy_killed():
	enemies_remaining -= 1
	if enemies_remaining <= 0 and player_alive:
		level_complete = true
		complete_level()

func player_died():
	player_alive = false

func complete_level():
	if current_level >= levels_unlocked and current_level < total_levels:
		levels_unlocked = current_level + 1
		save_game()

func restart_level():
	start_level(current_level)

func return_to_menu():
	get_tree().change_scene_to_file("res://MainMenu.tscn")

func go_to_level_select():
	get_tree().change_scene_to_file("res://LevelSelect.tscn")

func set_master_volume(value: float):
	master_volume = value
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(value))
	save_game()

func save_game():
	var save_data = {
		"levels_unlocked": levels_unlocked,
		"master_volume": master_volume
	}
	var file = FileAccess.open("user://flanker_save.dat", FileAccess.WRITE)
	if file:
		file.store_var(save_data)
		file.close()

func load_game():
	if FileAccess.file_exists("user://flanker_save.dat"):
		var file = FileAccess.open("user://flanker_save.dat", FileAccess.READ)
		if file:
			var save_data = file.get_var()
			levels_unlocked = save_data.get("levels_unlocked", 1)
			master_volume = save_data.get("master_volume", 1.0)
			set_master_volume(master_volume)
			file.close()
