extends Node2D
class_name GameManager2D

signal log_event(text: String)
signal stats_changed(stats: Dictionary)

const SPAWN_MIN := 4.0
const SPAWN_MAX := 8.0
const TRAVEL_OUT_DURATION := 6.0
const TRAVEL_RETURN_DURATION := 2.0
const TRAVEL_BUFFER_DURATION := 2.5
const ESTANCIA_MIN := 15.0
const ESTANCIA_MAX := 25.0
const PASEO_MIN := 8.0
const PASEO_MAX := 15.0
const VISUAL_SPOT_ROWS := 4
const VISUAL_SPOT_COLS := 4
const BUILDING_DEPTH := Vector2(16, -10)
const CAR_COLORS := [
	Color(0.8, 0.15, 0.15), Color(0.1, 0.35, 0.75), Color(0.9, 0.85, 0.1),
	Color(0.85, 0.85, 0.85), Color(0.15, 0.6, 0.3), Color(0.5, 0.3, 0.6),
]

@onready var ground_layer: Node2D = $"../GroundLayer"
@onready var zones_layer: Node2D = $"../ZonesLayer"
@onready var routes_layer: Node2D = $"../RoutesLayer"
@onready var cars_layer: Node2D = $"../CarsLayer"
@onready var spawn_timer: Timer = $SpawnTimer

var car_scene: PackedScene = preload("res://scenes/Car2D.tscn")

var zones: Dictionary = {}
var zone_centros: Dictionary = {}
var path_out: Path2D
var path_return: Path2D
var path_buffer: Path2D

var arrival_queue: Array = []
var ready_for_checkin: Array = []
var solicitado_queue: Array = []
var parking_spots: Array = []
var traveling_count: int = 0
var en_estancia_count: int = 0
var en_paseo_count: int = 0
var total_atendidos: int = 0
var next_car_id: int = 1
var started: bool = false

func _ready() -> void:
	_build_ground()
	_build_decor()
	_build_buildings()
	_build_zones()
	_build_routes()
	_build_parking_spots()
	spawn_timer.timeout.connect(_on_spawn_timer)
	_emit_stats()

func start_game() -> void:
	if started:
		return
	started = true
	_restart_spawn_timer()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var query := PhysicsPointQueryParameters2D.new()
		query.position = get_global_mouse_position()
		query.collide_with_areas = true
		query.collide_with_bodies = false
		var hits := get_world_2d().direct_space_state.intersect_point(query)
		for hit in hits:
			var collider = hit.get("collider")
			if collider is ZoneArea:
				_on_zone_clicked(collider.zone_id)
				break

func _restart_spawn_timer() -> void:
	spawn_timer.wait_time = randf_range(SPAWN_MIN, SPAWN_MAX)
	spawn_timer.start()

func _rect_polygon(pos: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		pos, pos + Vector2(size.x, 0), pos + size, pos + Vector2(0, size.y),
	])

func _build_ground() -> void:
	var base := Polygon2D.new()
	base.polygon = _rect_polygon(Vector2.ZERO, MapData.WORLD_SIZE)
	base.color = Color(0.43, 0.56, 0.39, 1)
	ground_layer.add_child(base)

	var tones := [
		Color(0.47, 0.6, 0.41, 0.45), Color(0.37, 0.51, 0.34, 0.45), Color(0.51, 0.63, 0.43, 0.35),
	]
	var positions := [
		Vector2(200, 300), Vector2(500, 200), Vector2(900, 850), Vector2(1500, 300),
		Vector2(1700, 750), Vector2(300, 500), Vector2(1100, 950), Vector2(1750, 500),
		Vector2(600, 1000), Vector2(1300, 850), Vector2(100, 700), Vector2(1850, 200),
	]
	for i in range(positions.size()):
		var blob := Polygon2D.new()
		blob.polygon = _blob_points(70.0 + float(i % 3) * 20.0, 10)
		blob.position = positions[i]
		blob.color = tones[i % tones.size()]
		ground_layer.add_child(blob)

	_add_vignette()

func _add_vignette() -> void:
	var w: float = MapData.WORLD_SIZE.x
	var h: float = MapData.WORLD_SIZE.y
	var thickness := 70.0
	var col := Color(0, 0, 0, 0.1)
	var top := Polygon2D.new()
	top.polygon = _rect_polygon(Vector2.ZERO, Vector2(w, thickness))
	top.color = col
	ground_layer.add_child(top)
	var bottom := Polygon2D.new()
	bottom.polygon = _rect_polygon(Vector2(0, h - thickness), Vector2(w, thickness))
	bottom.color = col
	ground_layer.add_child(bottom)
	var left_edge := Polygon2D.new()
	left_edge.polygon = _rect_polygon(Vector2.ZERO, Vector2(thickness, h))
	left_edge.color = col
	ground_layer.add_child(left_edge)
	var right_edge := Polygon2D.new()
	right_edge.polygon = _rect_polygon(Vector2(w - thickness, 0), Vector2(thickness, h))
	right_edge.color = col
	ground_layer.add_child(right_edge)

func _blob_points(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var angle: float = (TAU / segments) * i
		var r: float = radius * (0.85 + 0.15 * sin(angle * 3.0))
		pts.append(Vector2(cos(angle), sin(angle)) * r)
	return pts

func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var angle: float = (TAU / segments) * i
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts

func _star_points(num_points: int, outer_r: float, inner_r: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(num_points * 2):
		var r: float = outer_r if i % 2 == 0 else inner_r
		var angle: float = rot + (PI / num_points) * i
		pts.append(Vector2(cos(angle), sin(angle)) * r)
	return pts

func _build_decor() -> void:
	for d in MapData.DECOR:
		var pos: Vector2 = d["pos"]
		var escala: float = d.get("escala", 1.0)
		match d["tipo"]:
			"palmera":
				_build_palm(pos, escala)
			"arbusto":
				_build_bush(pos, escala)
			"fuente":
				_build_fountain(pos, escala)

func _build_palm(pos: Vector2, escala: float) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(escala, escala)
	zones_layer.add_child(holder)

	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([Vector2(-16, 4), Vector2(16, 4), Vector2(20, 14), Vector2(-12, 14)])
	shadow.color = Color(0, 0, 0, 0.18)
	holder.add_child(shadow)

	var trunk := Polygon2D.new()
	trunk.polygon = PackedVector2Array([Vector2(-4, -30), Vector2(4, -30), Vector2(5, 10), Vector2(-5, 10)])
	trunk.color = Color(0.42, 0.27, 0.13, 1)
	holder.add_child(trunk)

	var canopy_back := Polygon2D.new()
	canopy_back.polygon = _star_points(8, 30, 12, -PI / 2.0)
	canopy_back.position = Vector2(0, -34)
	canopy_back.color = Color(0.14, 0.4, 0.18, 1)
	holder.add_child(canopy_back)

	var canopy_mid := Polygon2D.new()
	canopy_mid.polygon = _star_points(8, 26, 10, -PI / 2.0 + 0.3)
	canopy_mid.position = Vector2(0, -36)
	canopy_mid.color = Color(0.2, 0.5, 0.22, 1)
	holder.add_child(canopy_mid)

	var canopy_front := Polygon2D.new()
	canopy_front.polygon = _star_points(8, 20, 8, -PI / 2.0 + 0.6)
	canopy_front.position = Vector2(0, -38)
	canopy_front.color = Color(0.3, 0.62, 0.28, 1)
	holder.add_child(canopy_front)

func _build_bush(pos: Vector2, escala: float) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(escala, escala)
	zones_layer.add_child(holder)

	var shadow := Polygon2D.new()
	shadow.polygon = _blob_points(16.0, 10)
	shadow.position = Vector2(2, 4)
	shadow.color = Color(0, 0, 0, 0.15)
	holder.add_child(shadow)

	var base := Polygon2D.new()
	base.polygon = _blob_points(15.0, 10)
	base.color = Color(0.18, 0.42, 0.18, 1)
	holder.add_child(base)

	var highlight := Polygon2D.new()
	highlight.polygon = _blob_points(10.0, 8)
	highlight.position = Vector2(-3, -3)
	highlight.color = Color(0.32, 0.58, 0.26, 1)
	holder.add_child(highlight)

func _build_fountain(pos: Vector2, escala: float) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(escala, escala)
	zones_layer.add_child(holder)

	var shadow := Polygon2D.new()
	shadow.polygon = _circle_points(34.0, 20)
	shadow.position = Vector2(3, 5)
	shadow.color = Color(0, 0, 0, 0.2)
	holder.add_child(shadow)

	var rim := Polygon2D.new()
	rim.polygon = _circle_points(34.0, 20)
	rim.color = Color(0.85, 0.82, 0.75, 1)
	holder.add_child(rim)

	var water_outer := Polygon2D.new()
	water_outer.polygon = _circle_points(26.0, 20)
	water_outer.color = Color(0.25, 0.55, 0.75, 1)
	holder.add_child(water_outer)

	var water_inner := Polygon2D.new()
	water_inner.polygon = _circle_points(16.0, 16)
	water_inner.color = Color(0.45, 0.72, 0.88, 1)
	holder.add_child(water_inner)

	var center := Polygon2D.new()
	center.polygon = _circle_points(6.0, 10)
	center.color = Color(0.9, 0.95, 1.0, 0.9)
	holder.add_child(center)

func _build_buildings() -> void:
	for b in MapData.BUILDINGS:
		var rect: Rect2 = b["rect"]
		var height: float = b["height"]
		var roof_color: Color = b["roof_color"]
		var estilo: String = b.get("estilo", "plano")
		var x0: float = rect.position.x
		var x1: float = rect.position.x + rect.size.x
		var y_ground: float = rect.position.y + rect.size.y
		var wall_top: float = y_ground - height

		var shadow := Polygon2D.new()
		shadow.polygon = PackedVector2Array([
			Vector2(x0 + 10, y_ground - 6), Vector2(x1 + 10, y_ground - 6),
			Vector2(x1 + 10, y_ground + 16), Vector2(x0 + 10, y_ground + 16),
		])
		shadow.color = Color(0, 0, 0, 0.22)
		zones_layer.add_child(shadow)

		var side := Polygon2D.new()
		side.polygon = PackedVector2Array([
			Vector2(x1, wall_top), Vector2(x1, y_ground),
			Vector2(x1 + BUILDING_DEPTH.x, y_ground + BUILDING_DEPTH.y),
			Vector2(x1 + BUILDING_DEPTH.x, wall_top + BUILDING_DEPTH.y),
		])
		side.color = roof_color.darkened(0.5)
		zones_layer.add_child(side)

		var wall := Polygon2D.new()
		wall.polygon = PackedVector2Array([
			Vector2(x0, wall_top), Vector2(x1, wall_top), Vector2(x1, y_ground), Vector2(x0, y_ground),
		])
		wall.color = roof_color.darkened(0.32)
		zones_layer.add_child(wall)

		var cols: int = max(1, int(rect.size.x / 70.0))
		var win_w := 22.0
		var win_h: float = min(height * 0.4, 18.0)
		for c in range(cols):
			var wx: float = x0 + (c + 0.5) * (rect.size.x / cols) - win_w / 2.0
			var wy: float = wall_top + height * 0.25
			var win := Polygon2D.new()
			win.polygon = PackedVector2Array([
				Vector2(wx, wy), Vector2(wx + win_w, wy), Vector2(wx + win_w, wy + win_h), Vector2(wx, wy + win_h),
			])
			win.color = Color(0.85, 0.92, 0.95, 0.9)
			zones_layer.add_child(win)

		var door_w := 26.0
		var door_h: float = min(height * 0.6, 30.0)
		var door_x: float = x0 + rect.size.x / 2.0 - door_w / 2.0
		var door := Polygon2D.new()
		door.polygon = PackedVector2Array([
			Vector2(door_x, y_ground - door_h), Vector2(door_x + door_w, y_ground - door_h),
			Vector2(door_x + door_w, y_ground), Vector2(door_x, y_ground),
		])
		door.color = Color(0.4, 0.25, 0.15, 1)
		zones_layer.add_child(door)

		if estilo == "dos_aguas":
			var mid_x: float = (x0 + x1) / 2.0
			var ridge_y: float = wall_top - 30.0
			var slope_left := Polygon2D.new()
			slope_left.polygon = PackedVector2Array([
				Vector2(x0, wall_top), Vector2(mid_x, ridge_y), Vector2(mid_x, wall_top),
			])
			slope_left.color = roof_color
			zones_layer.add_child(slope_left)
			var slope_right := Polygon2D.new()
			slope_right.polygon = PackedVector2Array([
				Vector2(mid_x, wall_top), Vector2(mid_x, ridge_y), Vector2(x1, wall_top),
			])
			slope_right.color = roof_color.darkened(0.18)
			zones_layer.add_child(slope_right)
			var ridge_outline := Line2D.new()
			ridge_outline.points = PackedVector2Array([
				Vector2(x0, wall_top), Vector2(mid_x, ridge_y), Vector2(x1, wall_top),
			])
			ridge_outline.width = 1.5
			ridge_outline.default_color = roof_color.darkened(0.55)
			zones_layer.add_child(ridge_outline)
		else:
			var roof_top: float = wall_top - height * 0.5
			var roof := Polygon2D.new()
			roof.polygon = PackedVector2Array([
				Vector2(x0, roof_top), Vector2(x1, roof_top), Vector2(x1, wall_top), Vector2(x0, wall_top),
			])
			roof.color = roof_color
			zones_layer.add_child(roof)
			var roof_outline := Line2D.new()
			roof_outline.points = PackedVector2Array([
				Vector2(x0, roof_top), Vector2(x1, roof_top), Vector2(x1, wall_top), Vector2(x0, wall_top), Vector2(x0, roof_top),
			])
			roof_outline.width = 1.5
			roof_outline.default_color = roof_color.darkened(0.5)
			zones_layer.add_child(roof_outline)

func _build_zones() -> void:
	for zone_data in MapData.ZONES:
		var zone := ZoneArea.new()
		zones_layer.add_child(zone)
		zone.setup(zone_data)
		zones[zone_data["id"]] = zone
		zone_centros[zone_data["id"]] = zone_data["centro"]

func _build_routes() -> void:
	path_out = Path2D.new()
	path_out.curve = _curve_from_points(MapData.RUTA_VALET)
	routes_layer.add_child(path_out)
	_build_road(path_out.curve)

	path_return = Path2D.new()
	path_return.curve = _curve_from_points(MapData.RUTA_RETORNO)
	routes_layer.add_child(path_return)
	_build_road(path_return.curve)

	path_buffer = Path2D.new()
	path_buffer.curve = _curve_from_points(MapData.RUTA_BUFFER)
	routes_layer.add_child(path_buffer)
	_build_road(path_buffer.curve)

func _curve_from_points(points: Array) -> Curve2D:
	var curve := Curve2D.new()
	for p in points:
		curve.add_point(p)
	return curve

func _build_road(curve: Curve2D) -> void:
	var baked: PackedVector2Array = curve.get_baked_points()
	if baked.size() < 2:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in range(baked.size()):
		var dir: Vector2
		if i == 0:
			dir = (baked[1] - baked[0]).normalized()
		elif i == baked.size() - 1:
			dir = (baked[i] - baked[i - 1]).normalized()
		else:
			dir = (baked[i + 1] - baked[i - 1]).normalized()
		var normal := Vector2(-dir.y, dir.x)
		left.append(baked[i] + normal * MapData.ROAD_WIDTH / 2.0)
		right.append(baked[i] - normal * MapData.ROAD_WIDTH / 2.0)
	var edge_left := Line2D.new()
	edge_left.points = left
	edge_left.width = 2.0
	edge_left.default_color = Color(0.62, 0.62, 0.64, 0.55)
	routes_layer.add_child(edge_left)
	var edge_right := Line2D.new()
	edge_right.points = right
	edge_right.width = 2.0
	edge_right.default_color = Color(0.62, 0.62, 0.64, 0.55)
	routes_layer.add_child(edge_right)

	right.reverse()
	var combined := PackedVector2Array()
	combined.append_array(left)
	combined.append_array(right)

	var shadow_offset := Vector2(4, 6)
	var shadow_combined := PackedVector2Array()
	for p in combined:
		shadow_combined.append(p + shadow_offset)
	var shadow := Polygon2D.new()
	shadow.polygon = shadow_combined
	shadow.color = Color(0, 0, 0, 0.18)
	routes_layer.add_child(shadow)

	var road := Polygon2D.new()
	road.polygon = combined
	road.color = Color(0.36, 0.36, 0.39, 1)
	routes_layer.add_child(road)

	var total := curve.get_baked_length()
	var dash_len := 16.0
	var gap_len := 14.0
	var dist := 0.0
	while dist < total:
		var seg_end_dist: float = min(dist + dash_len, total)
		var dash := Line2D.new()
		dash.points = PackedVector2Array([curve.sample_baked(dist), curve.sample_baked(seg_end_dist)])
		dash.width = 3.0
		dash.default_color = Color(0.95, 0.9, 0.6, 0.9)
		routes_layer.add_child(dash)
		dist += dash_len + gap_len

func _build_parking_spots() -> void:
	var zone_data: Dictionary = {}
	for z in MapData.ZONES:
		if z["id"] == "estacionamiento_remoto":
			zone_data = z
			break
	var pts: Array = zone_data["puntos"]
	var packed := PackedVector2Array(pts)
	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF
	for p in pts:
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_y = min(min_y, p.y)
		max_y = max(max_y, p.y)
	var margin := 40.0
	for row in range(VISUAL_SPOT_ROWS):
		for col in range(VISUAL_SPOT_COLS):
			var t_x: float = (col + 0.5) / VISUAL_SPOT_COLS
			var t_y: float = (row + 0.5) / VISUAL_SPOT_ROWS
			var pos := Vector2(
				lerp(min_x + margin, max_x - margin, t_x),
				lerp(min_y + margin, max_y - margin, t_y)
			)
			if Geometry2D.is_point_in_polygon(pos, packed):
				parking_spots.append({"position": pos, "car": null})
				_draw_spot_marker(pos)

func _draw_spot_marker(pos: Vector2) -> void:
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(-14, -9), Vector2(14, -9), Vector2(14, 9), Vector2(-14, 9)])
	top.color = Color(0.55, 0.55, 0.58, 0.5)
	top.position = pos
	zones_layer.add_child(top)

	var bevel_dark := Line2D.new()
	bevel_dark.points = PackedVector2Array([Vector2(-14, 9), Vector2(14, 9), Vector2(14, -9)])
	bevel_dark.width = 2.0
	bevel_dark.default_color = Color(0.12, 0.12, 0.15, 0.6)
	bevel_dark.position = pos
	zones_layer.add_child(bevel_dark)

	var bevel_light := Line2D.new()
	bevel_light.points = PackedVector2Array([Vector2(14, -9), Vector2(-14, -9), Vector2(-14, 9)])
	bevel_light.width = 1.5
	bevel_light.default_color = Color(1, 1, 1, 0.35)
	bevel_light.position = pos
	zones_layer.add_child(bevel_light)

	var paint := Line2D.new()
	paint.points = PackedVector2Array([
		Vector2(-14, -9), Vector2(14, -9), Vector2(14, 9), Vector2(-14, 9), Vector2(-14, -9),
	])
	paint.width = 1.5
	paint.default_color = Color(1, 0.85, 0.3, 0.8)
	paint.position = pos
	zones_layer.add_child(paint)

func _on_spawn_timer() -> void:
	_spawn_car()
	_restart_spawn_timer()

func _spawn_car() -> void:
	var car: Car2D = car_scene.instantiate()
	cars_layer.add_child(car)
	car.position = zone_centros["zona_llegada"]
	car.car_id = next_car_id
	next_car_id += 1
	car.set_color(CAR_COLORS[randi() % CAR_COLORS.size()])
	car.state = "arrived"
	arrival_queue.append(car)
	log_event.emit("Auto #%d llega y se deja en el lobby" % car.car_id)
	_emit_stats()

func _on_zone_clicked(zone_id: String) -> void:
	match zone_id:
		"zona_registro_lobby":
			_process_registrar_entrada()
		"zona_registro_remoto":
			_process_actualizar_estatus()

func _process_registrar_entrada() -> void:
	if arrival_queue.is_empty():
		return
	var car: Car2D = arrival_queue.pop_front()
	car.position = zone_centros["zona_registro_lobby"]
	car.state = "traveling_out"
	traveling_count += 1
	log_event.emit("Auto #%d registrado, viaja al estacionamiento remoto" % car.car_id)
	_emit_stats()
	_travel_node_along(car, path_out, TRAVEL_OUT_DURATION, false, _on_arrived_at_parking.bind(car))

func _on_arrived_at_parking(car: Car2D) -> void:
	traveling_count -= 1
	var spot_index := _find_free_spot()
	if spot_index == -1:
		await get_tree().create_timer(2.0).timeout
		if not is_instance_valid(car):
			return
		_on_arrived_at_parking(car)
		return
	parking_spots[spot_index]["car"] = car
	car.assigned_spot_index = spot_index
	car.position = parking_spots[spot_index]["position"]
	car.state = "parked"
	log_event.emit("Auto #%d estacionado" % car.car_id)
	_emit_stats()
	_send_key_to_cabin(car)

func _find_free_spot() -> int:
	for i in range(parking_spots.size()):
		if parking_spots[i]["car"] == null:
			return i
	return -1

func _send_key_to_cabin(car: Car2D) -> void:
	var token := _make_key_token(parking_spots[car.assigned_spot_index]["position"])
	_travel_node_along(token, path_return, TRAVEL_RETURN_DURATION, false, func():
		token.queue_free()
		ready_for_checkin.append(car)
		log_event.emit("Llave del auto #%d llega a la cabina" % car.car_id)
		_emit_stats()
	)

func _process_actualizar_estatus() -> void:
	if ready_for_checkin.is_empty():
		return
	var car: Car2D = ready_for_checkin.pop_front()
	car.state = "en_estancia"
	total_atendidos += 1
	en_estancia_count += 1
	log_event.emit("Auto #%d registrado como 'en estancia'" % car.car_id)
	_emit_stats()
	var wait_time := randf_range(ESTANCIA_MIN, ESTANCIA_MAX)
	await get_tree().create_timer(wait_time).timeout
	if not is_instance_valid(car):
		return
	_request_car(car)

func _request_car(car: Car2D) -> void:
	en_estancia_count -= 1
	car.state = "solicitado"
	solicitado_queue.append(car)
	log_event.emit("Huesped solicita su auto #%d, esperando despacho" % car.car_id)
	_emit_stats()

func dispatch_salida() -> void:
	if solicitado_queue.is_empty():
		return
	var car: Car2D = solicitado_queue.pop_front()
	_dispatch(car, "salida")

func dispatch_paseo() -> void:
	if solicitado_queue.is_empty():
		return
	var car: Car2D = solicitado_queue.pop_front()
	_dispatch(car, "paseo")

func _dispatch(car: Car2D, modo: String) -> void:
	log_event.emit("Se despacha el auto #%d como '%s'" % [car.car_id, modo])
	_emit_stats()
	var token := _make_key_token(zone_centros["zona_registro_remoto"])
	_travel_node_along(token, path_return, TRAVEL_RETURN_DURATION, true, func():
		token.queue_free()
		car.state = "returning"
		traveling_count += 1
		log_event.emit("Auto #%d sale del estacionamiento remoto" % car.car_id)
		_emit_stats()
		_travel_node_along(car, path_out, TRAVEL_OUT_DURATION, true, _on_route_out_finished.bind(car, modo))
	)

func _on_route_out_finished(car: Car2D, modo: String) -> void:
	traveling_count -= 1
	parking_spots[car.assigned_spot_index]["car"] = null
	car.assigned_spot_index = -1
	if modo == "salida":
		log_event.emit("Auto #%d entregado al huesped" % car.car_id)
		car.queue_free()
		_emit_stats()
	else:
		log_event.emit("Auto #%d va a la zona buffer (paseo)" % car.car_id)
		traveling_count += 1
		_emit_stats()
		_travel_node_along(car, path_buffer, TRAVEL_BUFFER_DURATION, false, _on_arrived_at_buffer.bind(car))

func _on_arrived_at_buffer(car: Car2D) -> void:
	traveling_count -= 1
	car.state = "en_paseo"
	en_paseo_count += 1
	log_event.emit("Auto #%d espera en la zona buffer" % car.car_id)
	_emit_stats()
	var wait_time := randf_range(PASEO_MIN, PASEO_MAX)
	await get_tree().create_timer(wait_time).timeout
	if not is_instance_valid(car):
		return
	_return_from_paseo(car)

func _return_from_paseo(car: Car2D) -> void:
	en_paseo_count -= 1
	traveling_count += 1
	log_event.emit("El huesped regresa, auto #%d vuelve al estacionamiento remoto" % car.car_id)
	_emit_stats()
	_travel_node_along(car, path_buffer, TRAVEL_BUFFER_DURATION, true, func():
		_travel_node_along(car, path_out, TRAVEL_OUT_DURATION, false, _on_arrived_at_parking.bind(car))
	)

func _make_key_token(start_pos: Vector2) -> Node2D:
	var token := Node2D.new()
	cars_layer.add_child(token)
	token.position = start_pos
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array([Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)])
	shape.color = Color(1, 0.85, 0.2, 1)
	token.add_child(shape)
	return token

func _travel_node_along(node: Node2D, path: Path2D, duration: float, reverse: bool, on_done: Callable) -> void:
	var follow := PathFollow2D.new()
	follow.rotates = false
	path.add_child(follow)
	follow.progress_ratio = 1.0 if reverse else 0.0
	var prev_global := node.global_position
	node.get_parent().remove_child(node)
	follow.add_child(node)
	node.position = Vector2.ZERO
	node.global_position = prev_global
	var tween := create_tween()
	tween.tween_property(follow, "progress_ratio", 0.0 if reverse else 1.0, duration)
	tween.finished.connect(func():
		var end_pos := follow.global_position
		follow.remove_child(node)
		cars_layer.add_child(node)
		node.global_position = end_pos
		follow.queue_free()
		on_done.call()
	)

func _emit_stats() -> void:
	zones["zona_llegada"].set_status("%d en espera" % arrival_queue.size(), false)
	zones["zona_registro_lobby"].set_status("%d por registrar" % arrival_queue.size(), arrival_queue.size() > 0)
	var occupied := 0
	for s in parking_spots:
		if s["car"] != null:
			occupied += 1
	zones["estacionamiento_remoto"].set_status("%d/%d ocupados" % [occupied, parking_spots.size()], false)
	zones["zona_registro_remoto"].set_status("%d por atender" % ready_for_checkin.size(), ready_for_checkin.size() > 0)
	zones["zona_buffer"].set_status("%d de paseo" % en_paseo_count, false)
	stats_changed.emit({
		"en_fila": arrival_queue.size(),
		"en_transito": traveling_count,
		"estacionados": occupied,
		"capacidad_visual": parking_spots.size(),
		"capacidad_total": 40,
		"por_atender": ready_for_checkin.size(),
		"en_estancia": en_estancia_count,
		"solicitados": solicitado_queue.size(),
		"en_paseo": en_paseo_count,
		"atendidos": total_atendidos,
	})
