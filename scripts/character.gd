class_name Character
extends Node3D
## Personaje con proporciones humanas reales (canon de 7,5 cabezas, adaptado a la
## cámara a 1,55 m: altura total 1,67 m): cabeza 0,22 m, hombros 0,39 m, brazo 0,29 +
## antebrazo 0,25, muslo 0,40 + pierna 0,39, tobillo a 7,5 cm del suelo. Las formas
## (tronco, muslos, pantorrillas, brazos, cabeza) son secciones elípticas con la
## curva real de cada músculo (deltoides, bíceps, gemelo...), con aristas vivas para
## encajar con el estilo low-poly del juego.
## Esqueleto: caderas → columna → cuello → cabeza; piernas y brazos de dos huesos con
## IK (el pie siempre plano). Anima caminar, agacharse y alcanzar con la mano derecha.
## Cabeza, brazos y manos van en la capa 20 (solo en tercera persona).
## Origen = suelo, bajo el jugador; el frente es -Z.

const CURL_SIGN := 1.0
const TP_LAYER := 1 << 19
const THIGH := 0.405
const SHIN := 0.395
const ANKLE := 0.075
const UPPER := 0.286
const FORE := 0.248
const SPINE_Y := 0.05  # pivote de la columna sobre la cadera
const EYE_LOCAL := Vector3(0.0, 0.625, -0.085)  # ojo respecto al pivote de la columna

var hips: Node3D
var spine: Node3D
var head: Node3D
var legs: Array = []  # [{thigh, shin, foot, side}]
var arms: Array = []  # [{pivot, upper, fore, side}]
var _walk := 0.0

var m_skin: StandardMaterial3D
var m_skin_dk: StandardMaterial3D
var m_shirt: StandardMaterial3D
var m_jacket: StandardMaterial3D
var m_jacket_dk: StandardMaterial3D
var m_pants: StandardMaterial3D
var m_gold: StandardMaterial3D
var m_hair: StandardMaterial3D
var m_tam: StandardMaterial3D
var m_glove: StandardMaterial3D
var m_shoe: StandardMaterial3D
var m_sole: StandardMaterial3D
var m_dark: StandardMaterial3D
var m_white: StandardMaterial3D


func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, tp_only := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if tp_only:
		mi.layers = TP_LAYER
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, tp_only := false) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, mat, pos, tp_only)


func _ball(parent: Node3D, r: float, mat: Material, pos := Vector3.ZERO, scl := Vector3.ONE, tp_only := false) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	var mi := _mesh(parent, s, mat, pos, tp_only)
	mi.scale = scl
	return mi


## Sólido por secciones: cada anillo [y, medio ancho (x), medio fondo (z), desplazamiento z, desplazamiento x]
## alrededor del eje Y. Caras planas (low-poly), tapas arriba y abajo.
func _loft(parent: Node3D, rings: Array, mat: Material, sides := 12, pos := Vector3.ZERO, tp_only := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for r in rings:
		var row: Array = []
		for k in sides:
			var a := TAU * float(k) / float(sides)
			var cz: float = r[3] if r.size() > 3 else 0.0
			var cx: float = r[4] if r.size() > 4 else 0.0
			row.append(Vector3(cx + float(r[1]) * sin(a), float(r[0]), cz + float(r[2]) * cos(a)))
		pts.append(row)
	for i in range(rings.size() - 1):
		for k in sides:
			var k2 := (k + 1) % sides
			var A: Vector3 = pts[i][k]
			var B: Vector3 = pts[i + 1][k]
			var C: Vector3 = pts[i][k2]
			var D: Vector3 = pts[i + 1][k2]
			for v in [A, B, C, B, D, C]:
				st.add_vertex(v)
	for cap in [0, 1]:
		var row: Array = pts[0] if cap == 0 else pts[pts.size() - 1]
		var cen := Vector3.ZERO
		for v in row:
			cen += v
		cen /= float(sides)
		for k in sides:
			var k2 := (k + 1) % sides
			var verts: Array = [cen, row[k2], row[k]] if cap == 1 else [cen, row[k], row[k2]]
			for v in verts:
				st.add_vertex(v)
	st.generate_normals()
	return _mesh(parent, st.commit(), mat, pos, tp_only)


func build() -> void:
	m_skin = _mat(Color8(0xe0, 0xac, 0x86), 0.7)
	m_skin_dk = _mat(Color8(0xc9, 0x93, 0x6d), 0.7)
	m_shirt = _mat(Color8(0xe8, 0xe2, 0xcf), 0.75)
	m_jacket = _mat(Color8(0x1f, 0x5c, 0x3f), 0.6)
	m_jacket_dk = _mat(Color8(0x17, 0x47, 0x31), 0.65)
	m_pants = _mat(Color8(0x26, 0x27, 0x2c), 0.8)
	m_gold = _mat(Color8(0xd4, 0xaf, 0x37), 0.25, 0.85)
	m_hair = _mat(Color8(0x2a, 0x1d, 0x14), 0.9)
	m_tam = _mat(Color8(0xb2, 0x3b, 0x3b), 0.85)
	m_glove = _mat(Color8(0x1b, 0x1c, 0x1f), 0.6)
	m_shoe = _mat(Color8(0xf2, 0xf0, 0xe6), 0.5)
	m_sole = _mat(Color8(0x2a, 0x2b, 0x30), 0.9)
	m_dark = _mat(Color8(0x16, 0x12, 0x10), 0.4)
	m_white = _mat(Color8(0xf5, 0xf5, 0xf0), 0.5)

	hips = Node3D.new()
	hips.name = "Caderas"
	add_child(hips)
	# pelvis (crestas ilíacas → glúteos → ingle) con pantalón ancho y cinturón
	_loft(hips, [[-0.13, 0.175, 0.115, 0.01], [-0.06, 0.185, 0.125, 0.015], [0.02, 0.17, 0.11, 0.0], [0.07, 0.155, 0.1, 0.0]], m_pants, 12)
	_loft(hips, [[0.045, 0.158, 0.103], [0.075, 0.158, 0.103]], _mat(Color8(0x15, 0x15, 0x18), 0.5), 12)
	_box(hips, Vector3(0.04, 0.03, 0.012), m_gold, Vector3(0, 0.06, -0.106))

	spine = Node3D.new()
	spine.name = "Columna"
	spine.position = Vector3(0, SPINE_Y, 0)
	hips.add_child(spine)
	_build_torso()
	_build_head()
	for side in [-1.0, 1.0]:
		_build_leg(side)
		_build_arm(side)


func _build_torso() -> void:
	# caja torácica: cintura estrecha, pecho con caja costal ancha, línea de hombros
	var rings := [[0.0, 0.152, 0.098], [0.1, 0.15, 0.1], [0.2, 0.168, 0.11], [0.3, 0.195, 0.122], [0.38, 0.205, 0.118], [0.43, 0.185, 0.1], [0.46, 0.09, 0.07]]
	_loft(spine, rings, m_shirt, 12)
	# chaqueta abierta: espalda y costados verdes (un poco más grandes que el tronco)
	var jr := []
	for r in rings:
		jr.append([r[0], float(r[1]) + 0.014, float(r[2]) + 0.014, 0.004])
	_loft(spine, jr.slice(0, 6), m_jacket, 12)
	# la parte delantera se abre en V para enseñar la camiseta y la cadena
	_box(spine, Vector3(0.115, 0.36, 0.012), m_shirt, Vector3(0, 0.24, -0.126))
	for side in [-1.0, 1.0]:
		var lap := _box(spine, Vector3(0.07, 0.36, 0.03), m_jacket_dk, Vector3(side * 0.085, 0.23, -0.122))
		lap.rotation.z = side * -0.1
		_box(spine, Vector3(0.012, 0.11, 0.025), m_dark, Vector3(side * 0.045, 0.1, -0.128))  # bolsillo
	_loft(spine, [[0.41, 0.115, 0.09, 0.01], [0.455, 0.095, 0.08, 0.01]], m_jacket, 10)  # cuello alto de la chaqueta
	# cadena de oro y colgante
	var chain := TorusMesh.new()
	chain.inner_radius = 0.085
	chain.outer_radius = 0.096
	chain.ring_segments = 8
	var c := _mesh(spine, chain, m_gold, Vector3(0, 0.36, -0.07))
	c.rotation.x = PI / 2.0 - 0.45
	_box(spine, Vector3(0.032, 0.042, 0.012), m_gold, Vector3(0, 0.27, -0.128))
	# cuello (esternocleidomastoideo): más ancho en la base
	_loft(spine, [[0.44, 0.058, 0.055], [0.5, 0.048, 0.048], [0.54, 0.046, 0.046]], m_skin, 8)


func _build_head() -> void:
	var neck := Node3D.new()
	neck.name = "Cuello"
	neck.position = Vector3(0, 0.46, 0.0)
	spine.add_child(neck)
	head = Node3D.new()
	head.name = "Cabeza"
	head.position = Vector3(0, 0.06, 0.0)
	neck.add_child(head)
	# cráneo y mandíbula: del mentón (y=0) a la coronilla (y=0.22); cara hacia -Z
	_loft(head, [[0.0, 0.03, 0.045, -0.055], [0.025, 0.065, 0.07, -0.03], [0.06, 0.078, 0.092, -0.01], [0.105, 0.082, 0.1, 0.0], [0.15, 0.08, 0.1, 0.005], [0.195, 0.068, 0.085, 0.008], [0.222, 0.035, 0.05, 0.008]], m_skin, 12, Vector3.ZERO, true)
	# cara: nariz, ojos con párpado, cejas, boca, orejas, barba corta
	_box(head, Vector3(0.026, 0.05, 0.035), m_skin_dk, Vector3(0, 0.085, -0.108), true)
	_box(head, Vector3(0.036, 0.016, 0.02), m_skin_dk, Vector3(0, 0.062, -0.113), true)
	for side in [-1.0, 1.0]:
		_box(head, Vector3(0.03, 0.017, 0.01), m_white, Vector3(side * 0.04, 0.115, -0.1), true)
		_box(head, Vector3(0.013, 0.015, 0.01), m_dark, Vector3(side * 0.04, 0.115, -0.106), true)
		var br := _box(head, Vector3(0.045, 0.01, 0.014), m_hair, Vector3(side * 0.04, 0.138, -0.1), true)
		br.rotation.z = side * -0.12
		_box(head, Vector3(0.012, 0.045, 0.028), m_skin_dk, Vector3(side * 0.083, 0.1, 0.0), true)  # oreja
		_box(head, Vector3(0.028, 0.045, 0.012), m_skin_dk, Vector3(side * 0.05, 0.07, -0.098), true)  # pómulo
	_box(head, Vector3(0.052, 0.009, 0.012), _mat(Color8(0x8a, 0x4a, 0x3a), 0.6), Vector3(0, 0.035, -0.108), true)  # labios
	_box(head, Vector3(0.075, 0.03, 0.025), m_hair, Vector3(0, 0.012, -0.095), true)  # perilla
	# tam rojo con banda dorada y rastas (más largas por detrás)
	_loft(head, [[0.148, 0.098, 0.115, 0.012], [0.19, 0.1, 0.118, 0.012], [0.235, 0.09, 0.105, 0.012], [0.255, 0.05, 0.06, 0.012]], m_tam, 14, Vector3.ZERO, true)
	_loft(head, [[0.148, 0.103, 0.12, 0.012], [0.168, 0.103, 0.12, 0.012]], m_gold, 14, Vector3.ZERO, true)
	for li in 10:
		var ang := float(li) / 10.0 * TAU
		var lz := cos(ang)
		if lz < -0.3:
			continue
		var lock := _loft(head, [[0.0, 0.015, 0.015], [-0.12, 0.014, 0.014], [-0.24, 0.01, 0.01]], m_hair, 5, Vector3(sin(ang) * 0.098, 0.12, lz * 0.1 + 0.012), true)
		lock.rotation.x = -0.12 * lz


func _build_leg(side: float) -> void:
	var thigh := Node3D.new()
	thigh.position = Vector3(side * 0.09, 0.0, 0)
	hips.add_child(thigh)
	# muslo: cuádriceps ancho arriba, rodilla estrecha
	_loft(thigh, [[0.04, 0.092, 0.095], [-0.05, 0.09, 0.098, -0.005], [-0.15, 0.084, 0.09, -0.005], [-0.27, 0.07, 0.074, -0.005], [-THIGH, 0.056, 0.06]], m_pants, 10)
	var shin := Node3D.new()
	shin.position = Vector3(0, -THIGH, 0)
	thigh.add_child(shin)
	# pierna: gemelo abultado por detrás, tobillo fino; pantalón ancho
	_loft(shin, [[0.0, 0.058, 0.062], [-0.07, 0.064, 0.072, 0.012], [-0.17, 0.06, 0.066, 0.006], [-0.29, 0.05, 0.052], [-SHIN, 0.048, 0.05]], m_pants, 10)
	var foot := Node3D.new()
	foot.position = Vector3(0, -SHIN, 0)
	shin.add_child(foot)
	# zapatilla: suela, cuerpo, puntera redondeada, lengüeta roja, cordones
	_box(foot, Vector3(0.095, 0.026, 0.27), m_sole, Vector3(0, -0.062, -0.065))
	_loft(foot, [[-0.05, 0.047, 0.125, -0.07], [-0.0, 0.047, 0.12, -0.07], [0.03, 0.04, 0.085, -0.03]], m_shoe, 8)
	_ball(foot, 0.047, m_shoe, Vector3(0, -0.025, -0.17), Vector3(1, 0.7, 1.2))
	_box(foot, Vector3(0.06, 0.035, 0.06), _mat(Color8(0xb2, 0x3b, 0x3b), 0.6), Vector3(0, 0.03, -0.075))
	_box(foot, Vector3(0.05, 0.008, 0.07), m_white, Vector3(0, 0.0, -0.115))
	legs.append({"thigh": thigh, "shin": shin, "foot": foot, "side": side})


func _build_arm(side: float) -> void:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.205, 0.425, 0)
	spine.add_child(pivot)
	var upper := Node3D.new()
	spine.add_child(upper)
	# brazo: deltoides arriba, bíceps/tríceps, codo estrecho; manga de la chaqueta
	_loft(upper, [[0.05, 0.06, 0.06], [0.0, 0.066, 0.066], [-0.08, 0.06, 0.06, 0.0], [-0.18, 0.052, 0.052], [-UPPER, 0.046, 0.046]], m_jacket, 10, Vector3.ZERO, true)
	var fore := Node3D.new()
	spine.add_child(fore)
	# antebrazo: pliegue del codo, masa muscular, muñeca; puño con puño de goma
	_loft(fore, [[0.02, 0.046, 0.046], [-0.05, 0.05, 0.05], [-0.16, 0.042, 0.042], [-FORE + 0.01, 0.036, 0.036]], m_jacket, 10, Vector3.ZERO, true)
	_loft(fore, [[-FORE + 0.025, 0.04, 0.04], [-FORE - 0.005, 0.038, 0.038]], m_jacket_dk, 10, Vector3.ZERO, true)
	# mano: palma, dorso, cuatro dedos con tres falanges ligeramente curvos y pulgar
	var hand := Node3D.new()
	hand.position = Vector3(0, -FORE - 0.005, 0)
	fore.add_child(hand)
	_box(hand, Vector3(0.082, 0.085, 0.034), m_glove, Vector3(0, -0.044, 0), true)
	var fingers: Array = []  # [id] = [joints]; id 0..3 índice→meñique, 4 pulgar
	for fi in 4:
		var fx := -0.0295 + fi * 0.0197
		var fl: float = 0.07 - (0.008 if fi == 3 else 0.0) + (0.004 if fi == 1 or fi == 2 else 0.0)
		var cur: Node3D = hand
		var js: Array = []
		for ph in 3:
			var seg: float = fl * [0.46, 0.32, 0.22][ph]
			var j := Node3D.new()
			j.position = Vector3(fx, -0.088, -0.002) if ph == 0 else Vector3(0, -(fl * [0.46, 0.32, 0.22][ph - 1]), 0)
			cur.add_child(j)
			_box(j, Vector3(0.017, seg, 0.017), m_glove if ph == 0 else m_skin, Vector3(0, -seg / 2.0, 0), true)
			js.append(j)
			cur = j
		fingers.append(js)
	var tj: Array = []
	var tcur: Node3D = hand
	for ph in 2:
		var tseg: float = 0.03
		var j := Node3D.new()
		j.position = Vector3(-side * 0.046, -0.03, -0.012) if ph == 0 else Vector3(0, -0.03, 0)
		if ph == 0:
			j.rotation = Vector3(0.2, 0.0, side * 0.45)
		tcur.add_child(j)
		_box(j, Vector3(0.02, tseg, 0.02), m_glove if ph == 0 else m_skin, Vector3(0, -tseg / 2.0, 0), true)
		tj.append(j)
		tcur = j
	fingers.append(tj)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.009
	ring.outer_radius = 0.013
	var rg := _mesh(hand, ring, m_gold, Vector3(0.0, -0.1, -0.002), true)
	rg.scale = Vector3(1.1, 1.1, 1.1)
	arms.append({"pivot": pivot, "upper": upper, "fore": fore, "side": side, "fingers": fingers, "cur": [0.2, 0.22, 0.25, 0.3, 0.2]})


## Base con el eje -Y a lo largo de `dir` (hueso que cuelga hacia abajo) y la cara
## Z hacia `hint`.
func _aim(n: Node3D, dir: Vector3, hint: Vector3) -> void:
	var y := -dir.normalized()
	var x := hint.cross(y)
	if x.length() < 0.01:
		x = Vector3.RIGHT.cross(y)
	x = x.normalized()
	var z := x.cross(y).normalized()
	n.basis = Basis(x, y, z)


func _leg_ik(leg: Dictionary, hip_back: float, ankle_f: float, ankle_up: float, hip_y: float, toe: float) -> void:
	var H: float = hip_y - (ANKLE + ankle_up)
	var df: float = ankle_f + hip_back
	var D := clampf(sqrt(H * H + df * df), absf(THIGH - SHIN) + 0.02, THIGH + SHIN - 0.002)
	var beta := atan2(df, H)
	var cosg := clampf((THIGH * THIGH + SHIN * SHIN - D * D) / (2.0 * THIGH * SHIN), -1.0, 1.0)
	var gamma := acos(cosg)
	var cosa := clampf((THIGH * THIGH + D * D - SHIN * SHIN) / (2.0 * THIGH * D), -1.0, 1.0)
	var alpha := acos(cosa)
	var th := beta + alpha
	var sh := -(PI - gamma)
	(leg["thigh"] as Node3D).rotation = Vector3(th, 0.0, 0.0)
	(leg["shin"] as Node3D).rotation = Vector3(sh, 0.0, 0.0)
	(leg["foot"] as Node3D).rotation = Vector3(-(th + sh) + toe, 0.0, 0.0)


## `speed` = fracción de la velocidad de paseo (0..1.7); `crouch` = metros de agachado
## (0..0.8); `pitch` = hacia dónde mira la cabeza; `reach_world` = punto del mundo al
## que alarga la mano derecha (Vector3.INF = ninguno).
func animate(delta: float, bob_phase: float, speed: float, crouch: float, pitch: float, reach_world: Vector3, grasp: Array = []) -> void:
	if hips == null:
		return
	var sf := clampf(speed, 0.0, 1.7)
	_walk = bob_phase
	var c := clampf(crouch, 0.0, 0.8)
	var lean := clampf(c / 0.75, 0.0, 1.0) * 0.62
	var eye_y := 1.55 - c
	# posición del ojo respecto al pivote de la columna con el tronco inclinado `lean`
	var ey := EYE_LOCAL.y * cos(lean) + EYE_LOCAL.z * sin(lean)
	var ez := -EYE_LOCAL.y * sin(lean) + EYE_LOCAL.z * cos(lean)
	var hip_y := eye_y - ey - SPINE_Y
	var hip_back := -ez + 0.07 * clampf(c / 0.75, 0.0, 1.0)  # el tronco queda detrás de la cámara
	hips.position = Vector3(0, hip_y, hip_back)
	spine.rotation.x = -lean
	head.rotation.x = clampf(pitch, -1.3, 1.1) + lean
	# piernas: el tobillo oscila al caminar (columpio + elevación) y queda plano si se agacha
	var amp := 0.3 * minf(sf, 1.3) * (1.0 - clampf(c / 0.3, 0.0, 1.0))
	for leg in legs:
		var s: float = float(leg["side"])
		var ph := _walk + (0.0 if s < 0.0 else PI)
		var f := sin(ph) * amp
		var up := maxf(0.0, cos(ph)) * 0.09 * minf(sf, 1.0) * (1.0 - clampf(c / 0.3, 0.0, 1.0))
		_leg_ik(leg, hip_back, f, up, hip_y, up * 1.5)
	# brazos
	var root_basis := global_transform.basis
	for a in arms:
		var s: float = float(a["side"])
		var pivot := a["pivot"] as Node3D
		var sh_local := pivot.position
		var sh_world := spine.to_global(sh_local)
		var tgt_world: Vector3
		var pole := Vector3(s * 0.6, -0.2, 0.8)
		var swing := sin(_walk + (PI if s < 0.0 else 0.0)) * 0.22 * minf(sf, 1.3)
		tgt_world = sh_world + root_basis * Vector3(s * 0.04, -0.5, -0.03 - swing)
		if s > 0.0 and reach_world != Vector3.INF:
			tgt_world = reach_world
			pole = Vector3(0.5, -0.6, 0.5)
		var tgt := spine.to_local(tgt_world) - sh_local
		# el codo se dobla hacia fuera y atrás; en reposo la mano cuelga un poco flexionada
		var d := clampf(tgt.length(), 0.08, UPPER + FORE - 0.003)
		var dir := tgt.normalized()
		var aa := (UPPER * UPPER - FORE * FORE + d * d) / (2.0 * d)
		var hh := sqrt(maxf(UPPER * UPPER - aa * aa, 0.0))
		var pole_l := (spine.global_transform.basis.inverse() * (root_basis * pole))
		var perp := pole_l - dir * pole_l.dot(dir)
		perp = perp.normalized() if perp.length() > 0.001 else Vector3.BACK
		var elbow := dir * aa + perp * hh
		var hand := dir * d
		var u := a["upper"] as Node3D
		var fo := a["fore"] as Node3D
		u.position = sh_local
		_aim(u, elbow, perp)
		fo.position = sh_local + elbow
		_aim(fo, hand - elbow, perp)
		var goal: Array = grasp if (s > 0.0 and reach_world != Vector3.INF and grasp.size() == 5) else [0.2, 0.22, 0.25, 0.3, 0.2]
		var cur: Array = a["cur"]
		var ang := [1.15, 1.35, 0.95]
		for fid in 5:
			cur[fid] = lerpf(float(cur[fid]), float(goal[fid]), minf(1.0, delta * 10.0))
			var js: Array = (a["fingers"] as Array)[fid]
			for k in js.size():
				var w := 1.0 if fid < 4 else 0.55
				(js[k] as Node3D).rotation.x = CURL_SIGN * float(cur[fid]) * w * float(ang[k])
