extends Area2D
class_name ZoneArea

var zone_id: String = ""
var accion_juego: String = ""

var _polygon: Polygon2D
var _outline: Line2D
var _name_label: Label
var _queue_label: Label
var _base_outline_color: Color

func setup(zone_data: Dictionary) -> void:
	zone_id = zone_data["id"]
	accion_juego = zone_data.get("accion_juego", "")
	var points: Array = zone_data["puntos"]
	var packed := PackedVector2Array(points)

	_polygon = Polygon2D.new()
	_polygon.polygon = packed
	_polygon.color = MapData.zone_color(zone_data["tipo"])
	add_child(_polygon)

	_base_outline_color = _polygon.color
	_base_outline_color.a = 1.0
	_outline = Line2D.new()
	_outline.points = packed
	_outline.add_point(packed[0])
	_outline.width = 3.0
	_outline.default_color = _base_outline_color
	add_child(_outline)

	var collision := CollisionPolygon2D.new()
	collision.polygon = packed
	add_child(collision)

	# La deteccion de clic la hace GameManager2D manualmente via
	# intersect_point (ver _unhandled_input); se desactiva el picking
	# automatico de Area2D para que no "consuma" el evento en silencio
	# y bloquee la propagacion a _unhandled_input en el resto del arbol.
	input_pickable = false

	var centro: Vector2 = zone_data["centro"]

	var badge := Polygon2D.new()
	badge.polygon = PackedVector2Array([
		Vector2(-78, -28), Vector2(78, -28), Vector2(78, -8), Vector2(0, -2),
		Vector2(-78, -8),
	])
	badge.color = Color(1, 1, 1, 0.92)
	badge.position = centro
	add_child(badge)

	var badge_border := Line2D.new()
	badge_border.points = PackedVector2Array([
		Vector2(-78, -28), Vector2(78, -28), Vector2(78, -8), Vector2(0, -2),
		Vector2(-78, -8), Vector2(-78, -28),
	])
	badge_border.width = 1.5
	badge_border.default_color = _base_outline_color
	badge_border.position = centro
	add_child(badge_border)

	var icon_pos: Vector2 = centro + Vector2(-95, -18)
	var icon_bg := Polygon2D.new()
	icon_bg.polygon = _circle_pts(16.0, 16)
	icon_bg.color = _base_outline_color
	icon_bg.position = icon_pos
	add_child(icon_bg)

	var icon_border := Line2D.new()
	var border_pts := _circle_pts(16.0, 16)
	border_pts.append(border_pts[0])
	icon_border.points = border_pts
	icon_border.width = 2.0
	icon_border.default_color = Color(1, 1, 1, 0.9)
	icon_border.position = icon_pos
	add_child(icon_border)

	_add_glyph(zone_data["tipo"], icon_pos)

	_name_label = Label.new()
	_name_label.text = zone_data["nombre"]
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.position = centro - Vector2(80, 26)
	_name_label.custom_minimum_size = Vector2(160, 20)
	add_child(_name_label)

	_queue_label = Label.new()
	_queue_label.text = ""
	_queue_label.add_theme_font_size_override("font_size", 20)
	_queue_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4, 1))
	_queue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_queue_label.position = centro - Vector2(80, 4)
	_queue_label.custom_minimum_size = Vector2(160, 24)
	add_child(_queue_label)

func set_status(text: String, highlight: bool) -> void:
	_queue_label.text = text
	_outline.width = 5.0 if highlight else 3.0
	_outline.default_color = Color(1, 0.85, 0.2, 1) if highlight else _base_outline_color

func _circle_pts(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var angle: float = (TAU / segments) * i
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts

func _add_glyph(tipo: String, pos: Vector2) -> void:
	match tipo:
		"drop_off":
			var car := Polygon2D.new()
			car.polygon = PackedVector2Array([
				Vector2(-5, 6), Vector2(-5, -2), Vector2(-3, -6), Vector2(3, -6), Vector2(5, -2), Vector2(5, 6),
			])
			car.color = Color(1, 1, 1, 0.95)
			car.position = pos
			add_child(car)
		"registro":
			var head := Polygon2D.new()
			head.polygon = _circle_pts(3.5, 12)
			head.position = pos + Vector2(-4, 0)
			head.color = Color(1, 1, 1, 0.95)
			add_child(head)
			var shaft := Line2D.new()
			shaft.points = PackedVector2Array([Vector2(-0.5, 0), Vector2(6, 0)])
			shaft.width = 2.5
			shaft.default_color = Color(1, 1, 1, 0.95)
			shaft.position = pos
			add_child(shaft)
			var tooth1 := Line2D.new()
			tooth1.points = PackedVector2Array([Vector2(3, 0), Vector2(3, 3)])
			tooth1.width = 2.0
			tooth1.default_color = Color(1, 1, 1, 0.95)
			tooth1.position = pos
			add_child(tooth1)
			var tooth2 := Line2D.new()
			tooth2.points = PackedVector2Array([Vector2(6, 0), Vector2(6, 3)])
			tooth2.width = 2.0
			tooth2.default_color = Color(1, 1, 1, 0.95)
			tooth2.position = pos
			add_child(tooth2)
		"parking":
			var p_label := Label.new()
			p_label.text = "P"
			p_label.add_theme_font_size_override("font_size", 18)
			p_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
			p_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			p_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p_label.position = pos - Vector2(10, 13)
			p_label.custom_minimum_size = Vector2(20, 26)
			add_child(p_label)
		"buffer":
			var canopy := Polygon2D.new()
			canopy.polygon = PackedVector2Array([Vector2(-7, 2), Vector2(7, 2), Vector2(0, -6)])
			canopy.color = Color(1, 1, 1, 0.95)
			canopy.position = pos
			add_child(canopy)
			var pole := Line2D.new()
			pole.points = PackedVector2Array([Vector2(0, 2), Vector2(0, 7)])
			pole.width = 2.0
			pole.default_color = Color(1, 1, 1, 0.95)
			pole.position = pos
			add_child(pole)
