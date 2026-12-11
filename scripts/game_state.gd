extends Node
## GameState — puerto 1:1 del objeto "GameLogic" del prototipo HTML/JS.
## Mismos datos (PIECE_TYPES, DRIVER_SIZES, UPGRADES_DEF, PHASES) y mismas
## funciones (compute_stats, build_cost_for, can_build, buy_upgrade,
## craft_piece, tick_passive) que en la versión web. La capa de render
## (scripts/world_builder.gd, scripts/player.gd, scenes/ui.tscn) solo lee
## este estado; nunca le toca los números directamente salvo por estas
## funciones públicas.

signal state_changed
signal model_built(model: Dictionary)
signal piece_crafted(id: String)
signal achievement_unlocked(id: String)
signal upgrade_bought(idx: int)
signal reform_bought(id: String)
signal offline_progress(seconds: float)
signal salvage_arrived(waiting: int)
signal job_started(station: String, job: Dictionary)
signal job_finished(station: String, job: Dictionary)
signal appliance_fixed(appliance_id: String)
signal tool_bought(tool_id: String)
signal tool_equipped(tool_id: String)

const PIECE_TYPES := {
	"conos":   {"name": "Conos",   "icon": "cone", "cap": 16, "regen": 0.03},
	"imanes":  {"name": "Imanes",  "icon": "magnet", "cap": 16, "regen": 0.03},
	"bobinas": {"name": "Bobinas", "icon": "coil", "cap": 16, "regen": 0.03},
	"paneles": {"name": "Paneles", "icon": "panel", "cap": 10, "regen": 0.015},
}
const PIECE_ORDER := ["imanes", "conos", "bobinas", "paneles"]

const DRIVER_SIZES := [
	{"id": "2",   "label": "2\"",   "minVol": 0.4, "factor": 0.15, "minPhase": 0},
	{"id": "4",   "label": "4\"",   "minVol": 1.0, "factor": 0.30, "minPhase": 0},
	{"id": "6.5", "label": "6.5\"", "minVol": 3.0, "factor": 0.50, "minPhase": 1},
	{"id": "8",   "label": "8\"",   "minVol": 6.0, "factor": 0.65, "minPhase": 1},
	{"id": "10",  "label": "10\"",  "minVol": 12.0, "factor": 0.80, "minPhase": 2},
	{"id": "12",  "label": "12\"",  "minVol": 22.0, "factor": 0.95, "minPhase": 3},
	{"id": "15",  "label": "15\"",  "minVol": 40.0, "factor": 1.10, "minPhase": 4},
	{"id": "18",  "label": "18\"",  "minVol": 70.0, "factor": 1.30, "minPhase": 5},
	{"id": "21",  "label": "21\"",  "minVol": 110.0, "factor": 1.50, "minPhase": 6},
	{"id": "24",  "label": "24\"",  "minVol": 160.0, "factor": 1.70, "minPhase": 7},
]

const MATERIAL_FACTOR := {"carton": 0.4, "mdf": 0.75, "contrachapado": 0.9, "carbono": 1.15}
const MATERIAL_COST := {"carton": 1.0, "mdf": 2.2, "contrachapado": 4.0, "carbono": 9.0}
const BOXTYPE_BASS := {"sellada": 0.75, "bassreflex": 1.15, "bandpass": 1.3}
const BOXTYPE_PURE := {"sellada": 1.1, "bassreflex": 0.95, "bandpass": 0.8}

const BOX_LABELS := {"sellada": "Sellada", "bassreflex": "Bass-reflex", "bandpass": "Bandpass"}
const MATERIAL_LABELS := {"carton": "Cartón", "mdf": "MDF", "contrachapado": "Contrachapado", "carbono": "Fibra de carbono"}

const PHASES := [
	{"min": 0,      "name": "Fase 0 · Radio de bolsillo"},
	{"min": 500,    "name": "Fase 1 · Radio FM/Bluetooth"},
	{"min": 5000,   "name": "Fase 2 · Altavoz portátil"},
	{"min": 30000,  "name": "Fase 3 · Monitor de estudio"},
	{"min": 150000, "name": "Fase 4 · Torre de coche"},
	{"min": 800000, "name": "Fase 5 · Subwoofer de competición"},
	{"min": 4000000,   "name": "Fase 6 · Equipo de directo"},
	{"min": 20000000,  "name": "Fase 7 · Line array de gira"},
	{"min": 120000000, "name": "Fase 8 · Muro de estadio"},
]

## Costes ×30 y crecimiento +0.08 respecto a la versión inicial: medido con tools/soak.gd
## (bot a 2 giros/s) el final llega a las ~18 h en vez de a las 1,6 h.
const UPGRADES_DEF := [
	{"id": "solder", "name": "Dinamo reforzada",   "desc": "+1 W por giro de manivela", "baseCost": 90,   "costMult": 1.23, "type": "click",   "amount": 1.0,  "minPhase": 0},
	{"id": "arm",    "name": "Brazo robótico",     "desc": "+0.5 W/s automático",       "baseCost": 540,   "costMult": 1.24, "type": "passive", "amount": 0.5,  "minPhase": 0},
	{"id": "smd",    "name": "Estación SMD",       "desc": "+3 W/s automático",         "baseCost": 7800,  "costMult": 1.25, "type": "passive", "amount": 3.0,  "minPhase": 1},
	{"id": "coils",  "name": "Bobinas de calidad", "desc": "+12 W/s automático",        "baseCost": 39000, "costMult": 1.26, "type": "passive", "amount": 12.0, "minPhase": 2},
	{"id": "press",  "name": "Prensa de conos",    "desc": "+4 W por giro de manivela", "baseCost": 96000, "costMult": 1.24, "type": "click",   "amount": 4.0,  "minPhase": 2},
	{"id": "cnc",    "name": "Fresadora CNC",      "desc": "+60 W/s automático",        "baseCost": 270000, "costMult": 1.26, "type": "passive", "amount": 60.0, "minPhase": 3},
	{"id": "winder", "name": "Bobinadora automática", "desc": "+20 W por giro de manivela", "baseCost": 720000, "costMult": 1.25, "type": "click", "amount": 20.0, "minPhase": 3},
	{"id": "line",   "name": "Línea de montaje",   "desc": "+300 W/s automático",       "baseCost": 1800000, "costMult": 1.27, "type": "passive", "amount": 300.0, "minPhase": 4},
	{"id": "anecoic","name": "Cámara anecoica",    "desc": "+1.5 kW/s automático",      "baseCost": 9600000, "costMult": 1.27, "type": "passive", "amount": 1500.0, "minPhase": 4},
	{"id": "foundry","name": "Fundición de imanes", "desc": "+120 W por giro de manivela", "baseCost": 27000000, "costMult": 1.26, "type": "click", "amount": 120.0, "minPhase": 5},
	{"id": "cell",   "name": "Celda robotizada",   "desc": "+8 kW/s automático",        "baseCost": 54000000, "costMult": 1.28, "type": "passive", "amount": 8000.0, "minPhase": 5},
	{"id": "plant",  "name": "Planta de montaje",  "desc": "+45 kW/s automático",       "baseCost": 330000000, "costMult": 1.28, "type": "passive", "amount": 45000.0, "minPhase": 6},
	{"id": "tour",   "name": "Taller de gira",     "desc": "+250 kW/s automático",      "baseCost": 1950000000, "costMult": 1.28, "type": "passive", "amount": 250000.0, "minPhase": 7},
	{"id": "factory","name": "Fábrica propia",     "desc": "+1.5 MW/s automático",      "baseCost": 12000000000, "costMult": 1.29, "type": "passive", "amount": 1500000.0, "minPhase": 8},
]

const REFORMS_DEF := [
	{"id": "paredes",     "name": "Pintar y limpiar paredes", "cost": 40.0, "bonus": 0.05, "desc": "+5% W/s (clientes ven un taller limpio)"},
	{"id": "estanterias", "name": "Limpiar estanterías",      "cost": 60.0, "bonus": 0.05, "desc": "+5% W/s (piezas a mano, stock ordenado)"},
	{"id": "banco",       "name": "Reparar y ordenar banco",  "cost": 90.0, "bonus": 0.10, "desc": "+10% W/s (mesa de soldadura operativa)"},
	{"id": "suelo",       "name": "Barrer el taller",         "cost": 25.0, "bonus": 0.03, "desc": "+3% W/s (menos polvo en los conectores)"},
]

## Cada reforma cuesta más según avanza la fase: el taller crece y las obras también.
const REFORM_PHASE_SCALE := 2.0

## Logros: se comprueban con el estado actual; cada uno se desbloquea una vez.
## Papeles del dueño anterior del taller, en la guantera de la furgoneta
## (DISENO_TALLER.md / PENDIENTE.md sección B — "por donde entraría
## cualquier hilo narrativo"). Solo texto, sin ningún efecto de juego.
const GLOVEBOX_NOTES := [
	"Factura de un \"lote de prueba\" del desguace — pagada antes de tiempo,\ncon la letra nerviosa de alguien que no podía permitírselo.",
	"Una lista de encargos tachados uno a uno, menos el último:\n\"altavoces para la boda de mi hija\". Ese no tiene tachón.",
	"Un recibo de la ferretería, dado la vuelta: en el dorso, a mano,\n\"si esto no funciona este trimestre, cierro\".",
	"Una postal sin enviar: \"el taller va bien, no te preocupes\".\nEl matasellos de destino nunca se rellenó.",
	"Las llaves de un candado que ya no está en ninguna puerta de este\ntaller. Nadie ha preguntado por ellas.",
]
var glovebox_read: int = 0


func next_glovebox_note() -> String:
	var note: String = GLOVEBOX_NOTES[min(glovebox_read, GLOVEBOX_NOTES.size() - 1)]
	if glovebox_read < GLOVEBOX_NOTES.size() - 1:
		glovebox_read += 1
	return note


const ACHIEVEMENTS_DEF := [
	{"id": "primer_toque", "name": "Primera chispa", "desc": "Toca la dinamo por primera vez"},
	{"id": "mil_w", "name": "Mil vatios", "desc": "Acumula 1 000 W en total"},
	{"id": "primera_mejora", "name": "Herramienta nueva", "desc": "Compra una mejora"},
	{"id": "fase_1", "name": "De bolsillo a FM", "desc": "Llega a la fase 1"},
	{"id": "fase_3", "name": "Monitor de estudio", "desc": "Llega a la fase 3"},
	{"id": "primer_altavoz", "name": "Primer altavoz", "desc": "Fabrica tu primer altavoz"},
	{"id": "diez_altavoces", "name": "Pedido grande", "desc": "Fabrica 10 altavoces"},
	{"id": "reforma_total", "name": "Taller como nuevo", "desc": "Completa las 4 reformas"},
	{"id": "fase_6", "name": "Sonido de directo", "desc": "Llega a la fase 6"},
	{"id": "todas_mejoras", "name": "Banco completo", "desc": "Compra todas las mejoras al menos una vez"},
]
var achievements: Dictionary = {}

## Ajustes de usuario (no forman parte de la partida): van en su propio fichero
const SETTINGS_PATH := "user://decibel_tycoon_settings.cfg"
var settings: Dictionary = {"sens": 1.0, "volume": 0.8, "music": 0.5, "invertY": false, "fov": 75.0, "uiScale": 1.0}


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	settings["sens"] = float(cf.get_value("ajustes", "sens", 1.0))
	settings["volume"] = float(cf.get_value("ajustes", "volume", 0.8))
	settings["music"] = float(cf.get_value("ajustes", "music", 0.5))
	settings["invertY"] = bool(cf.get_value("ajustes", "invertY", false))
	settings["fov"] = float(cf.get_value("ajustes", "fov", 75.0))
	settings["uiScale"] = float(cf.get_value("ajustes", "uiScale", 1.0))


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ajustes", "sens", settings["sens"])
	cf.set_value("ajustes", "volume", settings["volume"])
	cf.set_value("ajustes", "music", settings["music"])
	cf.set_value("ajustes", "invertY", settings["invertY"])
	cf.set_value("ajustes", "fov", settings["fov"])
	cf.set_value("ajustes", "uiScale", settings["uiScale"])
	cf.save(SETTINGS_PATH)


## Borra la partida y deja el estado de nuevo; la escena se recarga desde main.
func reset_progress() -> void:
	_fresh_state()
	save_game()

const PIECE_CRAFT_BATCH := 4

const SAVE_PATH := "user://decibel_tycoon_save.json"
const MAX_OFFLINE_SEC := 12.0 * 3600.0

var watts: float = 0.0
var rep: float = 0.0
var click_value: float = 1.0
var watts_per_sec: float = 0.0
var total_earned: float = 0.0
var upgrades: Array = []
var pieces: Dictionary = {"conos": 0.0, "imanes": 0.0, "bobinas": 0.0, "paneles": 0.0}
var models: Array = []
var reforms_done: Dictionary = {}
## Guía de inicio: secuencia de pasos de tutorial
var guide_step: int = 0
const GUIDE_TEXTS := [
	"🎮 Usa WASD para moverte y el ratón para mirar. Acércate a la dinamo →",
	"⚡ Acércate a la dinamo de la estantería y pulsa E para interactuar",
	"✨ ¡Bien! Generaste W. Ahora abre el menú presionando TAB",
	"🛒 Sigue girando la manivela y compra tu primera mejora en Mejorar (la Dinamo reforzada cuesta 90 W)",
	"✓ Excelente. Ahora ve a la mesa de diseño (el escritorio)",
	"📐 Presiona E en la mesa para abrir el editor y diseña tu primer altavoz",
	"🎵 Presiona 'Forjar' para fabricar. ¡Ahora eres un tycoon de audio!",
	"🔧 Ve al desguace (patio) y abre su caja de herramientas: equipan el puesto y cada una ayuda distinto. La zona de hallazgos (600 W) y la cabina de escucha (1500 W) se abren al usarlas por primera vez",
	"🎧 Cuando tengas un altavoz, llévalo a la cabina de escucha para medirlo y afinar sus estadísticas",
	"🏭 Y la línea de montaje (12000 W al usarla por primera vez) fabrica en serie un modelo ya diseñado, sin volver a la mesa",
]

## ---------------- Tiempo de taller ----------------
## Los trabajos de un puesto tardan. La unidad de tiempo de taller son 20 s
## reales; una herramienta podrá bajarla al encargar el trabajo, pero lo que
## se guarda son segundos, para que cambiar de herramienta no altere lo que
## ya está en marcha.
const WORK_UNIT_SEC := 20.0
## Puestos que pueden tener un trabajo en curso. Uno a la vez cada uno: un
## puesto ocupado no acepta otra orden, que es lo que hace que el espacio y
## el nivel del puesto importen.
const STATIONS := ["mesa", "desguace", "proyectos", "linea", "escucha"]

## ---------------- Rarezas (docs/DISENO_COMPONENTES.md, apartado 2) ----------------
## Cinco niveles compartidos por toda la materia prima del taller: multiplican
## precio y calidad, y son el color con el que se pinta cada aparato hallado.
## El color es el mismo en todo el juego (mundo 3D y UI), de ahí que viva aquí
## y no en ui_theme.gd o world_builder.gd por separado.
const RARITY_DEF := [
	{"id": "comun",    "name": "Común",    "color": Color8(0xb8, 0xbd, 0xcc)},
	{"id": "buena",    "name": "Buena",    "color": Color8(0x4a, 0xde, 0x80)},
	{"id": "fina",     "name": "Fina",     "color": Color8(0x3e, 0xc1, 0xff)},
	{"id": "prime",    "name": "Prime",    "color": Color8(0xff, 0xb0, 0x20)},
	{"id": "reliquia", "name": "Reliquia", "color": Color8(0xe0, 0x4a, 0xe8)},
]

func rarity_def(id: String) -> Dictionary:
	for r in RARITY_DEF:
		if r["id"] == id:
			return r
	return RARITY_DEF[0]


## ---------------- Aparatos hallados (DISENO_COMPONENTES.md, 4 ter) ----------------
## Fijos en el escenario, uno por partida, con su rareza pintada en el borde.
## Se rellenan ranura a ranura con piezas del taller; al completarse sueltan
## reputación y piezas extra, y desaparecen del escenario.
const FOUND_APPLIANCES := [
	{"id": "radio1",  "kind": "radio",   "rarity": "comun",    "name": "Radio de cocina"},
	{"id": "cascos1", "kind": "cascos",  "rarity": "comun",    "name": "Cascos rotos"},
	{"id": "tele1",   "kind": "tele",    "rarity": "buena",    "name": "Tele de tubo"},
	{"id": "puerta1", "kind": "puerta",  "rarity": "buena",    "name": "Puerta de coche"},
	{"id": "mueble1", "kind": "mueble",  "rarity": "fina",     "name": "Mueble de salón"},
	{"id": "ampli1",  "kind": "ampli",   "rarity": "fina",     "name": "Amplificador quemado"},
	{"id": "bafle1",  "kind": "bafle",   "rarity": "prime",    "name": "Bafle de PA reventado"},
	{"id": "cabina1", "kind": "cabina",  "rarity": "reliquia", "name": "Equipo de cabina de directo"},
]

## Ranuras de cada aparato hallado: qué pieza y cuántas le faltan para
## repararse. Versión simplificada de docs/DISENO_COMPONENTES.md §4ter (que
## pide 8 familias con inventario por rareza, aún no construido): usa las 4
## piezas de hoy y escala cantidad/recompensa con la rareza del aparato, no
## con la rareza de la pieza metida.
const APPLIANCE_SLOTS := {
	"radio1":  {"conos": 1, "imanes": 1},
	"cascos1": {"bobinas": 1, "imanes": 1},
	"tele1":   {"imanes": 2, "paneles": 1},
	"puerta1": {"conos": 2, "bobinas": 1},
	"mueble1": {"paneles": 3},
	"ampli1":  {"paneles": 1, "bobinas": 1, "conos": 1},
	"bafle1":  {"conos": 2, "imanes": 2, "bobinas": 1},
	"cabina1": {"conos": 2, "imanes": 2, "bobinas": 2, "paneles": 2},
}
const APPLIANCE_REP_REWARD := {"comun": 2.0, "buena": 5.0, "fina": 12.0, "prime": 30.0, "reliquia": 80.0}
const APPLIANCE_PIECE_REWARD := {"comun": 1, "buena": 2, "fina": 3, "prime": 4, "reliquia": 6}

## {appliance_id: {piece_kind: unidades ya metidas}}
var appliance_fill: Dictionary = {}
## {appliance_id: true} una vez reparado
var appliance_repaired: Dictionary = {}


func appliance_def(id: String) -> Dictionary:
	for a in FOUND_APPLIANCES:
		if a["id"] == id:
			return a
	return {}


func appliance_slots(id: String) -> Dictionary:
	return APPLIANCE_SLOTS.get(id, {})


func appliance_filled(id: String) -> Dictionary:
	return appliance_fill.get(id, {})


## Mete una unidad de "piece_kind" en una ranura libre del aparato. Cobra la
## pieza al meterla, no al completar: así una reparación a medias no se
## puede deshacer para recuperarla.
func fill_appliance_slot(id: String, piece_kind: String) -> bool:
	if bool(appliance_repaired.get(id, false)):
		return false
	var slots: Dictionary = appliance_slots(id)
	if not slots.has(piece_kind):
		return false
	var filled: Dictionary = appliance_fill.get(id, {}).duplicate()
	var have: int = int(filled.get(piece_kind, 0))
	if have >= int(slots[piece_kind]):
		return false
	if pieces[piece_kind] < 1.0:
		return false
	pieces[piece_kind] -= 1.0
	filled[piece_kind] = have + 1
	appliance_fill[id] = filled

	var done := true
	for k in slots:
		if int(filled.get(k, 0)) < int(slots[k]):
			done = false
			break
	if done:
		appliance_repaired[id] = true
		var rarity: String = String(appliance_def(id).get("rarity", "comun"))
		rep += float(APPLIANCE_REP_REWARD.get(rarity, 2.0))
		# la recompensa en piezas va a lo que más falta, igual que un lote
		# de desguace: nunca se desperdicia en algo ya al tope
		var bonus: int = int(APPLIANCE_PIECE_REWARD.get(rarity, 1))
		for i in bonus:
			var best := ""
			var best_room := 0.0
			for k in PIECE_ORDER:
				var room: float = float(PIECE_TYPES[k]["cap"]) - pieces[k]
				if room > best_room:
					best = k
					best_room = room
			if best == "":
				break
			pieces[best] += 1.0
		appliance_fixed.emit(id)
	state_changed.emit()
	return true

## Tiempo (unidades de taller) que tarda medir un modelo en la cabina de escucha.
const MEASURE_TIME := 3.0

## puesto -> {kind, data, left, total}; "left" y "total" en segundos.
var jobs: Dictionary = {}

## ---------------- Desguace ----------------
## Lotes de aparatos viejos que llegan al contenedor del patio. Llega el mejor
## lote que permita la fase: el taller recibe lo que la clientela trae, y esa
## clientela mejora con el nombre del taller.
const SALVAGE_LOTS := [
	{"id": "radio",   "name": "Radio de cocina",   "minPhase": 0, "units": 1.0, "min": 2, "max": 4},
	{"id": "coche",   "name": "Equipo de coche",   "minPhase": 2, "units": 2.0, "min": 4, "max": 7},
	{"id": "monitor", "name": "Monitor de estudio", "minPhase": 4, "units": 3.0, "min": 6, "max": 10},
	{"id": "cabina",  "name": "Cabina de directo", "minPhase": 6, "units": 4.0, "min": 10, "max": 16},
]
## Cada cuánto llega un lote y cuántos se acumulan sin recoger: con tope, irse
## no se castiga, pero tampoco renta dejarlo días.
const SALVAGE_EVERY_SEC := 90.0
const SALVAGE_MAX_WAITING := 3

## Proyectos de pieza: coste (W) y tiempo (unidades taller) para mejorar componentes
const PIECE_PROJECTS := {
	"conos":   {"cost": 12.0, "time": 2.0},
	"imanes":  {"cost": 15.0, "time": 2.0},
	"bobinas": {"cost": 12.0, "time": 2.0},
	"paneles": {"cost": 9.0, "time": 2.0},
}

## Herramientas por puesto: nombre, dónde se encuentran, efecto y su
## descripción corta (la enseña la hoja "Herramientas"; ver aplicación de
## cada "effect" en _station_has_effect / apply_tool_effects / _grant_salvage
## / start_project)
## "cost" es un primer ajuste de equilibrio (orientado a las fases en que
## cada herramienta empieza a importar); se ajusta sin tocar nada más.
const TOOLS := {
	"destornillador": {"name": "Destornillador de carraca", "station": "desguace", "effect": "extra_piece", "desc": "+1 pieza por lote desguazado", "cost": 150.0},
	"pistola_calor":  {"name": "Pistola de calor", "station": "desguace", "effect": "save_borde", "desc": "-20% tiempo de desguace", "cost": 250.0},
	"iman":           {"name": "Imán de clasificar", "station": "desguace", "effect": "see_rarity", "desc": "siempre el máximo del lote, nunca el peor tiro", "cost": 600.0},
	"calibre":        {"name": "Calibre", "station": "proyectos", "effect": "cost_down", "desc": "-20% coste W de los proyectos de pieza", "cost": 400.0},
	"bobinadora":     {"name": "Bobinadora de mano", "station": "proyectos", "effect": "bobina_fast", "desc": "-50% tiempo de proyecto de bobinas", "cost": 1200.0},
	"prensa":         {"name": "Prensa de conos", "station": "proyectos", "effect": "cono_fast", "desc": "-50% tiempo de proyecto de conos", "cost": 1200.0},
	"sierra_banco":   {"name": "Sierra de banco", "station": "mesa", "effect": "unlock_thick", "desc": "desbloquea grosor de pared > 20 mm", "cost": 8000.0},
	"fresadora":      {"name": "Fresadora", "station": "mesa", "effect": "unlock_material", "desc": "desbloquea contrachapado y fibra de carbono", "cost": 15000.0},
	"microfono":      {"name": "Micrófono de medida", "station": "escucha", "effect": "margin_low", "desc": "margen de medida ±15% → ±4%", "cost": 5000.0},
	"camara_anecoica": {"name": "Cámara anecoica", "station": "escucha", "effect": "margin_zero", "desc": "margen de medida a 0% y +10% reputación por modelo", "cost": 40000.0},
}

## Almacena herramientas por puesto: {station: [tool_id, tool_id, ...]}
var tools_in_station: Dictionary = {}

## Herramientas ya compradas (una vez comprada, equipar/desequipar es libre)
var tools_bought: Dictionary = {}

## Puestos que cuestan abrir (antes estaban usables desde el minuto 1, lo que
## saltaba la progresión). Mismo patrón que las herramientas: se compran al usarlos.
const STATION_UNLOCKS := {
	"aparatos": {"name": "Zona de hallazgos", "cost": 600.0},
	"escucha": {"name": "Cabina de escucha", "cost": 1500.0},
	"linea": {"name": "Línea de montaje", "cost": 12000.0},
}
var stations_bought: Dictionary = {}


func station_unlocked(id: String) -> bool:
	return bool(stations_bought.get(id, false))


## Compra el puesto si aún no lo es. true si ya queda abierto.
func unlock_station(id: String) -> bool:
	if station_unlocked(id):
		return true
	if not STATION_UNLOCKS.has(id):
		return true
	var cost: float = float(STATION_UNLOCKS[id]["cost"])
	if watts < cost:
		return false
	watts -= cost
	stations_bought[id] = true
	state_changed.emit()
	return true

var salvage_waiting: int = 0
var _salvage_t: float = 0.0

var _last_save_unix: int = 0


func _ready() -> void:
	_fresh_state()
	load_game()
	load_settings()
	check_achievements(true)
	state_changed.connect(func(): check_achievements())


func _fresh_state() -> void:
	watts = 0.0
	rep = 0.0
	click_value = 1.0
	watts_per_sec = 0.0
	total_earned = 0.0
	upgrades = []
	for u in UPGRADES_DEF:
		var d: Dictionary = u.duplicate(true)
		d["level"] = 0
		upgrades.append(d)
	pieces = {"conos": 0.0, "imanes": 0.0, "bobinas": 0.0, "paneles": 0.0}
	models = []
	reforms_done = {}
	guide_step = 0
	achievements = {}
	jobs = {}
	salvage_waiting = 0
	_salvage_t = 0.0
	tools_in_station = {}
	for st in STATIONS:
		tools_in_station[st] = []
	tools_bought = {}
	series_auto = -1
	stations_bought = {}
	station_levels = {}
	glovebox_read = 0
	appliance_fill = {}
	appliance_repaired = {}


func _achievement_met(id: String) -> bool:
	match id:
		"primer_toque": return total_earned > 0.0
		"mil_w": return total_earned >= 1000.0
		"primera_mejora":
			for u in upgrades:
				if u["level"] > 0:
					return true
			return false
		"fase_1": return phase_index() >= 1
		"fase_3": return phase_index() >= 3
		"primer_altavoz": return models.size() >= 1
		"diez_altavoces": return models.size() >= 10
		"reforma_total": return reforms_done.size() >= REFORMS_DEF.size()
		"fase_6": return phase_index() >= 6
		"todas_mejoras":
			for u in upgrades:
				if u["level"] <= 0:
					return false
			return upgrades.size() > 0
	return false


## Desbloquea los logros cumplidos. Con "silent" (carga de partida) los marca
## sin avisar, para no soltar una cascada de avisos al abrir un guardado antiguo.
func check_achievements(silent: bool = false) -> void:
	for a in ACHIEVEMENTS_DEF:
		if achievements.get(a["id"], false):
			continue
		if _achievement_met(a["id"]):
			achievements[a["id"]] = true
			if not silent:
				achievement_unlocked.emit(a["id"])


func achievement_name(id: String) -> String:
	for a in ACHIEVEMENTS_DEF:
		if a["id"] == id:
			return a["name"]
	return id


func guide_advance(from_step: int) -> void:
	if guide_step == from_step:
		guide_step += 1
		state_changed.emit()


func guide_text() -> String:
	return "" if guide_step >= GUIDE_TEXTS.size() else GUIDE_TEXTS[guide_step]


## ---------------- Fases ----------------

func phase_index() -> int:
	var idx := 0
	for i in range(PHASES.size()):
		if total_earned >= PHASES[i]["min"]:
			idx = i
	return idx


func phase_name() -> String:
	return PHASES[phase_index()]["name"]


func unlocked_driver_sizes() -> Array:
	var ph := phase_index()
	var out := []
	for d in DRIVER_SIZES:
		if d["minPhase"] <= ph:
			out.append(d)
	return out


func max_drivers_for(liters: float, driver_size_id: String) -> int:
	var d := _driver_size_by_id(driver_size_id)
	return max(1, min(8, int(floor(liters / d["minVol"]))))


func _driver_size_by_id(driver_size_id: String) -> Dictionary:
	for d in DRIVER_SIZES:
		if d["id"] == driver_size_id:
			return d
	return DRIVER_SIZES[0]


## ---------------- Mejoras ----------------

func upgrade_cost(u: Dictionary) -> int:
	return int(ceil(u["baseCost"] * pow(u["costMult"], u["level"])))


func buy_upgrade(idx: int) -> bool:
	if idx < 0 or idx >= upgrades.size():
		return false
	var u: Dictionary = upgrades[idx]
	if u.get("minPhase", 0) > 0 and phase_index() < u["minPhase"]:
		return false
	var cost := upgrade_cost(u)
	if watts < cost:
		return false
	watts -= cost
	u["level"] += 1
	if u["type"] == "click":
		click_value += u["amount"]
	else:
		recompute_passive()
	upgrade_bought.emit(idx)
	state_changed.emit()
	return true


## El golpe de dinamo rinde más en fases altas: la misma manivela mueve más
## potencia cuando el taller produce monitores y torres, no radios de bolsillo.
const CLICK_PHASE_SCALE := 0.5

func click_gain() -> float:
	return click_value * (1.0 + CLICK_PHASE_SCALE * phase_index())


func reform_cost(id: String) -> int:
	for r in REFORMS_DEF:
		if r["id"] == id:
			return int(ceil(r["cost"] * (1.0 + REFORM_PHASE_SCALE * phase_index())))
	return 0


func buy_reform(id: String) -> bool:
	if reforms_done.get(id, false):
		return false
	var cost := reform_cost(id)
	if watts < cost:
		return false
	watts -= cost
	reforms_done[id] = true
	recompute_passive()
	reform_bought.emit(id)
	state_changed.emit()
	return true


func recompute_passive() -> void:
	var base := 0.0
	for u in upgrades:
		if u["type"] == "passive":
			base += u["amount"] * u["level"]
	var models_wps := 0.0
	for m in models:
		models_wps += m["wps"]
	# la reputación de marca mejora las ventas de lo que ya tienes
	# construido (+0.2%/punto, sin tope artificial pero con rendimiento
	# decreciente de facto porque cada punto de rep cuesta más que el
	# anterior vía rep_gain en build_model)
	var rep_mult: float = 1.0 + rep * 0.002
	var reform_mult := 1.0
	for r in REFORMS_DEF:
		if reforms_done.get(r["id"], false):
			reform_mult += r["bonus"]
	watts_per_sec = (base + models_wps) * rep_mult * reform_mult


## ---------------- Piezas ----------------

func craft_cost_for(_piece_id: String) -> int:
	return int(ceil(15.0 * (1.0 + phase_index() * 0.6)))


func craft_piece(piece_id: String) -> bool:
	if not PIECE_TYPES.has(piece_id):
		return false
	var def: Dictionary = PIECE_TYPES[piece_id]
	if pieces[piece_id] >= def["cap"]:
		return false
	var cost := craft_cost_for(piece_id)
	if watts < cost:
		return false
	watts -= cost
	pieces[piece_id] = min(def["cap"], pieces[piece_id] + PIECE_CRAFT_BATCH)
	piece_crafted.emit(piece_id)
	state_changed.emit()
	return true


## ---------------- Editor de caja ----------------

## cfg: {liters, thick, boxType, material, driverCount, driverSizeId}
func compute_stats(cfg: Dictionary) -> Dictionary:
	var mat_f: float = MATERIAL_FACTOR[cfg["material"]]
	var bass_type_f: float = BOXTYPE_BASS[cfg["boxType"]]
	var pure_type_f: float = BOXTYPE_PURE[cfg["boxType"]]
	var dsize := _driver_size_by_id(cfg["driverSizeId"])
	var driver_power: float = cfg["driverCount"] * dsize["factor"]

	var size_score: float = min(100.0, log(cfg["liters"] + 1.0) / log(500.0) * 100.0)
	var thick_score: float = min(100.0, (cfg["thick"] / 30.0) * 100.0)

	# acoplamiento driver/caja (Thiele-Small): cada tamaño de driver trae
	# un volumen mínimo recomendado (DRIVER_SIZES.minVol) para no
	# ahogarlo — caja de menos = sobreexcursión y distorsión — ni dejarlo
	# flotando en una caja de más — graves flojos y "boomy", Qtc
	# demasiado bajo. El punto dulce real cae algo por encima del
	# mínimo (bass-reflex típico), no justo en él.
	var vol_ratio: float = cfg["liters"] / max(0.05, dsize["minVol"] * cfg["driverCount"])
	var loading_quality: float = clampf(1.0 - absf(log(max(0.1, vol_ratio / 1.6))) * 0.55, 0.25, 1.0)

	var spl: float = min(100.0, driver_power * 18.0 * (0.6 + 0.4 * loading_quality) + size_score * 0.25 + thick_score * 0.1 + mat_f * 15.0)

	# ley de hierro de Hoffman: para un driver dado no se puede maximizar
	# a la vez extensión de graves, eficiencia y tamaño de caja. Una caja
	# más grande que el mínimo extiende el bajo (hasta un límite), pero
	# cuesta eficiencia — mover aire a baja frecuencia con la misma
	# potencia sale más caro cuanto más grande es el recinto.
	var bass: float = min(100.0, driver_power * 15.0 * bass_type_f * (0.5 + 0.5 * min(1.5, vol_ratio)) + size_score * 0.2)
	var eff: float = max(0.0, 100.0 - cfg["driverCount"] * 7.0 - cfg["thick"] / 2.0 + mat_f * 12.0 - maxf(0.0, vol_ratio - 1.6) * 10.0)

	# interferencia entre drivers (comb filtering/lobing en el cruce):
	# crece con la raíz del número de altavoces, no de forma lineal —
	# el segundo driver desalinea la fase mucho más que el quinto
	var interference_penalty: float = sqrt(maxf(0.0, cfg["driverCount"] - 1.0)) * 4.0
	var pure: float = min(100.0, mat_f * 55.0 + thick_score * 0.25 - spl * 0.12 - interference_penalty)
	pure = max(0.0, pure * pure_type_f * (0.5 + 0.5 * loading_quality))

	return {
		"spl": int(round(clampf(spl, 0.0, 100.0))),
		"bass": int(round(clampf(bass, 0.0, 100.0))),
		"pure": int(round(clampf(pure, 0.0, 100.0))),
		"eff": int(round(clampf(eff, 0.0, 100.0))),
	}


## Margen de error (±puntos) con el que la mesa enseña las estadísticas sin
## medir en la cabina de escucha. Se estrecha con el nivel de la cabina.
func margin_of_error() -> float:
	if _station_has_effect("escucha", "margin_zero"):
		return 0.0
	if _station_has_effect("escucha", "margin_low"):
		return 4.0
	return maxf(0.0, 15.0 - station_level("escucha") * 5.0)


## Rango [lo, hi] que ve el jugador para una estadística sin medir.
func stat_range(value: int) -> Array:
	var m: float = margin_of_error()
	return [maxi(0, int(round(value - m))), mini(100, int(round(value + m)))]


## Encarga medir un modelo construido en la cabina de escucha.
func start_measure(idx: int) -> bool:
	if idx < 0 or idx >= models.size():
		return false
	if bool(models[idx].get("measured", false)):
		return false
	if station_busy("escucha"):
		return false
	return start_job("escucha", "measure", MEASURE_TIME, {"idx": idx})


func build_cost_for(cfg: Dictionary) -> Dictionary:
	var watts_cost := int(ceil((20.0 + cfg["liters"] * 8.0 + cfg["thick"] * 3.0 + cfg["driverCount"] * 25.0) * float(MATERIAL_COST[cfg["material"]])))
	var paneles := int(ceil(1.0 + cfg["liters"] * 0.08 + cfg["driverCount"] * 0.3))
	return {
		"watts": watts_cost,
		"pieces": {
			"conos": cfg["driverCount"],
			"imanes": cfg["driverCount"],
			"bobinas": cfg["driverCount"],
			"paneles": paneles,
		},
	}


func can_build(cfg: Dictionary) -> Dictionary:
	var cost := build_cost_for(cfg)
	var missing := {}
	var ok: bool = watts >= cost["watts"]
	for k in cost["pieces"]:
		if pieces[k] < cost["pieces"][k]:
			ok = false
			missing[k] = cost["pieces"][k] - pieces[k]
	# sierra de banco / fresadora (mesa): sin ellas, el grosor y los
	# materiales que piden máquina quedan fuera de alcance, no solo caros
	var locked := ""
	if float(cfg["thick"]) > 20.0 and not _station_has_effect("mesa", "unlock_thick"):
		ok = false
		locked = "Grosor > 20 mm necesita la sierra de banco (mesa)"
	elif String(cfg["material"]) in ["contrachapado", "carbono"] and not _station_has_effect("mesa", "unlock_material"):
		ok = false
		locked = "Ese material necesita la fresadora (mesa)"
	return {"ok": ok, "cost": cost, "missing": missing, "locked": locked}


func build_model(cfg: Dictionary) -> Dictionary:
	var check := can_build(cfg)
	if not check["ok"]:
		return {}
	watts -= check["cost"]["watts"]
	for k in check["cost"]["pieces"]:
		pieces[k] -= check["cost"]["pieces"][k]
	return _finalize_build(cfg, false)


## Deshace un modelo fabricado (DISENO_COMPONENTES.md §4.4): devuelve el 60%
## de sus piezas, menos los paneles (la madera va cortada, no se recupera).
## El W/s que daba se pierde al salir de "models"; la reputación ya ganada
## no se toca, ni se devuelve ni se resta. Válvula de escape de un diseño
## fallido, no un reembolso completo.
func dismantle_model(idx: int) -> Dictionary:
	if idx < 0 or idx >= models.size():
		return {}
	# un "measure" en curso guarda el índice del modelo que mide: si otro se
	# desmonta mientras tanto, los índices se corren y al terminar marcaría
	# "medido" el modelo equivocado
	if station_busy("escucha"):
		return {}
	series_auto = -1
	var cfg: Dictionary = models[idx]["cfg"]
	var cost := build_cost_for(cfg)
	var refund := {}
	for k in cost["pieces"]:
		if k == "paneles":
			continue
		var n: int = int(floor(float(cost["pieces"][k]) * 0.6))
		if n > 0:
			pieces[k] = minf(float(PIECE_TYPES[k]["cap"]), pieces[k] + n)
			refund[k] = n
	models.remove_at(idx)
	recompute_passive()
	state_changed.emit()
	return refund


## Núcleo común a fabricar en la mesa y a una unidad de la línea de montaje:
## calcula estadísticas, W/s y reputación, y añade el modelo a la lista. El
## cobro de W y piezas lo hace quien llama, antes.
func _finalize_build(cfg: Dictionary, measured: bool) -> Dictionary:
	var stats := compute_stats(cfg)
	var avg: float = (stats["spl"] + stats["bass"] + stats["pure"] + stats["eff"]) / 4.0
	var wps: float = max(0.1, round(avg * (0.05 + cfg["liters"] * 0.01) * 10.0) / 10.0)
	# cada modelo construido es un "pedido" cumplido: la reputación crece
	# con la calidad y el tamaño del altavoz, como un cliente satisfecho
	# que corre la voz — y la reputación acumulada sube el ingreso pasivo
	# (recompute_passive), así que construir bien compensa con el tiempo,
	# no solo en el momento de la venta
	var rep_gain: float = (avg / 100.0) * (1.0 + cfg["liters"] * 0.02)
	if _station_has_effect("escucha", "margin_zero"):
		rep_gain *= 1.1
	rep += rep_gain
	var model := {
		"name": "%s · %s · %sL · %sx%s\"" % [cfg["boxLabel"], cfg["materialLabel"], cfg["liters"], cfg["driverCount"], cfg["driverSizeId"]],
		"wps": wps,
		"stats": stats,
		"repGain": rep_gain,
		"cfg": cfg,
		"measured": measured,
	}
	models.append(model)
	recompute_passive()
	model_built.emit(model)
	state_changed.emit()
	return model


## Tiempo (unidades de taller) que tarda la línea en repetir un modelo.
const SERIES_TIME := 4.0


## Encarga en la línea de montaje otra unidad de un modelo ya diseñado.
## Cobra W y piezas al pedirlo, igual que fabricar en la mesa: el puesto
## solo administra el tiempo.
func start_series(idx: int) -> bool:
	if idx < 0 or idx >= models.size():
		return false
	if station_busy("linea"):
		return false
	var cfg: Dictionary = models[idx]["cfg"]
	var check := can_build(cfg)
	if not check["ok"]:
		return false
	watts -= check["cost"]["watts"]
	for k in check["cost"]["pieces"]:
		pieces[k] -= check["cost"]["pieces"][k]
	state_changed.emit()
	return start_job("linea", "series", SERIES_TIME, {"cfg": cfg, "idx": idx})


## Serie automática: la línea repite sola el modelo marcado hasta que falten
## piezas o W (decisión de diseño: en vez de una cola de varios trabajos, el
## puesto reinicia el mismo; reutiliza la arquitectura de un trabajo por puesto).
var series_auto: int = -1
signal series_auto_stopped(idx: int)


func set_series_auto(idx: int) -> void:
	series_auto = idx
	if idx >= 0 and not station_busy("linea"):
		if not start_series(idx):
			series_auto = -1
			series_auto_stopped.emit(idx)
	state_changed.emit()


## ---------------- Economía pasiva ----------------

func gain_watts(n: float) -> void:
	watts += n
	total_earned += n
	state_changed.emit()


func tick_passive(dt_sec: float) -> void:
	tick_jobs(dt_sec)
	tick_salvage(dt_sec)
	if watts_per_sec > 0.0:
		watts += watts_per_sec * dt_sec
		total_earned += watts_per_sec * dt_sec
	for k in PIECE_TYPES:
		var def: Dictionary = PIECE_TYPES[k]
		pieces[k] = min(def["cap"], pieces[k] + def["regen"] * dt_sec)


## ---------------- Desguace ----------------

## El lote que toca ahora: el mejor que permita la fase.
func current_lot() -> Dictionary:
	var out: Dictionary = SALVAGE_LOTS[0]
	for l in SALVAGE_LOTS:
		if int(l["minPhase"]) <= phase_index():
			out = l
	return out


func lot_by_id(id: String) -> Dictionary:
	for l in SALVAGE_LOTS:
		if l["id"] == id:
			return l
	return SALVAGE_LOTS[0]


## Acumula lotes en el contenedor. Se llama desde tick_passive, así que la
## ausencia también los trae, hasta el tope.
func tick_salvage(dt_sec: float) -> void:
	if salvage_waiting >= SALVAGE_MAX_WAITING:
		_salvage_t = 0.0
		return
	_salvage_t += dt_sec
	while _salvage_t >= SALVAGE_EVERY_SEC and salvage_waiting < SALVAGE_MAX_WAITING:
		_salvage_t -= SALVAGE_EVERY_SEC
		salvage_waiting += 1
		salvage_arrived.emit(salvage_waiting)
	if salvage_waiting >= SALVAGE_MAX_WAITING:
		_salvage_t = 0.0


## Pone a desmontar un lote. Gasta el lote al encargarlo, no al terminarlo:
## así no se puede encargar dos veces el mismo.
func start_salvage() -> bool:
	if salvage_waiting <= 0 or station_busy("desguace"):
		return false
	var lot := current_lot()
	if not start_job("desguace", "salvage", float(lot["units"]), {"lot": String(lot["id"])}):
		return false
	salvage_waiting -= 1
	state_changed.emit()
	return true


## Reparte lo que da un lote entre las piezas, sin pasar del tope de cada una.
## Devuelve lo que de verdad ha entrado, que es lo que enseña el aviso.
func _grant_salvage(lot_id: String) -> Dictionary:
	var lot := lot_by_id(lot_id)
	# el imán de clasificar separa lo bueno antes de que se pierda entre la
	# chatarra: siempre el extremo alto del lote, nunca un tiro bajo
	var total: int = int(lot["max"]) if _station_has_effect("desguace", "see_rarity") else randi_range(int(lot["min"]), int(lot["max"]))
	# el destornillador de carraca desarma sin romper: una pieza más que no
	# se pierde al forzar el desmontaje
	if _station_has_effect("desguace", "extra_piece"):
		total += 1
	var got := {}
	for i in total:
		# empieza por donde más falta hace: la pieza más lejos de su tope
		var best := ""
		var best_room := 0.0
		for k in PIECE_ORDER:
			var room: float = float(PIECE_TYPES[k]["cap"]) - pieces[k]
			if room > best_room:
				best = k
				best_room = room
		if best == "":
			break
		pieces[best] += 1.0
		got[best] = int(got.get(best, 0)) + 1
	return got


## Encargar un proyecto de mejora de pieza (Común → Buena, etc.)
func start_project(piece_kind: String) -> bool:
	if not PIECE_PROJECTS.has(piece_kind):
		return false
	if station_busy("proyectos"):
		return false
	var cost: float = float(PIECE_PROJECTS[piece_kind]["cost"])
	# el calibre mide con precisión: menos material desperdiciado, menos W
	if _station_has_effect("proyectos", "cost_down"):
		cost *= 0.8
	var time: float = float(PIECE_PROJECTS[piece_kind]["time"])
	if watts < cost:
		return false
	gain_watts(-cost)
	if not start_job("proyectos", "project", time, {"kind": piece_kind}):
		return true  # Se gastó W pero no se pudo encargar (no debería pasar)
	return true


## Equipa una herramienta a un puesto (máximo 3 por nivel)
## true si la herramienta ya se compró (si no la compra, cobrando su coste).
func _ensure_tool_bought(tool_id: String) -> bool:
	if tools_bought.get(tool_id, false):
		return true
	var cost: float = float(TOOLS[tool_id].get("cost", 0.0))
	if watts < cost:
		return false
	watts -= cost
	tools_bought[tool_id] = true
	tool_bought.emit(tool_id)
	return true


func equip_tool(station: String, tool_id: String) -> bool:
	if not tools_in_station.has(station) or not TOOLS.has(tool_id):
		return false
	if TOOLS[tool_id]["station"] != station:
		return false
	var current: Array = tools_in_station[station]
	if current.has(tool_id):
		return false  # Ya está equipada
	var max_slots: int = 1 + station_level(station)
	if current.size() >= max_slots:
		return false  # No hay ranura disponible
	if not _ensure_tool_bought(tool_id):
		return false  # Sin fondos para comprarla
	current.append(tool_id)
	tool_equipped.emit(tool_id)
	state_changed.emit()
	return true


## Desquipa una herramienta
func unequip_tool(station: String, tool_id: String) -> bool:
	if not tools_in_station.has(station):
		return false
	var current: Array = tools_in_station[station]
	if not current.has(tool_id):
		return false
	current.erase(tool_id)
	state_changed.emit()
	return true


## Nivel extra del puesto por encima del que ya trae montado (0, 1 o 2 —
## en la hoja se enseña como Nivel 1/2/3). Cada nivel da +1 ranura de
## herramienta (DISENO_TALLER.md §5); la plaza de cola extra que el mismo
## apartado da a desguace/proyectos no está — pide que un puesto lleve más
## de un trabajo a la vez, lo mismo que cinta_transportadora/brazo_robotico.
const STATION_LEVEL_UP_COST := {
	"desguace":  [600.0, 3000.0],
	"proyectos": [2000.0, 10000.0],
	"mesa":      [3000.0, 15000.0],
	"escucha":   [45000.0, 220000.0],
}
var station_levels: Dictionary = {}


func station_level(station: String) -> int:
	return station_levels.get(station, 0)


## Coste para subir un nivel, o -1 si el puesto no sube de nivel (sin tabla
## de coste) o ya está al máximo.
func station_level_cost(station: String) -> int:
	var costs: Array = STATION_LEVEL_UP_COST.get(station, [])
	var lvl: int = station_level(station)
	if lvl >= costs.size():
		return -1
	return int(ceil(float(costs[lvl])))


func level_up_station(station: String) -> bool:
	var cost := station_level_cost(station)
	if cost < 0 or watts < float(cost):
		return false
	watts -= float(cost)
	station_levels[station] = station_level(station) + 1
	state_changed.emit()
	return true


## Herramientas equipadas en un puesto
func tools_at(station: String) -> Array:
	return tools_in_station.get(station, [])


## Si el puesto tiene equipada alguna herramienta con este "effect".
func _station_has_effect(station: String, effect_id: String) -> bool:
	for tool_id in tools_at(station):
		if TOOLS.has(tool_id) and String(TOOLS[tool_id]["effect"]) == effect_id:
			return true
	return false


## Aplica efectos de herramientas al tiempo de un trabajo
func apply_tool_effects(station: String, job: Dictionary) -> void:
	var tools: Array = tools_at(station)
	var kind: String = String(job.get("kind", ""))
	var multiplier: float = 1.0

	for tool_id in tools:
		if not TOOLS.has(tool_id):
			continue
		var effect: String = String(TOOLS[tool_id]["effect"])
		match effect:
			"bobina_fast":
				if kind == "project" and job["data"].get("kind") == "bobinas":
					multiplier *= 0.5
			"cono_fast":
				if kind == "project" and job["data"].get("kind") == "conos":
					multiplier *= 0.5
			"save_borde":
				# la pistola de calor ablanda el pegamento: el desmontaje
				# del lote va más rápido
				if kind == "salvage":
					multiplier *= 0.8

	if multiplier != 1.0:
		job["left"] *= multiplier
		job["total"] *= multiplier


## ---------------- Trabajos de los puestos ----------------

func station_busy(station: String) -> bool:
	return jobs.has(station)


## El trabajo en curso de un puesto, o {} si está libre.
func job_of(station: String) -> Dictionary:
	return jobs.get(station, {})


## 0..1. Un puesto libre devuelve 0.
func job_progress(station: String) -> float:
	var j: Dictionary = jobs.get(station, {})
	if j.is_empty() or float(j["total"]) <= 0.0:
		return 0.0
	return clampf(1.0 - float(j["left"]) / float(j["total"]), 0.0, 1.0)


## Segundos que le quedan al trabajo de un puesto; 0 si está libre.
func job_left(station: String) -> float:
	var j: Dictionary = jobs.get(station, {})
	return 0.0 if j.is_empty() else float(j["left"])


## Encarga un trabajo. Devuelve false si el puesto no existe, ya está
## ocupado, o no se pide tiempo. Lo que cueste en W o en componentes lo cobra
## quien llama, antes: el puesto solo administra el tiempo.
func start_job(station: String, kind: String, units: float, data: Dictionary = {}) -> bool:
	if not STATIONS.has(station) or jobs.has(station) or units <= 0.0:
		return false
	var secs: float = units * WORK_UNIT_SEC
	var job := {"kind": kind, "data": data, "left": secs, "total": secs}
	apply_tool_effects(station, job)
	jobs[station] = job
	job_started.emit(station, job)
	state_changed.emit()
	return true


## Cancela el trabajo de un puesto. No devuelve lo que se pagó al encargarlo:
## quien cobró decide si reembolsa.
func cancel_job(station: String) -> bool:
	if not jobs.has(station):
		return false
	jobs.erase(station)
	state_changed.emit()
	return true


## Avanza todos los trabajos. Se llama con el delta del juego y también con
## los segundos de ausencia al cargar, así que un dt grande puede terminar
## varios de golpe.
func tick_jobs(dt_sec: float) -> void:
	if jobs.is_empty() or dt_sec <= 0.0:
		return
	var done: Array = []
	for station in jobs:
		var j: Dictionary = jobs[station]
		j["left"] = float(j["left"]) - dt_sec
		if j["left"] <= 0.0:
			j["left"] = 0.0
			done.append(station)
	for station in done:
		var j: Dictionary = jobs[station]
		jobs.erase(station)
		_finish_job(String(station), j)
	if not done.is_empty():
		state_changed.emit()


## Qué pasa cuando un trabajo termina. Cada tipo de trabajo se resuelve aquí
## para que el puesto no tenga que saber de reglas de juego.
func _finish_job(station: String, job: Dictionary) -> void:
	match String(job.get("kind", "")):
		"salvage":
			var data: Dictionary = job.get("data", {})
			data["got"] = _grant_salvage(String(data.get("lot", "radio")))
			job["data"] = data
		"project":
			var data: Dictionary = job.get("data", {})
			var kind: String = String(data.get("kind", "conos"))
			if PIECE_TYPES.has(kind):
				pieces[kind] += 1.0
		"measure":
			var data: Dictionary = job.get("data", {})
			var idx: int = int(data.get("idx", -1))
			if idx >= 0 and idx < models.size():
				models[idx]["measured"] = true
		"series":
			var data: Dictionary = job.get("data", {})
			_finalize_build(data.get("cfg", {}), true)
			var sidx: int = int(data.get("idx", -2))
			if series_auto >= 0 and sidx == series_auto and not start_series(series_auto):
				var stopped := series_auto
				series_auto = -1
				series_auto_stopped.emit(stopped)
	job_finished.emit(station, job)


## ---------------- Guardado ----------------

func serialize() -> Dictionary:
	var up_out := []
	for u in upgrades:
		up_out.append({"id": u["id"], "level": u["level"]})
	return {
		"watts": watts, "rep": rep, "clickValue": click_value, "totalEarned": total_earned,
		"upgrades": up_out, "pieces": pieces, "models": models, "reforms": reforms_done,
		"guide": guide_step,
		"achievements": achievements,
		"jobs": jobs,
		"salvageWaiting": salvage_waiting,
		"salvageT": _salvage_t,
		"toolsInStation": tools_in_station,
		"toolsBought": tools_bought,
		"stationsBought": stations_bought,
		"stationLevels": station_levels,
		"gloveboxRead": glovebox_read,
		"applianceFill": appliance_fill,
		"applianceRepaired": appliance_repaired,
		"lastSave": Time.get_unix_time_from_system(),
	}


## Tipo esperado de cada clave del guardado. Lo que no encaja se descarta
## (queda el valor por defecto) en vez de romper la carga con un guardado
## truncado, editado a mano o de otra versión.
const SAVE_TYPES := {
	"watts": "num", "rep": "num", "clickValue": "num", "totalEarned": "num", "salvageWaiting": "num",
	"salvageT": "num", "gloveboxRead": "num", "guide": "num", "lastSave": "num",
	"upgrades": "arr", "models": "arr",
	"pieces": "dict", "reforms": "dict", "achievements": "dict", "jobs": "dict", "toolsInStation": "dict",
	"toolsBought": "dict", "stationsBought": "dict", "stationLevels": "dict", "applianceFill": "dict", "applianceRepaired": "dict",
}


func _sanitize_save(data: Dictionary) -> Dictionary:
	var out := {}
	for k in data:
		var want: String = SAVE_TYPES.get(String(k), "")
		var v = data[k]
		match want:
			"num":
				if (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and is_finite(float(v)):
					out[k] = v
			"arr":
				if typeof(v) == TYPE_ARRAY:
					out[k] = v
			"dict":
				if typeof(v) == TYPE_DICTIONARY:
					out[k] = v
			_:
				out[k] = v
	for key in ["watts", "rep", "totalEarned", "salvageWaiting", "salvageT"]:
		if out.has(key): out[key] = maxf(0.0, float(out[key]))
	if out.has("clickValue"): out["clickValue"] = maxf(1.0, float(out["clickValue"]))
	if out.has("upgrades"):
		var ups: Array = []
		for u in out["upgrades"]:
			if typeof(u) == TYPE_DICTIONARY and u.has("id") and typeof(u.get("level")) in [TYPE_INT, TYPE_FLOAT]:
				ups.append({"id": String(u["id"]), "level": maxi(0, int(u["level"]))})
		out["upgrades"] = ups
	if out.has("models"):
		var ms: Array = []
		for m in out["models"]:
			if typeof(m) == TYPE_DICTIONARY and typeof(m.get("cfg")) == TYPE_DICTIONARY and typeof(m.get("stats")) == TYPE_DICTIONARY and m.has("wps"):
				ms.append(m)
		out["models"] = ms
	if out.has("pieces"):
		var pc := {}
		for k in out["pieces"]:
			if PIECE_TYPES.has(String(k)) and typeof(out["pieces"][k]) in [TYPE_INT, TYPE_FLOAT]:
				pc[k] = clampf(float(out["pieces"][k]), 0.0, float(PIECE_TYPES[String(k)]["cap"]))
		out["pieces"] = pc
	for key in ["toolsInStation"]:
		if out.has(key):
			var ok := {}
			for st in out[key]:
				if typeof(out[key][st]) == TYPE_ARRAY:
					ok[st] = out[key][st]
			out[key] = ok
	return out


func deserialize(raw: Dictionary) -> int:
	if raw.is_empty():
		return 0
	var data := _sanitize_save(raw)
	watts = float(data.get("watts", 0.0))
	rep = float(data.get("rep", 0.0))
	click_value = float(data.get("clickValue", 1.0))
	total_earned = float(data.get("totalEarned", watts))
	for saved in data.get("upgrades", []):
		for u in upgrades:
			if u["id"] == saved["id"]:
				u["level"] = int(saved["level"])
				break
	var p = data.get("pieces", {})
	pieces = {"conos": 0.0, "imanes": 0.0, "bobinas": 0.0, "paneles": 0.0}
	for k in pieces:
		if p.has(k):
			pieces[k] = float(p[k])
	models = data.get("models", [])
	reforms_done = data.get("reforms", {})
	achievements = data.get("achievements", {})
	# los trabajos siguen contando fuera del juego: se guardan los segundos
	# que les quedaban y load_game() les descuenta la ausencia
	salvage_waiting = clampi(int(data.get("salvageWaiting", 0)), 0, SALVAGE_MAX_WAITING)
	_salvage_t = float(data.get("salvageT", 0.0))
	jobs = {}
	for station in data.get("jobs", {}):
		var j = data["jobs"][station]
		if typeof(j) == TYPE_DICTIONARY and j.has("left") and j.has("total"):
			jobs[String(station)] = {
				"kind": String(j.get("kind", "")),
				"data": j.get("data", {}),
				"left": float(j["left"]),
				"total": float(j["total"]),
			}
	# herramientas equipadas por puesto
	tools_in_station = {}
	for st in STATIONS:
		tools_in_station[st] = []
	for station in data.get("toolsInStation", {}):
		if tools_in_station.has(station):
			for tool_id in data["toolsInStation"][station]:
				tools_in_station[station].append(String(tool_id))
	tools_bought = data.get("toolsBought", {})
	# guardados anteriores a este coste: lo que ya se usaba queda abierto
	if data.has("stationsBought"):
		stations_bought = data["stationsBought"]
	else:
		stations_bought = {}
		if float(data.get("totalEarned", 0.0)) > 0.0:
			for sid in STATION_UNLOCKS:
				stations_bought[sid] = true
	station_levels = data.get("stationLevels", {})
	glovebox_read = clampi(int(data.get("gloveboxRead", 0)), 0, GLOVEBOX_NOTES.size() - 1)
	# partidas anteriores a este coste: lo que ya estaba equipado se da por
	# comprado, para no desequipar nada de golpe en un guardado antiguo
	for station in tools_in_station:
		for tool_id in tools_in_station[station]:
			tools_bought[tool_id] = true
	appliance_fill = data.get("applianceFill", {})
	appliance_repaired = data.get("applianceRepaired", {})
	# partidas anteriores a la guía: si ya hay progreso, la guía ya no hace falta
	if data.has("guide"):
		guide_step = int(data["guide"])
	else:
		guide_step = 3 if float(data.get("totalEarned", 0.0)) > 0.0 else 0
	recompute_passive()
	return int(data.get("lastSave", 0))


## Escribe a un temporal y lo renombra: un cierre a mitad de guardado no
## deja el archivo truncado. Se conserva la copia anterior como `.bak`.
func save_game() -> void:
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify(serialize()))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	var name := SAVE_PATH.get_file()
	if dir.file_exists(name):
		dir.copy(name, name + ".bak")
	dir.rename(name + ".tmp", name)


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY and FileAccess.file_exists(SAVE_PATH + ".bak"):
		var fb := FileAccess.open(SAVE_PATH + ".bak", FileAccess.READ)
		if fb:
			parsed = JSON.parse_string(fb.get_as_text())
			fb.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var last_save := deserialize(parsed)
	if last_save > 0:
		var offline_sec: float = min(float(Time.get_unix_time_from_system() - last_save), MAX_OFFLINE_SEC)
		if offline_sec > 20.0 and watts_per_sec > 0.0:
			# tick_passive ya avanza los trabajos
			tick_passive(offline_sec)
			offline_progress.emit(offline_sec)
		elif offline_sec > 0.0:
			# sin producción pasiva los trabajos avanzan igual
			tick_jobs(offline_sec)
	state_changed.emit()
