extends CanvasLayer
class_name Intro2D

@export var game_manager_path: NodePath

@onready var game_manager = get_node(game_manager_path)
@onready var start_button: Button = $Panel/MarginContainer/VBoxContainer/StartButton

func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)

func _on_start_pressed() -> void:
	game_manager.start_game()
	queue_free()
