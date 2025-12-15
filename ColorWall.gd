extends StaticBody2D

@export var wall_color: Color = Color.RED

@onready var sprite := $Sprite2D

func _ready():
	sprite.modulate = wall_color
