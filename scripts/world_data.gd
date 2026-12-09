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
const BENCH_Z := -3.0

const EYE_Y := 1.55

static func waypoints() -> Dictionary:
	return {
		"overview": {"pos": Vector3(0.0, EYE_Y, 3.5), "yaw": 0.0, "pitch": -0.05},
		"workbench": {"pos": Vector3(0.0, EYE_Y, -1.3), "yaw": 0.0, "pitch": -0.18},
		"shelf": {"pos": Vector3(SHELF_X + 1.9, EYE_Y, 0.0), "yaw": PI / 2.0, "pitch": -0.08},
		"table": {"pos": Vector3(TABLE_X - 1.9, EYE_Y, 0.0), "yaw": -PI / 2.0, "pitch": -0.08},
	}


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
	elif out.z < ROOM.d / 2.0 + 0.5:
		out.x = clampf(out.x, -DOOR_HALF + 0.1, DOOR_HALF - 0.1)
	else:
		out.x = clampf(out.x, yard_x0, yard_x1)
		out.z = min(out.z, yard_z1)
	return out
