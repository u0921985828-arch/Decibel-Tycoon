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

## Todas las huellas fijas con nombre (las usan el jugador y los sólidos de colisión).
static func footprints() -> Dictionary:
	return {"banco": BENCH_FOOT, "estanteria": SHELF_FOOT, "mesa": TABLE_FOOT, "proyectos": PROJECTS_FOOT, "linea": LINEA_FOOT,
		"cabina": BOOTH_FOOT, "taburete": STOOL_FOOT, "papelera": BIN_FOOT, "poste": YARD_POST_FOOT, "cubo_patio": YARD_BIN_FOOT,
		"bidon_a": YARD_DRUM_A_FOOT, "bidon_b": YARD_DRUM_B_FOOT, "furgoneta": YARD_VAN_FOOT, "desguace": SALVAGE_FOOT}


## Aparatos hallados (rectángulos orientados): id -> {pos: Vector2, rot: float, c: Vector2, h: Vector2}.
## Se registran al construirse y se borran al repararse.
static var dyn_obbs: Dictionary = {}


static func _push_out_obbs(pos: Vector3, margin: float) -> Vector3:
	var out := pos
	for id in dyn_obbs:
		var o: Dictionary = dyn_obbs[id]
		var rel := Vector2(out.x, out.z) - (o["pos"] as Vector2)
		var ang: float = o["rot"]
		# Node3D.rotation.y = ang: local = R(-ang) · rel
		var loc := rel.rotated(ang)
		var c: Vector2 = o["c"]; var hh: Vector2 = o["h"]
		var foot := {"x0": c.x - hh.x, "x1": c.x + hh.x, "z0": c.y - hh.y, "z1": c.y + hh.y}
		var p3 := _push_out_rect(Vector3(loc.x, 0.0, loc.y), foot, margin)
		var back := Vector2(p3.x, p3.z).rotated(-ang) + (o["pos"] as Vector2)
		out.x = back.x; out.z = back.y
	return out


## empuja "pos" fuera del rectángulo [x0,x1]x[z0,z1] (inflado por
## "margin", el radio aproximado del jugador) hacia el borde más
## cercano — misma idea que el clamp de la sala, pero para un
## obstáculo interior en vez del perímetro
static func _push_out_rect(pos: Vector3, foot: Dictionary, margin: float, lim: Dictionary = {}) -> Vector3:
	var ix0: float = foot["x0"] - margin
	var ix1: float = foot["x1"] + margin
	var iz0: float = foot["z0"] - margin
	var iz1: float = foot["z1"] + margin
	if pos.x <= ix0 or pos.x >= ix1 or pos.z <= iz0 or pos.z >= iz1:
		return pos
	# bordes candidatos: [distancia, eje (0=x,1=z), valor]; no vale uno que deje al
	# jugador fuera de la sala/patio (p. ej. al otro lado de la pared)
	var cands := [[pos.x - ix0, 0, ix0], [ix1 - pos.x, 0, ix1], [pos.z - iz0, 1, iz0], [iz1 - pos.z, 1, iz1]]
	var best := -1
	for i in 4:
		var c: Array = cands[i]
		if not lim.is_empty():
			if c[1] == 0 and (c[2] < lim["x0"] or c[2] > lim["x1"]):
				continue
			if c[1] == 1 and (c[2] < lim["z0"] or c[2] > lim["z1"]):
				continue
		if best < 0 or c[0] < cands[best][0]:
			best = i
	if best < 0:
		best = 0
		for i in 4:
			if cands[i][0] < cands[best][0]:
				best = i
	var out := pos
	if cands[best][1] == 0:
		out.x = cands[best][2]
	else:
		out.z = cands[best][2]
	return out


static func _inside_any(pos: Vector3, rects: Array, margin: float) -> bool:
	for f in rects:
		if pos.x > f["x0"] - margin + 0.001 and pos.x < f["x1"] + margin - 0.001 and pos.z > f["z0"] - margin + 0.001 and pos.z < f["z1"] + margin - 0.001:
			return true
	return false


## Si salir de un mueble deja al jugador en el de al lado (huecos más estrechos
## que él), busca el punto libre más cercano en anillos crecientes.
static func _free_spot(pos: Vector3, rects: Array, margin: float, lim: Dictionary) -> Vector3:
	if not _inside_any(pos, rects, margin):
		return pos
	for ring in range(1, 40):
		var r := ring * 0.05
		for k in 24:
			var a := TAU * float(k) / 24.0
			var c := Vector3(pos.x + cos(a) * r, pos.y, pos.z + sin(a) * r)
			if c.x < lim["x0"] or c.x > lim["x1"] or c.z < lim["z0"] or c.z > lim["z1"]:
				continue
			if not _inside_any(c, rects, margin):
				return c
	return pos


static func _in_obb(p: Vector3, margin: float) -> bool:
	for id in dyn_obbs:
		var o: Dictionary = dyn_obbs[id]
		var loc := (Vector2(p.x, p.z) - (o["pos"] as Vector2)).rotated(o["rot"])
		var c: Vector2 = o["c"]; var hh: Vector2 = o["h"]
		if absf(loc.x - c.x) < hh.x + margin - 0.001 and absf(loc.y - c.y) < hh.y + margin - 0.001:
			return true
	return false


## ¿Es una posición válida? Dentro de los límites de su zona y fuera de todo obstáculo.
static func _is_free(p: Vector3) -> bool:
	if _in_obb(p, PLAYER_MARGIN):
		return false
	if p.z <= ROOM.d / 2.0 - 0.1:
		if p.x < -ROOM.w / 2.0 + PLAYER_MARGIN or p.x > ROOM.w / 2.0 - PLAYER_MARGIN or p.z < -ROOM.d / 2.0 + PLAYER_MARGIN:
			return false
		return not _inside_any(p, [BENCH_FOOT, SHELF_FOOT, TABLE_FOOT, STOOL_FOOT, BIN_FOOT, PROJECTS_FOOT, LINEA_FOOT, BOOTH_FOOT], PLAYER_MARGIN)
	if p.z < ROOM.d / 2.0 + 0.5:
		return absf(p.x) <= DOOR_HALF - 0.1
	if p.x < -3.0 or p.x > 3.0 or p.z > ROOM.d / 2.0 + 6.2:
		return false
	return not _inside_any(p, [YARD_POST_FOOT, YARD_BIN_FOOT, YARD_DRUM_A_FOOT, YARD_DRUM_B_FOOT, YARD_VAN_FOOT, SALVAGE_FOOT], PLAYER_MARGIN)


static func clamp_player(pos: Vector3) -> Vector3:
	var out := _clamp_basic(pos)
	if _is_free(out):
		return out
	# atrapado entre obstáculos y pared: el punto libre más cercano
	for ring in range(1, 60):
		var r := ring * 0.05
		for k in 24:
			var a := TAU * float(k) / 24.0
			var c := Vector3(out.x + cos(a) * r, out.y, out.z + sin(a) * r)
			if _is_free(c):
				return c
	return out


static func _clamp_basic(pos: Vector3) -> Vector3:
	var inner_x0 := -ROOM.w / 2.0 + PLAYER_MARGIN
	var inner_x1 := ROOM.w / 2.0 - PLAYER_MARGIN
	var inner_z0 := -ROOM.d / 2.0 + PLAYER_MARGIN
	var inner_z1 := ROOM.d / 2.0 - 0.1
	var yard_x0 := -3.0
	var yard_x1 := 3.0
	var yard_z1 := ROOM.d / 2.0 + 6.2
	var out := _push_out_obbs(pos, PLAYER_MARGIN)
	if out.z <= inner_z1:
		out.x = clampf(out.x, inner_x0, inner_x1)
		out.z = clampf(out.z, inner_z0, inner_z1)
		var lim := {"x0": inner_x0, "x1": inner_x1, "z0": inner_z0, "z1": inner_z1}
		# varias pasadas: salir de un mueble no puede meter al jugador en el de al lado
		var room_feet := [BENCH_FOOT, SHELF_FOOT, TABLE_FOOT, STOOL_FOOT, BIN_FOOT, PROJECTS_FOOT, LINEA_FOOT, BOOTH_FOOT]
		for _pass in 3:
			for foot in room_feet:
				out = _push_out_rect(out, foot, PLAYER_MARGIN, lim)
		out = _free_spot(out, room_feet, PLAYER_MARGIN, lim)
	elif out.z < ROOM.d / 2.0 + 0.5:
		out.x = clampf(out.x, -DOOR_HALF + 0.1, DOOR_HALF - 0.1)
	else:
		out.x = clampf(out.x, yard_x0, yard_x1)
		out.z = min(out.z, yard_z1)
		var ylim := {"x0": yard_x0, "x1": yard_x1, "z0": ROOM.d / 2.0 + 0.5, "z1": yard_z1}
		var yard_feet := [YARD_POST_FOOT, YARD_BIN_FOOT, YARD_DRUM_A_FOOT, YARD_DRUM_B_FOOT, YARD_VAN_FOOT, SALVAGE_FOOT]
		for _pass in 3:
			for foot in yard_feet:
				out = _push_out_rect(out, foot, PLAYER_MARGIN, ylim)
		out = _free_spot(out, yard_feet, PLAYER_MARGIN, ylim)
		out.x = clampf(out.x, yard_x0, yard_x1)
	return out
