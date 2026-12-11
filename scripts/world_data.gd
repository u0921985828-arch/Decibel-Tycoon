extends RefCounted
## Constantes compartidas de geometría del mundo: el mismo "manifiesto"
## numérico que en el prototipo web (ROOM, patio, puerta, waypoints),
## para que world_builder.gd (geometría) y player.gd (límites de
## movimiento) coincidan sin duplicar números.
class_name WorldData

const ROOM := {"w": 8.4, "d": 9.6, "h": 3.1}
const DOOR_W := 1.9
const DOOR_H := 2.3
const DOOR_HALF := 0.95
const PLAYER_MARGIN := 0.35

const YARD_Z0 := ROOM.d / 2.0
const YARD_Z1 := ROOM.d / 2.0 + 9.0
const YARD_W := 7.0

const SHELF_X := -ROOM.w / 2.0 + 0.4
const TABLE_X := ROOM.w / 2.0 - 0.4
## Banco adelantado 0,6 m (antes -3.0): el pasillo entre su borde trasero y las
## estaciones del fondo (proyectos, línea, cabina) era de 0,9 m y no se podía
## trabajar en ellas con holgura; ahora son 1,5 m.
const BENCH_Z := -2.4

const EYE_Y := 1.55

## Contenedor de desguace, en el patio junto a la furgoneta.
const SALVAGE_POS := Vector3(1.6, 0.0, YARD_Z0 + 2.2)

## Posición en el mundo de los puestos cuyos avisos de "trabajo terminado"
## llegan sin ningún Interactable a mano (el jugador puede estar en
## cualquier parte cuando el trabajo acaba): sonido con sitio (PENDIENTE.md
## A.4) para la línea y la cabina de escucha. Coinciden con las posiciones
## que usa world_builder.gd al construirlas.
const STATION_WORLD_POS := {
	"linea": Vector3(0.7, 0.3, -4.55),
	"escucha": Vector3(2.4, 0.8, -4.4),
}

static func waypoints() -> Dictionary:
	return {
		"overview": {"pos": Vector3(0.0, EYE_Y, 3.5), "yaw": 0.0, "pitch": -0.05},
		"workbench": {"pos": Vector3(0.0, EYE_Y, -0.7), "yaw": 0.0, "pitch": -0.18},
		"shelf": {"pos": Vector3(SHELF_X + 1.9, EYE_Y, 0.0), "yaw": PI / 2.0, "pitch": -0.08},
		"table": {"pos": Vector3(TABLE_X - 1.9, EYE_Y, 0.0), "yaw": -PI / 2.0, "pitch": -0.08},
		"salvage": {"pos": Vector3(SALVAGE_POS.x, EYE_Y, SALVAGE_POS.z - 1.6), "yaw": 0.0, "pitch": -0.12},
		# cabina de escucha (2.4, 0, -4.4) y línea de montaje (0.7, 0, -4.55):
		# llegadas esta sesión junto al banco, pero sin pad propio — el
		# jugador solo podía llegar a pie desde "workbench"
		"escucha": {"pos": Vector3(2.4, EYE_Y, -3.6), "yaw": 0.0, "pitch": -0.12},
		"linea": {"pos": Vector3(0.7, EYE_Y, -3.6), "yaw": 0.0, "pitch": -0.15},
	}


## huella en planta de los 3 muebles grandes del taller (debe coincidir
## con las cajas que arma world_builder.gd en _build_bench_station,
## _build_shelf_station y _build_table_station) — antes el jugador los
## atravesaba sin más: no había ningún cuerpo sólido, solo las Area3D
## de interacción, que no bloquean el paso
const BENCH_FOOT := {"x0": -1.05, "x1": 1.05, "z0": BENCH_Z - 0.425, "z1": BENCH_Z + 0.425}
const SHELF_FOOT := {"x0": SHELF_X - 0.31, "x1": SHELF_X + 0.31, "z0": -1.05, "z1": 1.05}
const TABLE_FOOT := {"x0": TABLE_X - 0.775, "x1": TABLE_X + 0.175, "z0": -0.95, "z1": 0.95}
## Estaciones del fondo: antes se atravesaban, no tenían cuerpo sólido.
const PROJECTS_FOOT := {"x0": -1.8, "x1": -1.2, "z0": -4.8, "z1": -4.25}
const LINEA_FOOT := {"x0": 0.14, "x1": 1.26, "z0": -4.8, "z1": -4.3}
const BOOTH_FOOT := {"x0": 1.95, "x1": 2.85, "z0": -4.8, "z1": -4.0}
const DECOR_E_FOOT := {"x0": 3.15, "x1": 4.2, "z0": -3.7, "z1": -1.2}
const STOOL_FOOT := {"x0": 0.38, "x1": 0.82, "z0": BENCH_Z + 0.78, "z1": BENCH_Z + 1.22}
const BIN_FOOT := {"x0": 1.12, "x1": 1.48, "z0": BENCH_Z + 0.62, "z1": BENCH_Z + 0.98}
const YARD_POST_FOOT := {"x0": 2.34, "x1": 2.46, "z0": YARD_Z0 + 1.54, "z1": YARD_Z0 + 1.66}
const YARD_BIN_FOOT := {"x0": 1.65, "x1": 2.35, "z0": YARD_Z0 + 0.9, "z1": YARD_Z0 + 1.5}
const YARD_DRUM_A_FOOT := {"x0": 2.08, "x1": 2.52, "z0": YARD_Z0 + 2.78, "z1": YARD_Z0 + 3.22}
const YARD_DRUM_B_FOOT := {"x0": 1.98, "x1": 2.42, "z0": YARD_Z0 + 3.28, "z1": YARD_Z0 + 3.72}
const YARD_VAN_FOOT := {"x0": -3.63, "x1": 0.42, "z0": YARD_Z0 + 1.1, "z1": YARD_Z0 + 3.22}
## Contenedor de desguace: 1.3 x 0.9 centrado en SALVAGE_POS.
const SALVAGE_FOOT := {
	"x0": SALVAGE_POS.x - 0.65, "x1": SALVAGE_POS.x + 0.65,
	"z0": SALVAGE_POS.z - 0.45, "z1": SALVAGE_POS.z + 0.45,
}

## empuja "pos" fuera del rectángulo [x0,x1]x[z0,z1] (inflado por
## "margin", el radio aproximado del jugador) hacia el borde más
## cercano — misma idea que el clamp de la sala, pero para un
## obstáculo interior en vez del perímetro
static func _push_out_rect(pos: Vector3, foot: Dictionary, margin: float) -> Vector3:
	var ix0: float = foot["x0"] - margin
	var ix1: float = foot["x1"] + margin
	var iz0: float = foot["z0"] - margin
	var iz1: float = foot["z1"] + margin
	if pos.x <= ix0 or pos.x >= ix1 or pos.z <= iz0 or pos.z >= iz1:
		return pos
	var dx_left: float = pos.x - ix0
	var dx_right: float = ix1 - pos.x
	var dz_near: float = pos.z - iz0
	var dz_far: float = iz1 - pos.z
	var min_d: float = min(dx_left, min(dx_right, min(dz_near, dz_far)))
	var out := pos
	if min_d == dx_left:
		out.x = ix0
	elif min_d == dx_right:
		out.x = ix1
	elif min_d == dz_near:
		out.z = iz0
	else:
		out.z = iz1
	return out


static func clamp_player(pos: Vector3) -> Vector3:
	var inner_x0 := -ROOM.w / 2.0 + PLAYER_MARGIN
	var inner_x1 := ROOM.w / 2.0 - PLAYER_MARGIN
	var inner_z0 := -ROOM.d / 2.0 + PLAYER_MARGIN
	var inner_z1 := ROOM.d / 2.0 - 0.1
	var yard_x0 := -2.5
	var yard_x1 := 2.5
	var yard_z1 := ROOM.d / 2.0 + 6.2
	var out := pos
	if out.z <= inner_z1:
		out.x = clampf(out.x, inner_x0, inner_x1)
		out.z = clampf(out.z, inner_z0, inner_z1)
		out = _push_out_rect(out, BENCH_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, SHELF_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, TABLE_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, STOOL_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, BIN_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, PROJECTS_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, LINEA_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, BOOTH_FOOT, PLAYER_MARGIN)
		out = _push_out_rect(out, DECOR_E_FOOT, PLAYER_MARGIN)
	elif out.z < ROOM.d / 2.0 + 0.5:
		out.x = clampf(out.x, -DOOR_HALF + 0.1, DOOR_HALF - 0.1)
	else:
		out.x = clampf(out.x, yard_x0, yard_x1)
		out.z = min(out.z, yard_z1)
		for foot in [YARD_POST_FOOT, YARD_BIN_FOOT, YARD_DRUM_A_FOOT, YARD_DRUM_B_FOOT, YARD_VAN_FOOT, SALVAGE_FOOT]:
			out = _push_out_rect(out, foot, PLAYER_MARGIN)
		out.x = clampf(out.x, yard_x0, yard_x1)
	return out
