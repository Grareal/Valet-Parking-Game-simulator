extends CanvasLayer
class_name HUD2D

const MAX_LOG_LINES := 8

@export var game_manager_path: NodePath

@onready var game_manager = get_node(game_manager_path)
@onready var stats_label: Label = $StatsPanel/MarginContainer/VBoxContainer/StatsLabel
@onready var log_label: Label = $LogPanel/MarginContainer/LogLabel
@onready var dispatch_label: Label = $DispatchPanel/MarginContainer/VBoxContainer/DispatchLabel
@onready var salida_button: Button = $DispatchPanel/MarginContainer/VBoxContainer/HBoxContainer/SalidaButton
@onready var paseo_button: Button = $DispatchPanel/MarginContainer/VBoxContainer/HBoxContainer/PaseoButton

var log_lines: Array = []

func _ready() -> void:
	game_manager.stats_changed.connect(_on_stats_changed)
	game_manager.log_event.connect(_on_log_event)
	salida_button.pressed.connect(game_manager.dispatch_salida)
	paseo_button.pressed.connect(game_manager.dispatch_paseo)

func _on_stats_changed(stats: Dictionary) -> void:
	stats_label.text = "En fila (llegada): %d\nEn transito: %d\nEstacionados: %d/%d visibles (cap. real %d)\nPor atender en cabina: %d\nEn estancia: %d\nEn paseo: %d\nAtendidos en total: %d" % [
		stats["en_fila"], stats["en_transito"], stats["estacionados"], stats["capacidad_visual"],
		stats["capacidad_total"], stats["por_atender"], stats["en_estancia"], stats["en_paseo"],
		stats["atendidos"],
	]
	dispatch_label.text = "Esperando despacho: %d" % stats["solicitados"]

func _on_log_event(text: String) -> void:
	log_lines.append(text)
	if log_lines.size() > MAX_LOG_LINES:
		log_lines.pop_front()
	log_label.text = "\n".join(log_lines)
