extends RefCounted
class_name MapData

const WORLD_SIZE := Vector2(1920, 1080)

const ZONES := [
	{
		"id": "zona_llegada",
		"nombre": "Lobby Central - Llegada de autos",
		"tipo": "drop_off",
		"color_referencia": "rojo",
		"puntos": [
			Vector2(300, 870), Vector2(430, 840), Vector2(520, 880), Vector2(540, 950),
			Vector2(470, 1010), Vector2(330, 1000), Vector2(280, 940),
		],
		"centro": Vector2(405, 925),
	},
	{
		"id": "zona_registro_lobby",
		"nombre": "Lobby Central - Registro de llave",
		"tipo": "registro",
		"color_referencia": "azul",
		"puntos": [
			Vector2(330, 760), Vector2(400, 740), Vector2(460, 765), Vector2(470, 820),
			Vector2(410, 845), Vector2(340, 825),
		],
		"centro": Vector2(400, 790),
		"accion_juego": "registrar_entrada",
	},
	{
		"id": "estacionamiento_remoto",
		"nombre": "Estacionamiento remoto",
		"tipo": "parking",
		"color_referencia": "verde",
		"puntos": [
			Vector2(980, 280), Vector2(1280, 270), Vector2(1340, 330), Vector2(1330, 560),
			Vector2(1290, 700), Vector2(1100, 760), Vector2(1010, 700), Vector2(960, 500),
			Vector2(950, 350),
		],
		"centro": Vector2(1150, 500),
		"capacidad_sugerida": 40,
	},
	{
		"id": "zona_registro_remoto",
		"nombre": "Cabina operadora - Estacionamiento remoto",
		"tipo": "registro",
		"color_referencia": "azul",
		"puntos": [
			Vector2(1380, 780), Vector2(1440, 770), Vector2(1480, 810), Vector2(1470, 860),
			Vector2(1410, 870), Vector2(1370, 830),
		],
		"centro": Vector2(1425, 820),
		"accion_juego": "actualizar_estatus_estancia",
	},
	{
		"id": "zona_buffer",
		"nombre": "Buffer - Zona de paseo",
		"tipo": "buffer",
		"color_referencia": "morado",
		"descripcion": "Coordenadas estimadas (no venian en el mapa original): zona cercana al lobby donde el auto espera cuando el huesped sale de paseo y va a regresar.",
		"puntos": [
			Vector2(650, 775), Vector2(715, 810), Vector2(715, 890), Vector2(650, 925),
			Vector2(585, 890), Vector2(585, 810),
		],
		"centro": Vector2(650, 850),
	},
]

const RUTA_VALET := [
	Vector2(400, 770), Vector2(410, 700), Vector2(420, 600), Vector2(440, 480),
	Vector2(480, 380), Vector2(540, 300), Vector2(600, 230), Vector2(650, 150),
	Vector2(700, 90), Vector2(800, 60), Vector2(920, 70), Vector2(1050, 120),
	Vector2(1180, 190), Vector2(1280, 260),
]

const RUTA_RETORNO := [
	Vector2(1290, 700), Vector2(1340, 740), Vector2(1380, 780),
]

# Coordenadas estimadas (no venian en el mapa original): conecta el inicio
# de RUTA_VALET (cerca del lobby) con el centro de zona_buffer.
const RUTA_BUFFER := [
	Vector2(430, 760), Vector2(520, 780), Vector2(600, 820), Vector2(650, 850),
]

const ROAD_WIDTH := 26.0

const BUILDINGS := [
	{"rect": Rect2(130, 580, 560, 160), "height": 46.0, "roof_color": Color(0.93, 0.87, 0.75, 1), "estilo": "dos_aguas"},
	{"rect": Rect2(1350, 700, 160, 55), "height": 30.0, "roof_color": Color(0.85, 0.7, 0.4, 1), "estilo": "plano"},
]

# Decoracion ambiental (palmeras, arbustos, fuente). Coordenadas estimadas,
# elegidas para no cruzar zonas ni rutas existentes.
const DECOR := [
	{"tipo": "palmera", "pos": Vector2(120, 200), "escala": 1.0},
	{"tipo": "palmera", "pos": Vector2(1780, 220), "escala": 1.15},
	{"tipo": "palmera", "pos": Vector2(1800, 980), "escala": 0.9},
	{"tipo": "palmera", "pos": Vector2(80, 1000), "escala": 1.0},
	{"tipo": "palmera", "pos": Vector2(900, 950), "escala": 0.9},
	{"tipo": "palmera", "pos": Vector2(1550, 950), "escala": 1.05},
	{"tipo": "palmera", "pos": Vector2(1700, 550), "escala": 0.95},
	{"tipo": "arbusto", "pos": Vector2(750, 630), "escala": 1.0},
	{"tipo": "arbusto", "pos": Vector2(830, 610), "escala": 0.8},
	{"tipo": "arbusto", "pos": Vector2(250, 630), "escala": 1.0},
	{"tipo": "arbusto", "pos": Vector2(820, 920), "escala": 0.9},
	{"tipo": "fuente", "pos": Vector2(195, 800), "escala": 1.0},
]

const FLUJO := [
	{"paso": 1, "zona": "zona_llegada", "evento": "Huesped llega y deja el auto"},
	{"paso": 2, "zona": "zona_registro_lobby", "evento": "Valet toma llave y registra datos del auto y huesped"},
	{"paso": 3, "ruta": "ruta_lobby_a_remoto", "evento": "Valet conduce el auto hasta el estacionamiento remoto"},
	{"paso": 4, "zona": "estacionamiento_remoto", "evento": "Auto se estaciona en su lugar"},
	{"paso": 5, "ruta": "ruta_remoto_a_registro_remoto", "evento": "Valet lleva la llave a la cabina"},
	{"paso": 6, "zona": "zona_registro_remoto", "evento": "Se entrega llave a operadora y se actualiza estatus a 'en estancia'"},
]

static func zone_color(tipo: String) -> Color:
	match tipo:
		"drop_off":
			return Color(0.82, 0.35, 0.28, 0.4)
		"registro":
			return Color(0.25, 0.5, 0.8, 0.4)
		"parking":
			return Color(0.35, 0.65, 0.4, 0.35)
		"buffer":
			return Color(0.55, 0.3, 0.7, 0.4)
	return Color(0.7, 0.7, 0.7, 0.4)
