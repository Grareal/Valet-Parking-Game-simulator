extends Node2D
class_name Car2D

var car_id: int = 0
var state: String = "arrived"
var assigned_spot_index: int = -1

@onready var body_base: Polygon2D = $BodyBase
@onready var body_roof: Polygon2D = $BodyRoof

func set_color(color: Color) -> void:
	body_base.color = color.darkened(0.35)
	body_roof.color = color

func face_direction(dir: Vector2) -> void:
	if dir.length() > 0.01:
		rotation = dir.angle() + PI / 2.0
