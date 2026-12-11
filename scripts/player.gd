extends CharacterBody3D
const WorldData = preload("res://scripts/world_data.gd")
## Player — puerto del movimiento "estilo paseo" del prototipo web:
## aceleración/fricción suaves, sprint por doble-toque en el joystick
## o Shift, head-bob, y mira contextual (raycast) hacia objetos
## interactivos. La cámara (Head) vive en un hijo separado para
## poder aplicar pitch + bob + tilt sin tocar el yaw del cuerpo.

signal look_target_changed(node: Node3D)
signal interacted(node: Node3D)

const WALK_SPEED := 2.35
const SPRINT_SPEED := 4.1
const ACCEL := 16.0
const FRICTION := 13.0
const PITCH_MIN := -1.3
const PITCH_MAX := 0.45
const LOOK_RANGE := 3.4
const TRAVEL_DUR := 0.65

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ray: RayCast3D = $Head/Camera3D/InteractRay

var yaw: float = 0.0
var pitch: float = -0.05
var planar_vel: Vector2 = Vector2.ZERO
var bob_phase: float = 0.0
var bob_amt: float = 0.0
var tilt_amt: float = 0.0

const INTERACTIVE_MASK := 2

var current_look_target: Node3D = null

var _travel: Dictionary = {}


func _ready() -> void:
	top_level = false
	var wp: Dictionary = WorldData.waypoints()["overview"]
	global_position = wp["pos"]
	yaw = wp["yaw"]
	pitch = wp["pitch"]
	_apply_yaw_pitch()

	InputState.look_delta.connect(_on_look_delta)
	InputState.tapped.connect(_on_tapped)
	_build_viewmodel()
	_build_character()


func _flat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _vbox(size: Vector3, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Manos y antebrazos en primera persona (estilo low-poly plano del resto del
## juego): manga azul de mono de trabajo, puño, palma con nudillos, cuatro
## dedos de tres falanges y pulgar de dos. Cada dedo es una cadena de
## articulaciones que se curva con `_set_grip()` para agarrar herramientas.
var _arm_base: Array = []  # [[posición, rotación]] de ArmL y ArmR en reposo
var _retract := 0.0
var _crouch := 0.0
var _crouch_target := 0.0
var _reach_t := 0.0
var _reach_p := Vector3.ZERO
var _pose_cap: Array = [1.0, 1.0, 1.0, 1.0, 1.0]
var _pose_cap_l: Array = [1.0, 1.0, 1.0, 1.0, 1.0]
var _pose_l := [0.2, 0.22, 0.25, 0.3, 0.2]
var _cap_timer := 0.0
var _sph := SphereShape3D.new()
var _fingers: Array = []  # [{"hand": 0|1, "joints": [Node3D...], "weights": [..]}]
var _grab_t := 0.0
var _grip := [0.18, 0.18]


func _build_finger(parent: Node3D, pos: Vector3, lens: Array, width: float, mat: Material, hand: int, yaw := 0.0, curl_w := 1.0, fid := 0) -> void:
	var joints: Array = []
	var cur := parent
	var cur_pos := pos
	for i in lens.size():
		var j := Node3D.new()
		j.position = cur_pos
		if i == 0:
			j.rotation.y = yaw
		cur.add_child(j)
		_vbox(Vector3(width, width * 0.9, lens[i]), mat, Vector3(0, 0, -lens[i] / 2.0), j)
		if i == lens.size() - 1:
			_vbox(Vector3(width * 0.8, width * 0.4, width * 0.8), _flat(Color8(0xf2, 0xd6, 0xc2), 0.6), Vector3(0, width * 0.46, -lens[i] + width * 0.4), j)  # uña
		joints.append(j)
		cur = j
		cur_pos = Vector3(0, 0, -lens[i])
	_fingers.append({"hand": hand, "joints": joints, "w": curl_w, "id": fid, "yaw0": yaw, "lens": lens})


func _build_viewmodel() -> void:
	var sleeve := _flat(Color8(0x3b, 0x5b, 0x8c))
	var cuff := _flat(Color8(0x2a, 0x42, 0x68))
	var skin := _flat(Color8(0xe0, 0xac, 0x86), 0.7)
	var skin_dk := _flat(Color8(0xc9, 0x93, 0x6d), 0.7)
	for hi in 2:
		var side: float = -1.0 if hi == 0 else 1.0
		var arm := Node3D.new()
		arm.name = "ArmL" if hi == 0 else "ArmR"
		arm.position = Vector3(side * 0.18, -0.25, -0.32)
		arm.scale = Vector3.ONE * 0.78
		arm.rotation = Vector3(0.22, -side * 0.28, side * 0.1)
		camera.add_child(arm)
		_arm_base.append([arm.position, arm.rotation])
		_vbox(Vector3(0.085, 0.085, 0.3), sleeve, Vector3(0, 0, 0.12), arm)
		_vbox(Vector3(0.095, 0.095, 0.04), cuff, Vector3(0, 0, -0.04), arm)
		_vbox(Vector3(0.07, 0.05, 0.03), skin, Vector3(0, 0, -0.075), arm)  # muñeca
		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0, 0, -0.095)
		arm.add_child(hand)
		_vbox(Vector3(0.082, 0.034, 0.085), skin, Vector3(0, 0, -0.045), hand)  # palma
		_vbox(Vector3(0.084, 0.014, 0.02), skin_dk, Vector3(0, 0.02, -0.085), hand)  # nudillos
		_vbox(Vector3(0.05, 0.006, 0.04), skin_dk, Vector3(0, -0.019, -0.04), hand)  # almohadilla
		var lens := [[0.032, 0.022, 0.018], [0.036, 0.025, 0.02], [0.033, 0.023, 0.019], [0.027, 0.019, 0.016]]
		for fi in 4:
			_build_finger(hand, Vector3(-0.031 + fi * 0.0207, 0.0, -0.09), lens[fi], 0.0185, skin, hi, 0.0, 1.0, fi)
		# pulgar: sale del lado interior, más bajo, con dos falanges y su propio ángulo
		_build_finger(hand, Vector3(-side * 0.04, -0.004, -0.03), [0.03, 0.024], 0.02, skin, hi, side * 0.75, 0.55, 4)


## Curva cada dedo por separado: `amounts` = [índice, corazón, anular, meñique,
## pulgar], 0 = abierto, 1 = cerrado. Los dedos se abren en abanico al soltar y
## se juntan al cerrar; el pulgar se cierra hacia la palma.
func _set_pose(hi: int, amounts: Array) -> void:
	for f in _fingers:
		if f["hand"] != hi:
			continue
		var am: float = amounts[int(f["id"])]
		var js: Array = f["joints"]
		var ang := [1.15, 1.35, 0.95]
		for i in js.size():
			(js[i] as Node3D).rotation.x = -am * float(f["w"]) * ang[i]
		var fid: int = int(f["id"])
		if fid < 4:
			(js[0] as Node3D).rotation.y = (float(fid) - 1.5) * 0.07 * (1.0 - am)
		else:
			(js[0] as Node3D).rotation.y = float(f["yaw0"]) * (1.0 - 0.55 * am)


func _set_grip(hi: int, amount: float) -> void:
	_set_pose(hi, [amount, amount, amount, amount, amount])


## La mano derecha sostiene unos segundos la herramienta que acabas de
## equipar (el mismo modelo que en la pared y en el banco, por el mismo plano).
## Herramientas de mano y cómo se agarran (mm, ejes del modelo): `grip` = punto
## del mango que queda dentro del puño, `axis` = eje del mango, `tip` = hacia
## dónde apunta la herramienta. Las de banco (bobinadora, prensa, sierra,
## fresadora, cámara) y el micrófono de pie no se sostienen: no son de mano.
const HELD := {
	"destornillador": {"grip": Vector3(-44, 0, 0), "axis": Vector3(1, 0, 0), "tip": Vector3(1, 0, 0), "scale": 1.7, "r": 18.0, "hl": 42.0},
	"pistola_calor": {"grip": Vector3(50, -62, 0), "axis": Vector3(0.34, 0.94, 0), "tip": Vector3(-1, 0, 0), "scale": 1.35, "r": 15.0, "hl": 45.0},
	"iman": {"grip": Vector3(-60, 0, 0), "axis": Vector3(1, 0, 0), "tip": Vector3(1, 0, 0), "scale": 2.0, "r": 8.5, "hl": 14.0},
	"calibre": {"grip": Vector3(-20, -6, 0), "axis": Vector3(1, 0, 0), "tip": Vector3(-1, 0, 0), "scale": 1.6, "r": 8.0, "hl": 60.0},
}
var _held: Node3D
var _held_t := 0.0
var _held_kind := ""


## Orienta la herramienta para que el mango cruce el puño (los dedos se curvan
## sobre un eje paralelo a los nudillos) y la punta salga hacia delante.
func hold_tool(kind: String, wb: Node3D) -> void:
	if not HELD.has(kind):
		return
	var hand := camera.get_node_or_null("ArmR/Hand") as Node3D
	if hand == null:
		return
	if _held != null and is_instance_valid(_held):
		_held.queue_free()
	var g: Dictionary = HELD[kind]
	var axis: Vector3 = (g["axis"] as Vector3).normalized()
	var tip: Vector3 = (g["tip"] as Vector3).normalized()
	var a_h := Vector3(1, 0, 0)
	var t_h := Vector3(-0.15, 0.1, -1.0).normalized()
	if absf(axis.dot(tip)) > 0.9:
		# mango y punta en línea (destornillador): en diagonal, punta hacia delante y al centro
		a_h = Vector3(-0.55, 0.12, -0.82).normalized() * signf(axis.dot(tip))
		t_h = a_h
		tip = axis * signf(axis.dot(tip))
	var up_t := tip.cross(Vector3(0, 0, 1)).normalized() if absf(tip.z) < 0.9 else Vector3.UP
	var tool_frame := Basis(tip, up_t, tip.cross(up_t))
	var up_h := t_h.cross(Vector3(0, 0, 1)).normalized() if absf(t_h.z) < 0.9 else Vector3.UP
	var hand_frame := Basis(t_h, up_h, t_h.cross(up_h))
	var rot := hand_frame * tool_frame.inverse()
	var s: float = float(g["scale"])
	_held = Node3D.new()
	hand.add_child(_held)
	_held.basis = rot * Basis.from_scale(Vector3.ONE * s)
	var grip_tool: Vector3 = (g["grip"] as Vector3) / 1000.0
	_held.position = Vector3(0.0, -0.028, -0.055) - rot * (grip_tool * s)
	wb._fill_tool_model(kind, _held)
	_held_kind = kind
	_held_t = 6.0


func _process(delta: float) -> void:
	_grab_t = maxf(0.0, _grab_t - delta)
	if _held_t > 0.0:
		_held_t -= delta
		if _held_t <= 0.0 and _held != null and is_instance_valid(_held):
			_held.queue_free()
			_held = null
	# mano derecha: puño al tocar; con herramienta, cada dedo con su propia curva
	# (índice menos, meñique más) y la mano rodada para que se vean los dedos.
	# Ningún dedo puede entrar en un sólido (mueble, pared, aparato) ni en el mango.
	var holding := _held_t > 0.0 and _grab_t <= 0.0
	var reaching := _reach_t > 0.0
	var target: Array = _grasp_pose if (_grab_t > 0.0 or reaching) else (HOLD_POSE if holding else IDLE_POSE)
	_cap_timer -= delta
	if _cap_timer <= 0.0:
		_cap_timer = 0.1
		_pose_cap = _limit_pose(1, target)
		_pose_cap_l = _limit_pose(0, IDLE_POSE)
	for i in 5:
		var tgt: float = minf(float(target[i]), float(_pose_cap[i]))
		_pose_r[i] = lerpf(_pose_r[i], tgt, minf(1.0, delta * (16.0 if holding or _grab_t > 0.0 or reaching else 8.0)))
	_set_pose(1, _pose_r)
	var hand_r := camera.get_node_or_null("ArmR/Hand") as Node3D
	if hand_r != null:
		hand_r.rotation.z = lerpf(hand_r.rotation.z, HOLD_ROLL if holding else 0.0, minf(1.0, delta * 8.0))
	for i in 5:
		_pose_l[i] = lerpf(_pose_l[i], minf(float(IDLE_POSE[i]), float(_pose_cap_l[i])), minf(1.0, delta * 8.0))
	_set_pose(0, _pose_l)
	_update_arms(delta)
	_update_character(delta)


## Los brazos se echan atrás y bajan cuando hay un sólido delante (pared, mueble,
## el suelo al mirar abajo), y se estiran hacia el aparato al agarrarlo.
func _update_arms(delta: float) -> void:
	if _arm_base.size() < 2:
		return
	var space := get_world_3d().direct_space_state
	var o := head.global_position
	var fwd := -camera.global_transform.basis.z
	var rgt := camera.global_transform.basis.x
	var dn := -camera.global_transform.basis.y
	var nearest := 0.9
	for off in [Vector3.ZERO, rgt * 0.2 + dn * 0.2, -rgt * 0.2 + dn * 0.2, dn * 0.3]:
		var q := PhysicsRayQueryParameters3D.create(o + off * 0.5, o + off + fwd * 0.9)
		q.collision_mask = 4
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			nearest = minf(nearest, (hit["position"] as Vector3).distance_to(o + off * 0.5))
	# metros que hay que echar el brazo atrás para que la mano no pase del sólido
	var want := clampf(0.62 - nearest, 0.0, 0.5)
	_retract = lerpf(_retract, want, minf(1.0, delta * 14.0))
	_reach_t = maxf(0.0, _reach_t - delta)
	if _reach_t > 0.2 and _look_p != Vector3.INF:
		# al agarrar, la mirada baja hacia el aparato para verlo mientras te agachas
		var dv := _look_p - head.global_position
		var goal := clampf(atan2(dv.y, Vector2(dv.x, dv.z).length()), PITCH_MIN, PITCH_MAX)
		pitch = lerpf(pitch, goal, minf(1.0, delta * 5.0))
	if _reach_t <= 0.0:
		_crouch_target = 0.0
		_approach = Vector3.INF
	elif _approach != Vector3.INF:
		var np := position.lerp(_approach, minf(1.0, delta * 4.0))
		position = Vector3(np.x, position.y, np.z)
	_crouch = lerpf(_crouch, _crouch_target, minf(1.0, delta * 6.0))
	for hi in 2:
		var arm := camera.get_node_or_null("ArmL" if hi == 0 else "ArmR") as Node3D
		if arm == null:
			continue
		var base_pos: Vector3 = _arm_base[hi][0]
		var base_rot: Vector3 = _arm_base[hi][1]
		var k := _retract / 0.4
		var pos := base_pos + Vector3(0.0, -0.05 * k, _retract)
		var rot := base_rot + Vector3(0.55 * k, 0.0, 0.0)
		if hi == 1 and _reach_t > 0.0:
			var target_cam := camera.to_local(_reach_p)
			if target_cam.length() > 0.78:
				target_cam = target_cam.normalized() * 0.78
			var a := Basis.from_euler(Vector3(0.45, base_rot.y, base_rot.z))
			pos = target_cam - a * Vector3(0, 0, -0.14) * 0.78
			rot = Vector3(0.45, base_rot.y, base_rot.z)
		arm.position = arm.position.lerp(pos, minf(1.0, delta * 14.0))
		arm.rotation = arm.rotation.lerp(rot, minf(1.0, delta * 14.0))


## Estira la mano derecha hacia un punto del mundo (el aparato que se agarra):
## se posa en la primera superficie sólida que encuentra en esa dirección.
func reach_toward(target: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var o := head.global_position
	var q := PhysicsRayQueryParameters3D.create(o, target + (target - o).normalized() * 0.3)
	q.collision_mask = 4
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	_reach_p = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.012
	_reach_t = 1.8
	# el brazo llega a ~0,7 m: para un objeto bajo el jugador se agacha lo que haga falta
	var horiz := Vector2(_reach_p.x - o.x, _reach_p.z - o.z).length()
	if horiz < 1.6:
		_crouch_target = clampf((o.y + _crouch) - _reach_p.y - 0.55, 0.0, 0.75)


## Cómo se agarra cada aparato: `pose` = curva final de [índice, corazón, anular,
## meñique, pulgar] y `inset` = cuánto antes del borde (m) queda el centro de la
## palma, para que los dedos asomen y se curven sobre el borde. Los cascos son
## pequeños (pinza), la puerta es una chapa fina (el pulgar se opone), y el resto
## se agarra por el borde superior lejano con la mano abierta y los dedos por encima.
const GRASP := {
	"radio1": {"pose": [0.9, 0.95, 0.95, 0.95, 0.6], "inset": 0.05},
	"cascos1": {"pose": [0.7, 0.8, 0.9, 0.95, 0.45], "inset": 0.03},
	"tele1": {"pose": [0.9, 0.95, 0.95, 0.95, 0.6], "inset": 0.06},
	"puerta1": {"pose": [0.95, 0.95, 0.95, 0.95, 0.35], "inset": 0.02},
	"mueble1": {"pose": [0.9, 0.95, 0.95, 0.95, 0.6], "inset": 0.06},
	"ampli1": {"pose": [0.9, 0.95, 0.95, 0.95, 0.55], "inset": 0.05},
	"bafle1": {"pose": [0.9, 0.95, 0.95, 0.95, 0.6], "inset": 0.06},
	"cabina1": {"pose": [0.9, 0.95, 0.95, 0.95, 0.55], "inset": 0.05},
}
var _approach := Vector3.INF
var _grasp_pose: Array = [0.95, 0.95, 0.95, 0.95, 0.95]


## Agarra un aparato por el borde superior más lejano a ti (el que mira en tu
## misma dirección): la palma queda encima, antes del borde, y los dedos lo
## rodean hasta tocar la cara. Sin caja sólida cae al agarre genérico.
func grasp_appliance(node: Node3D, id: String) -> void:
	var solid := node.get_node_or_null("Solido") as Node3D if node != null else null
	var cs := solid.get_child(0) as CollisionShape3D if solid != null and solid.get_child_count() > 0 else null
	if cs == null or not (cs.shape is BoxShape3D):
		reach_toward(node.global_position if node != null else Vector3.ZERO)
		return
	var size: Vector3 = (cs.shape as BoxShape3D).size
	var g := solid.global_transform
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var eye := head.global_position
	var best := -2.0
	var pt := Vector3.ZERO
	for ax in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var n_w: Vector3 = (g.basis * ax)
		n_w.y = 0.0
		n_w = n_w.normalized()
		var d := n_w.dot(fwd)
		if d <= best:
			continue
		best = d
		# punto del borde más cercano a tu línea de visión, sin pasarse de las esquinas
		var half: Vector3 = size / 2.0
		var along: Vector3 = Vector3(ax.z, 0, ax.x)  # eje a lo largo del borde (local)
		var edge_c: Vector3 = ax * (half.x if absf(ax.x) > 0.5 else half.z) + Vector3(0, half.y, 0)
		var lim := (half.z if absf(ax.x) > 0.5 else half.x) - 0.04
		var eye_l: Vector3 = g.affine_inverse() * eye
		var tpar: float = clampf(eye_l.dot(along), -maxf(lim, 0.0), maxf(lim, 0.0))
		pt = g * (edge_c + along * tpar)
	var cfg: Dictionary = GRASP.get(id, {"pose": [0.9, 0.95, 0.95, 0.95, 0.6], "inset": 0.05})
	_grasp_pose = cfg["pose"]
	_reach_p = pt - fwd * float(cfg["inset"]) + Vector3(0, 0.026, 0)
	_reach_t = 1.8
	_look_p = solid.global_position + Vector3(0, 0.05, 0)
	var horiz := Vector2(_reach_p.x - eye.x, _reach_p.z - eye.z).length()
	if horiz > 0.55:
		# el brazo llega a ~0,55 m: el jugador da el paso que falta (sin atravesar nada)
		var dir := Vector3(_reach_p.x - eye.x, 0.0, _reach_p.z - eye.z).normalized()
		_approach = WorldData.clamp_player(position + dir * (horiz - 0.5))
	else:
		_approach = Vector3.INF
	if horiz < 2.2:
		_crouch_target = clampf((eye.y + _crouch) - _reach_p.y - 0.55, 0.0, 0.75)


func _blocked(p: Vector3, r: float) -> bool:
	_sph.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sph
	q.transform = Transform3D(Basis(), p)
	q.collision_mask = 4
	q.collide_with_areas = false
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return true
	# el mango de la herramienta que se sostiene también es un sólido
	if _held != null and is_instance_valid(_held) and HELD.has(_held_kind):
		var g: Dictionary = HELD[_held_kind]
		var sc := _held.scale.x
		var loc := _held.to_local(p)
		var gp: Vector3 = (g["grip"] as Vector3) / 1000.0
		var ax: Vector3 = (g["axis"] as Vector3).normalized()
		var t := clampf((loc - gp).dot(ax), -float(g["hl"]) / 1000.0, float(g["hl"]) / 1000.0)
		var closest := gp + ax * t
		if loc.distance_to(closest) * sc < float(g["r"]) / 1000.0 * sc + r:
			return true
	return false


## Para cada dedo, la curva máxima (≤ objetivo) a la que ningún punto de sus
## falanges toca un sólido. Mide en pasos de 1/8 y se queda con el último libre.
func _limit_pose(hi: int, target: Array) -> Array:
	var cap: Array = [1.0, 1.0, 1.0, 1.0, 1.0]
	var ang := [1.15, 1.35, 0.95]
	for f in _fingers:
		if f["hand"] != hi:
			continue
		var fid: int = int(f["id"])
		var js: Array = f["joints"]
		var lens: Array = f["lens"]
		var tg: float = float(target[fid])
		var best := 0.0
		for k in range(8, -1, -1):
			var am := tg * float(k) / 8.0
			for i in js.size():
				(js[i] as Node3D).rotation.x = -am * float(f["w"]) * ang[i]
			var free := true
			for i in js.size():
				var seg: Node3D = js[i]
				for u in [0.25, 0.5, 0.75, 1.0]:
					if _blocked(seg.to_global(Vector3(0, 0, -lens[i] * u)), 0.0085):
						free = false
						break
				if not free:
					break
			if free:
				best = am
				break
		cap[fid] = best
	return cap


const HOLD_POSE := [0.66, 0.84, 0.92, 0.98, 0.55]
const IDLE_POSE := [0.2, 0.22, 0.25, 0.3, 0.2]
const HOLD_ROLL := -0.8
var _pose_r := [0.2, 0.22, 0.25, 0.3, 0.2]


## Cuerpo invisible que solo proyecta sombra: al mirar al suelo o pasar junto
## a una luz se ve la sombra del trabajador.
const CharacterScript = preload("res://scripts/character.gd")
var character
var third_person := false
var tp_orbit := 0.0  # giro de la cámara en tercera persona alrededor del personaje (rad)
var tp_dist := 2.3
var _look_p := Vector3.INF


func _build_character() -> void:
	character = CharacterScript.new()
	character.name = "Personaje"
	add_child(character)
	character.build()
	character.top_level = true  # el origen es el suelo; se coloca cada frame


## Alterna la vista en tercera persona (tecla V): cámara detrás del hombro, se ve
## el personaje entero (cabeza, brazos, manos); sin viewmodel.
func set_third_person(on: bool) -> void:
	third_person = on
	camera.cull_mask = 1048575 if on else 524287
	for hn in ["ArmL", "ArmR"]:
		var a := camera.get_node_or_null(hn) as Node3D
		if a != null:
			a.visible = not on


func _update_character(delta: float) -> void:
	if character == null:
		return
	character.global_position = Vector3(global_position.x, 0.0, global_position.z)
	character.global_rotation = Vector3(0.0, yaw, 0.0)
	var sf := planar_vel.length() / WALK_SPEED
	var rw := _reach_p if _reach_t > 0.0 else Vector3.INF
	character.animate(delta, bob_phase, sf, _crouch, pitch, rw, _grasp_pose)
	if third_person:
		var o := global_position - Vector3(0, 0.25, 0)
		var want := o + Basis(Vector3.UP, yaw + tp_orbit) * Vector3(0.45, 0.45, tp_dist)
		var q := PhysicsRayQueryParameters3D.create(o, want)
		q.collision_mask = 4
		q.collide_with_areas = false
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			want = (hit["position"] as Vector3).lerp(o, 0.08)
		camera.global_position = want
		camera.look_at(o, Vector3.UP)
	else:
		camera.position = Vector3.ZERO
		camera.rotation = Vector3.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		set_third_person(not third_person)


func teleport_to(key: String) -> void:
	var wps: Dictionary = WorldData.waypoints()
	if not wps.has(key):
		return
	var wp: Dictionary = wps[key]
	_travel = {
		"from_pos": global_position, "to_pos": wp["pos"],
		"from_yaw": yaw, "to_yaw": wp["yaw"],
		"from_pitch": pitch, "to_pitch": wp["pitch"],
		"t": 0.0,
	}


func _on_look_delta(delta: Vector2) -> void:
	if not _travel.is_empty():
		return
	var sens: float = GameState.settings["sens"]
	var invert: float = -1.0 if bool(GameState.settings.get("invertY", false)) else 1.0
	yaw -= delta.x * sens
	pitch -= delta.y * sens * invert
	pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)


func _on_tapped(screen_pos: Vector2) -> void:
	_grab_t = 0.35
	_grasp_pose = [0.95, 0.95, 0.95, 0.95, 0.95]
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var params := PhysicsRayQueryParameters3D.create(from, from + dir * 12.0)
	params.collide_with_areas = true
	params.collide_with_bodies = false
	params.collision_mask = INTERACTIVE_MASK
	var hit := space.intersect_ray(params)
	if hit.is_empty():
		return
	if (hit["position"] as Vector3).distance_to(head.global_position) >= LOOK_RANGE:
		return
	var node: Node3D = hit.collider
	interacted.emit(node)


func _physics_process(delta: float) -> void:
	if not _travel.is_empty():
		_update_travel(delta)
	else:
		_update_movement(delta)
	_apply_yaw_pitch()
	_update_look_prompt()
	camera.fov = float(GameState.settings.get("fov", 75.0))


func _update_travel(delta: float) -> void:
	_travel["t"] = min(1.0, _travel["t"] + delta / TRAVEL_DUR)
	var k: float = _travel["t"]
	var ek: float = 1.0 - pow(1.0 - k, 3.0)
	global_position = (_travel["from_pos"] as Vector3).lerp(_travel["to_pos"], ek)
	yaw = _shortest_angle_lerp(_travel["from_yaw"], _travel["to_yaw"], ek)
	pitch = lerpf(_travel["from_pitch"], _travel["to_pitch"], ek)
	if k >= 1.0:
		_travel = {}


func _shortest_angle_lerp(a: float, b: float, t: float) -> float:
	var d := fmod(b - a, TAU)
	if d > PI:
		d -= TAU
	if d < -PI:
		d += TAU
	return a + d * t


func _update_movement(delta: float) -> void:
	var joy: Vector2 = InputState.joystick_fraction()
	var ix: float = joy.x
	var iz: float = -joy.y
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		iz += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		iz -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		ix -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		ix += 1.0

	var mag := Vector2(ix, iz).length()
	var moving := mag > 0.08
	if moving and mag > 1.0:
		ix /= mag
		iz /= mag
	var run_now := InputState.sprinting or InputState.is_sprint_key_down()
	var target_speed := (SPRINT_SPEED if run_now else WALK_SPEED) if moving else 0.0

	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish := (fwd * iz + right * ix) * target_speed

	var rate := ACCEL if moving else FRICTION
	var rate_t: float = min(1.0, rate * delta)
	planar_vel.x += (wish.x - planar_vel.x) * rate_t
	planar_vel.y += (wish.z - planar_vel.y) * rate_t
	var speed := planar_vel.length()

	if speed > 0.01:
		var next := global_position
		next.x += planar_vel.x * delta
		next.z += planar_vel.y * delta
		next = WorldData.clamp_player(next)
		global_position.x = next.x
		global_position.z = next.z
		bob_phase += delta * (11.0 if run_now else 7.4) * min(1.0, speed / WALK_SPEED)
	else:
		bob_phase += delta * 2.0

	var bob_target: float = min(1.0, speed / (SPRINT_SPEED if run_now else WALK_SPEED))
	bob_amt += (bob_target - bob_amt) * min(1.0, 10.0 * delta)
	var sway_target: float = (ix * (0.03 if run_now else 0.016)) if moving else 0.0
	tilt_amt += (sway_target - tilt_amt) * min(1.0, 8.0 * delta)


func _apply_yaw_pitch() -> void:
	rotation.y = yaw
	head.rotation.x = pitch
	if _travel.is_empty():
		global_position.y = WorldData.EYE_Y - _crouch + sin(bob_phase) * 0.028 * bob_amt
		head.rotation.z = -tilt_amt - sin(bob_phase * 2.0) * 0.006 * bob_amt
	else:
		global_position.y = WorldData.EYE_Y
		head.rotation.z = 0.0


func _update_look_prompt() -> void:
	ray.force_raycast_update()
	var target: Node3D = null
	if ray.is_colliding():
		var col := ray.get_collider()
		if col is Node3D and ray.get_collision_point().distance_to(head.global_position) < LOOK_RANGE:
			target = col
	if target != current_look_target:
		current_look_target = target
		look_target_changed.emit(target)
