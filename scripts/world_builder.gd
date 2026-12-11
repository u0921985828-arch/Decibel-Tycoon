extends Node3D
const WorldData = preload("res://scripts/world_data.gd")
const Interactable = preload("res://scripts/interactable.gd")
## WorldBuilder — puerto de la escena 3D del prototipo (sección
## "ESCENA 3D" del HTML). Construye el taller, el patio y las tres
## estaciones (dinamo, estantería de mejoras, mesa de diseño) como
## primitivas, igual que hacía THREE.js, y registra cada objeto
## tocable como un Interactable con su "type" (mismo concepto que
## userData allí). La lógica de juego no se toca desde aquí: solo se
## lee GameState para decidir qué pieza mostrar bloqueada o no.

@export var player_path: NodePath
var player: Node3D

var upgrade_meshes: Array = []
## Mejora que enseña ahora cada hueco de la balda, y si estaba sin comprar.
var _slot_upgrade: Array = []
var _slot_locked: Dictionary = {}
var _salvage_area: Interactable
var _van_node: Node3D
var _van_body_mat: StandardMaterial3D
var models_group: Node3D
var crank_pivot: Node3D
## {appliance_id: Node3D raíz} — para poder quitarlo del mapa al repararse
var _appliance_nodes: Dictionary = {}
var crank_target: float = 0.0

## ---------------- modo desarrollador: cajas de colisión ----------------
## F3 alterna una caja (wireframe) alrededor del AABB real de cada
## MeshInstance3D del mapa — para ver de un vistazo si algo está mal
## posicionado/hundido/flotando, sin tener que ir probando ángulos de
## cámara a mano cada vez
var _debug_box_nodes: Array = []
var _debug_boxes_built: bool = false
var _debug_boxes_visible: bool = false
var _wear: Dictionary = {"paredes": [], "estanterias": [], "banco": [], "suelo": []}
var _reform_areas: Dictionary = {}
## {tool_id: Node3D raíz} — se oculta hasta que la herramienta está comprada,
## para que el taller empiece vacío y se note cuando se monta cada una
var _tool_prop_nodes: Dictionary = {}
var _tool_labels: Dictionary = {}

const UPGRADE_COLORS := [Color(1.0, 0.54, 0.24), Color(0.24, 0.76, 1.0), Color(0.29, 0.87, 0.5), Color(0.71, 0.48, 1.0)]
const UPGRADE_Z_SLOTS := [-0.68, -0.22, 0.24, 0.70]
## Huecos de la balda. Hay más mejoras que sitio, así que la estantería
## enseña las cuatro que tocan ahora y cada hueco cambia de mejora según
## avanza la partida.
const SHELF_SLOTS := 4


func _ready() -> void:
	player = get_node(player_path)
	_group("Sala", _build_room)
	_group("Patio", _build_yard)
	_group("Panel_herramientas", _build_pegboard)
	_group("Estacion_dinamo", _build_bench_station)
	_group("Estacion_estanteria", _build_shelf_station)
	_group("Estacion_mesa_diseno", _build_table_station)
	_group("Estacion_proyectos", _build_projects_bench)
	_group("Estacion_escucha", _build_listening_booth)
	_group("Estacion_linea", _build_assembly_line)
	_build_found_appliances()
	_build_wear()
	_build_entrance_decor()
	_build_waypoints()
	_build_player_body()
	GameState.upgrade_bought.connect(func(_idx): _refresh_shelf())
	GameState.state_changed.connect(_refresh_shelf)
	GameState.model_built.connect(func(m): _add_model_prop(m))
	for m in GameState.models:
		_add_model_prop(m)
	GameState.tool_bought.connect(func(_id): _refresh_tool_props())
	GameState.state_changed.connect(_refresh_tool_props)
	_refresh_tool_props()


## Todo lo que construya `build` queda agrupado en un Node3D propio (mismas
## coordenadas de mundo, el grupo está en el origen), de modo que cada estación
## sea un objeto aislable: se puede medir, mover, ocultar o sacar en una hoja
## de modelos sin tocar su código de construcción.
func _group(group_name: String, build: Callable) -> Node3D:
	var first := get_child_count()
	build.call()
	var grp := Node3D.new()
	grp.name = group_name
	add_child(grp)
	var moved: Array = []
	for i in range(first, get_child_count() - 1):
		moved.append(get_child(i))
	for c in moved:
		c.reparent(grp, true)
	return grp


## Construye una pieza de mobiliario a partir de su plano (Blueprints.*, en mm).
func _build_blueprint(bp: Dictionary, origin: Vector3, rot_y := 0.0) -> Node3D:
	var root_n := Node3D.new()
	root_n.name = "Plano_" + String(bp["name"]).replace(" ", "_")
	add_child(root_n)
	root_n.position = origin
	root_n.rotation.y = rot_y
	var mats := {"metal": MAT_METAL, "metal_dark": MAT_METAL_DARK, "wood": MAT_WOOD, "plastic": MAT_PLASTIC, "rubber": MAT_RUBBER, "copper": MAT_COPPER}
	var cache := {}
	for part in bp["parts"]:
		var key = part["mat"]
		var m: Material
		if mats.has(key):
			m = mats[key]
		else:
			if not cache.has(key):
				cache[key] = _mat(Color.html(String(key)), 0.7)
			m = cache[key]
		var pos: Array = part["pos"]
		var sz: Array = part["size"]
		var node: MeshInstance3D
		if String(part["shape"]) == "cyl":
			node = _cyl(float(sz[0]) / 1000.0, float(sz[0]) / 1000.0, float(sz[1]) / 1000.0, m, 12, root_n)
		else:
			node = _box(float(sz[0]) / 1000.0, float(sz[1]) / 1000.0, float(sz[2]) / 1000.0, m, root_n)
		node.name = String(part["id"])
		node.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2])) / 1000.0
		if part.has("rot"):
			var r: Array = part["rot"]
			node.rotation_degrees = Vector3(float(r[0]), float(r[1]), float(r[2]))
	return root_n


## ---------------- helpers de primitivas ----------------

func _mat(color: Color, rough: float = 0.6, metal: float = 0.0, emissive: Color = Color.BLACK, emissive_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emissive_energy > 0.0:
		m.emission_enabled = true
		m.emission = emissive
		m.emission_energy_multiplier = emissive_energy
	return m


func _glow_mat(color: Color, intensity: float = 0.55) -> StandardMaterial3D:
	return _mat(color, 0.4, 0.0, color, intensity)


func _mesh_instance(mesh: Mesh, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _box(w: float, h: float, d: float, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d)
	return _mesh_instance(bm, mat, parent)


# "caja" con esquinas y aristas redondeadas — ninguna de las mallas
# primitivas de Godot tiene bisel, así que se aproxima con una cápsula
# (cilindro con casquetes esféricos) escalada de forma no uniforme en
# X/Z: da bordes curvos en los 3 ejes en vez del canto vivo de un
# BoxMesh, que es lo que se leía como "todo muy cuadrado"
func _rbox(w: float, h: float, d: float, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var base_r: float = min(w, d) / 2.0
	var cm := CapsuleMesh.new()
	cm.radius = base_r
	cm.height = maxf(h, base_r * 2.0 + 0.001)
	var mi := _mesh_instance(cm, mat, parent)
	mi.scale = Vector3(w / (base_r * 2.0), 1.0, d / (base_r * 2.0))
	return mi


func _cyl(top_r: float, bottom_r: float, h: float, mat: Material, segs: int = 12, parent: Node3D = self) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = segs
	return _mesh_instance(cm, mat, parent)


func _cone(r: float, h: float, mat: Material, segs: int = 14, parent: Node3D = self) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	return _mesh_instance(cm, mat, parent)


func _sphere(r: float, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	return _mesh_instance(sm, mat, parent)


func _torus(r: float, tube: float, mat: Material, segs: int = 16, parent: Node3D = self) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = max(0.001, r - tube)
	tm.outer_radius = r + tube
	tm.rings = segs
	return _mesh_instance(tm, mat, parent)


## vara/brazo recto entre dos puntos — evita cabezas de lámpara u otras
## piezas "flotando" desconectadas de su base por falta de una pieza
## que las una visualmente
const POWER_STRIP_POS := Vector3(-2.2, 0.02, -4.45)
const POWER_STRIP_IN := Vector3(-2.0, 0.05, -4.42)


func _run_cable(points: Array, mat: Material) -> void:
	for i in range(points.size() - 1):
		_rod_between(points[i], points[i + 1], 0.008, mat)


func _build_power_run(start: Vector3, points: Array, mat: Material) -> void:
	var chain: Array = [start]
	chain.append_array(points)
	chain.append(POWER_STRIP_IN)
	_run_cable(chain, mat)


func _rod_between(a: Vector3, b: Vector3, radius: float, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var diff := b - a
	var rod := _cyl(radius, radius, diff.length(), mat, 8, parent)
	rod.position = (a + b) * 0.5
	var y_axis := diff.normalized()
	var ref := Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var x_axis := y_axis.cross(ref).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	rod.transform.basis = Basis(x_axis, y_axis, z_axis)
	return rod


func _plane(w: float, h: float, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	var mi := _mesh_instance(pm, mat, parent)
	return mi


func _bulb_light(pos: Vector3, color: Color = Color(1.0, 0.79, 0.54), energy: float = 0.4, range_: float = 9.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_
	l.position = pos
	add_child(l)
	var bulb := _sphere(0.06, _mat(Color(1, 0.95, 0.8), 0.4, 0.0, Color(1.0, 0.87, 0.53), 1.0))
	bulb.position = pos


func _interactable(mesh_inst: Node3D, type: String, label: String, extra: Dictionary = {}) -> Interactable:
	var area := Interactable.new()
	area.interact_type = type
	area.label = label
	if extra.has("upgrade_idx"):
		area.upgrade_idx = extra["upgrade_idx"]
	if extra.has("waypoint_key"):
		area.waypoint_key = extra["waypoint_key"]
	add_child(area)
	area.global_position = mesh_inst.global_position if mesh_inst is Node3D else Vector3.ZERO
	mesh_inst.get_parent().remove_child(mesh_inst)
	area.add_child(mesh_inst)
	mesh_inst.position = Vector3.ZERO
	area.visual = mesh_inst
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = extra.get("shape_size", Vector3(0.36, 0.36, 0.36))
	shape.shape = box_shape
	area.add_child(shape)
	return area


## ---------------- materiales reutilizables ----------------

var MAT_WOOD: StandardMaterial3D
var MAT_METAL: StandardMaterial3D
var MAT_METAL_DARK: StandardMaterial3D
var MAT_PLASTIC: StandardMaterial3D
var MAT_RUBBER: StandardMaterial3D
var MAT_COPPER: StandardMaterial3D
var MAT_CARDBOARD: StandardMaterial3D
var MAT_GLASS: StandardMaterial3D
var MAT_WALL: StandardMaterial3D
var MAT_FLOOR: StandardMaterial3D
var MAT_CEIL: StandardMaterial3D

func _film_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := _mat(color, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = alpha
	return m


func _blob_mesh(rx: float, ry: float, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := 14
	var pts: Array[Vector2] = []
	for i in n:
		var a := TAU * float(i) / n
		var r := 0.55 + rng.randf() * 0.45
		pts.append(Vector2(cos(a) * rx * r, sin(a) * ry * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for i in n:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(pts[i].x, pts[i].y, 0.0))
		st.add_vertex(Vector3(pts[(i + 1) % n].x, pts[(i + 1) % n].y, 0.0))
	return st.commit()


func _build_wear() -> void:
	var room: Dictionary = WorldData.ROOM
	var stain := _film_mat(Color(0.55, 0.45, 0.3), 0.22)
	stain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for sp in [[-2.8, 1.6, 0.45, 0.32, 11], [-1.0, 0.8, 0.7, 0.5, 23], [2.4, 2.2, 0.35, 0.25, 37]]:
		var s := MeshInstance3D.new()
		s.mesh = _blob_mesh(sp[2], sp[3], sp[4])
		s.material_override = stain
		s.position = Vector3(sp[0], sp[1], -room.d / 2.0 + 0.012)
		add_child(s)
		_wear["paredes"].append(s)
	var side_stain := MeshInstance3D.new()
	side_stain.mesh = _blob_mesh(0.5, 0.38, 53)
	side_stain.material_override = stain
	side_stain.rotation = Vector3(0.0, -PI / 2.0, 0.0)
	side_stain.position = Vector3(room.w / 2.0 - 0.012, 2.5, 1.2)
	add_child(side_stain)
	_wear["paredes"].append(side_stain)

	var dust := _film_mat(Color(0.72, 0.7, 0.62), 0.35)
	for s in range(3):
		var shelf_dust := _box(0.6, 0.008, 2.0, dust)
		shelf_dust.position = Vector3(WorldData.SHELF_X, 0.58 + s * 0.75, 0.0)
		_wear["estanterias"].append(shelf_dust)
	var bench_dust := _box(2.05, 0.008, 0.8, dust)
	bench_dust.position = Vector3(0.0, 0.904, WorldData.BENCH_Z)
	_wear["banco"].append(bench_dust)
	var table_dust := _box(0.9, 0.008, 1.85, dust)
	table_dust.position = Vector3(WorldData.TABLE_X - 0.3, 0.854, 0.0)
	_wear["banco"].append(table_dust)

	var paper := _mat(Color8(0xe9, 0xe6, 0xdc), 0.95)
	for pp in [[1.75, WorldData.BENCH_Z + 0.9, 0.05], [1.6, WorldData.BENCH_Z + 0.6, 0.04], [1.95, WorldData.BENCH_Z + 1.1, 0.035]]:
		var ball := _sphere(pp[2], paper)
		ball.position = Vector3(pp[0], pp[2], pp[1])
		_wear["suelo"].append(ball)
	_build_reform_plates()
	_apply_reforms()
	GameState.reform_bought.connect(func(_id): _apply_reforms())
	GameState.state_changed.connect(_apply_reforms)


func _build_reform_plates() -> void:
	var room: Dictionary = WorldData.ROOM
	var brass := _glow_mat(Color8(0xff, 0xc8, 0x5a), 0.35)
	var placas := [
		{"id": "paredes", "pos": Vector3(-3.7, 1.2, -room.d / 2.0 + 0.02), "rot": 0.0},
		{"id": "estanterias", "pos": Vector3(-room.w / 2.0 + 0.02, 1.2, 2.5), "rot": PI / 2.0},
		{"id": "banco", "pos": Vector3(2.8, 1.2, -room.d / 2.0 + 0.02), "rot": 0.0},
		{"id": "suelo", "pos": Vector3(room.w / 2.0 - 0.02, 1.2, -3.6), "rot": -PI / 2.0},
	]
	for pl in placas:
		var rid: String = pl["id"]
		var area := Interactable.new()
		area.interact_type = "reform"
		area.reform_id = rid
		add_child(area)
		area.position = pl["pos"]
		var mi := _box(0.14, 0.1, 0.02, brass, area)
		mi.rotation.y = pl["rot"]
		area.visual = mi
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(0.18, 0.14, 0.06)
		shape.shape = box_shape
		area.add_child(shape)
		_reform_areas[rid] = area


## La furgoneta "acaba de traer" el lote: rebote de suspensión + faros que
## destellan un momento, para que el lote no aparezca de la nada en el
## contenedor sin que se note nada en el patio (PENDIENTE.md sección B).
func _van_arrival_fx() -> void:
	if not is_instance_valid(_van_node):
		return
	var base_y: float = _van_node.position.y
	var tw := create_tween()
	tw.tween_property(_van_node, "position:y", base_y - 0.04, 0.08)
	tw.tween_property(_van_node, "position:y", base_y, 0.3).set_trans(Tween.TRANS_BOUNCE)
	if _van_body_mat:
		var orig_energy: float = _van_body_mat.emission_energy_multiplier
		var orig_enabled: bool = _van_body_mat.emission_enabled
		_van_body_mat.emission_enabled = true
		_van_body_mat.emission = Color(1.0, 1.0, 0.9)
		_van_body_mat.emission_energy_multiplier = 1.2
		var tw2 := create_tween()
		tw2.tween_interval(0.5)
		tw2.tween_callback(func():
			_van_body_mat.emission_enabled = orig_enabled
			_van_body_mat.emission_energy_multiplier = orig_energy)


## Cada herramienta solo se ve montada junto a su caja una vez comprada;
## antes, la caja está pero el banco de al lado se ve vacío.
func _refresh_tool_props() -> void:
	for tool_id in _tool_prop_nodes:
		var node: Node3D = _tool_prop_nodes[tool_id]
		if is_instance_valid(node):
			node.visible = GameState.tools_bought.get(tool_id, false)
	for tool_id in _tool_labels:
		var lbl: Label3D = _tool_labels[tool_id]
		if is_instance_valid(lbl):
			lbl.modulate = Color(1, 1, 1) if GameState.tools_bought.get(tool_id, false) else Color(0.55, 0.62, 0.75)


func _apply_reforms() -> void:
	for r in GameState.REFORMS_DEF:
		var rid: String = r["id"]
		var done: bool = GameState.reforms_done.get(rid, false)
		for node in _wear.get(rid, []):
			(node as Node3D).visible = not done
		var area: Interactable = _reform_areas.get(rid)
		if area:
			area.label = ("Reformado: " if done else "Reformar: ") + r["name"] + ("" if done else " (" + str(GameState.reform_cost(rid)) + " W) · " + r["desc"])


func _ensure_mats() -> void:
	if MAT_WOOD:
		return
	MAT_WOOD = _mat(Color8(0xb9, 0x7a, 0x3f), 0.75)
	MAT_METAL = _mat(Color8(0xc7, 0xcc, 0xd6), 0.3, 0.5)
	MAT_METAL_DARK = _mat(Color8(0x6b, 0x76, 0x86), 0.35, 0.45)
	MAT_PLASTIC = _mat(Color8(0x3b, 0x3f, 0x48), 0.55)
	MAT_RUBBER = _mat(Color8(0x2a, 0x2b, 0x30), 0.9)
	MAT_COPPER = _mat(Color8(0xe0, 0x8a, 0x3a), 0.28, 0.55)
	MAT_CARDBOARD = _mat(Color8(0xd9, 0xab, 0x6e), 0.9)
	MAT_GLASS = _mat(Color(0.875, 0.961, 1.0, 0.35), 0.3)
	MAT_GLASS.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	MAT_WALL = _mat(Color8(0xff, 0xf0, 0xd6), 0.95)
	MAT_FLOOR = _mat(Color8(0xe7, 0xc0, 0x8a), 0.8)
	MAT_CEIL = _mat(Color8(0xff, 0xff, 0xff), 0.9)


## ---------------- contenedor de desguace (patio) ----------------

## Contenedor metálico junto a la furgoneta: es donde llegan los lotes de
## aparatos viejos. Va fuera a propósito, para que el patio tenga un motivo.
func _build_salvage_bin() -> void:
	var z: float = WorldData.SALVAGE_POS.z
	var x: float = WorldData.SALVAGE_POS.x
	var bin := Node3D.new()
	add_child(bin)
	var body := _box(1.3, 0.95, 0.9, _mat(Color8(0x4e, 0x5a, 0x4a), 0.85), bin)
	body.position = Vector3(0, 0.48, 0)
	# chapa de refuerzo y pestañas de los lados, para que no sea una caja lisa
	for sx in [-0.45, 0.0, 0.45]:
		var rib := _box(0.06, 0.95, 0.92, _mat(Color8(0x3f, 0x49, 0x3c), 0.9), bin)
		rib.position = Vector3(sx, 0.48, 0)
	for sx in [-0.68, 0.68]:
		var ear := _box(0.08, 0.2, 0.2, MAT_METAL_DARK, bin)
		ear.position = Vector3(sx, 0.78, 0)
	# tapa entreabierta: se ve que dentro hay algo
	var lid := _box(1.34, 0.07, 0.94, _mat(Color8(0x5c, 0x69, 0x57), 0.8), bin)
	lid.position = Vector3(0.1, 1.02, -0.12)
	lid.rotation.x = -0.22
	# un cono y un panel asomando
	var junk_cone := _cyl(0.17, 0.05, 0.12, _mat(Color8(0xc7, 0xcc, 0xd6), 0.7), 14, bin)
	junk_cone.position = Vector3(-0.3, 0.98, 0.18)
	junk_cone.rotation = Vector3(0.5, 0.0, 0.3)
	var junk_panel := _box(0.5, 0.03, 0.34, MAT_CARDBOARD, bin)
	junk_panel.position = Vector3(0.25, 0.99, 0.2)
	junk_panel.rotation = Vector3(0.1, 0.4, -0.25)
	bin.position = Vector3(x, 0.0, z)
	bin.rotation.y = -0.12

	var area := Interactable.new()
	area.interact_type = "salvage"
	add_child(area)
	area.position = Vector3(x, 0.6, z)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.5, 1.4, 1.2)
	shape.shape = box_shape
	area.add_child(shape)
	_salvage_area = area
	_refresh_salvage_label()
	GameState.salvage_arrived.connect(func(_n): _refresh_salvage_label())
	GameState.state_changed.connect(_refresh_salvage_label)

	_build_toolbox(Vector3(x - 0.9, 0.0, z), "desguace", "Caja de herramientas (desguace)")


## Caja de herramientas pequeña junto a un puesto: abre la hoja de
## herramientas de ESE puesto (equipar/desequipar).
func _build_toolbox(pos: Vector3, station: String, label: String) -> void:
	var box_mesh := _box(0.35, 0.22, 0.22, _mat(Color8(0xc0, 0x30, 0x30), 0.75))
	box_mesh.position = pos + Vector3(0, 0.3, 0)
	var lid := _box(0.37, 0.04, 0.24, MAT_METAL_DARK)
	lid.position = pos + Vector3(0, 0.42, 0)

	var area := Interactable.new()
	area.interact_type = "tools"
	area.station_id = station
	area.label = label
	add_child(area)
	area.position = pos + Vector3(0, 0.35, 0)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.5, 0.5, 0.4)
	shape.shape = box_shape
	area.add_child(shape)


## El rótulo dice lo que se puede hacer ahora: cuántos lotes esperan, o que
## el puesto está ocupado desmontando.
func _refresh_salvage_label() -> void:
	if not is_instance_valid(_salvage_area):
		return
	if GameState.station_busy("desguace"):
		_salvage_area.label = "Desguace: desmontando…"
	elif GameState.salvage_waiting > 0:
		_salvage_area.label = "Desguazar %d lote%s · %s" % [
			GameState.salvage_waiting,
			"" if GameState.salvage_waiting == 1 else "s",
			str(GameState.current_lot()["name"])]
	else:
		_salvage_area.label = "Contenedor de desguace (vacío)"


## ---------------- sala base ----------------

func _build_room() -> void:
	_ensure_mats()
	var room: Dictionary = WorldData.ROOM

	# un plano horizontal ya mira hacia +Y (arriba) sin rotación: el
	# suelo no necesita ninguna. El techo, en cambio, necesita 180° (no
	# 90°) para mirar hacia abajo sin quedar de canto como una lámina
	# vertical gigante que tapaba todo el cielo
	var floor_mesh := _plane(room.w, room.d, MAT_FLOOR)

	var ceil_mesh := _plane(room.w, room.d, MAT_CEIL)
	ceil_mesh.rotation.x = PI
	ceil_mesh.position.y = room.h

	_wall(room.w, room.h, Vector3(0.0, room.h / 2.0, -room.d / 2.0), 0.0)
	_wall(room.d, room.h, Vector3(-room.w / 2.0, room.h / 2.0, 0.0), PI / 2.0)
	_wall(room.d, room.h, Vector3(room.w / 2.0, room.h / 2.0, 0.0), -PI / 2.0)

	for cx in [-room.w / 2.0, room.w / 2.0]:
		for cz in [-room.d / 2.0, room.d / 2.0]:
			var beam := _box(0.12, room.h, 0.12, MAT_METAL_DARK)
			beam.position = Vector3(cx * 0.985, room.h / 2.0, cz * 0.985)

	var door_w: float = WorldData.DOOR_W
	var door_h: float = WorldData.DOOR_H
	var side_seg_w: float = (room.w - door_w) / 2.0
	var side_seg_x: float = (door_w + side_seg_w) / 2.0
	_wall(side_seg_w, room.h, Vector3(-side_seg_x, room.h / 2.0, room.d / 2.0), PI)
	_wall(side_seg_w, room.h, Vector3(side_seg_x, room.h / 2.0, room.d / 2.0), PI)
	var lintel := _box(door_w, room.h - door_h, 0.25, MAT_WALL)
	lintel.position = Vector3(0.0, door_h + (room.h - door_h) / 2.0, room.d / 2.0)
	var frame_l := _box(0.1, door_h, 0.3, MAT_METAL_DARK)
	frame_l.position = Vector3(-door_w / 2.0, door_h / 2.0, room.d / 2.0)
	var frame_r := _box(0.1, door_h, 0.3, MAT_METAL_DARK)
	frame_r.position = Vector3(door_w / 2.0, door_h / 2.0, room.d / 2.0)

	var sign_ring := _torus(0.55, 0.08, _glow_mat(Color8(0xff, 0x6a, 0x3d), 0.4), 20)
	sign_ring.rotation.x = PI / 2.0
	sign_ring.position = Vector3(0.0, door_h + 0.55, room.d / 2.0 - 0.05)
	var sign_cone := _cone(0.5, 0.35, _mat(Color8(0x2b, 0x2d, 0x33), 0.5), 20)
	sign_cone.rotation.x = PI / 2.0
	sign_cone.position = Vector3(0.0, door_h + 0.55, room.d / 2.0 - 0.02)

	# ventana lateral — montada en la pared lateral derecha (no en la
	# trasera, que es donde quedaba antes pese al nombre), con el marco
	# y el cristal orientados en el mismo plano que esa pared (ry=-90°)
	var win_frame := _box(0.06, 1.1, 1.6, MAT_METAL_DARK)
	win_frame.position = Vector3(room.w / 2.0 - 0.03, 1.9, -1.6)
	var win_glass := _plane(1.4, 0.9, MAT_GLASS)
	win_glass.rotation = Vector3(PI / 2.0, -PI / 2.0, 0.0)
	win_glass.position = Vector3(room.w / 2.0 - 0.065, 1.9, -1.6)

	# conducto de ventilación — acortarlo sin más no bastaba: a x=-1.5
	# seguía corriendo por el centro del techo, casi en línea con la
	# cámara del spawn, así que de cerca se veía igual de gigante en
	# diagonal (lo prueba una captura con el conducto anulado: el "haz"
	# desaparecía del todo). Un conducto real corre pegado a una pared,
	# no por el centro de la sala — lo muevo contra la pared izquierda
	# y lo dejo solo sobre la zona de trabajo del fondo, lejos del
	# pasillo de entrada donde se para el jugador.
	var duct := _box(0.3, 0.25, 4.4, MAT_METAL)
	duct.position = Vector3(-room.w / 2.0 + 0.35, room.h - 0.2, -2.6)

	# lámparas colgantes
	for p in [[-2.2, -2.8], [0.0, -2.6], [2.2, -0.2], [-1.4, 2.4]]:
		var shade := _cone(0.22, 0.18, MAT_METAL_DARK, 16)
		shade.position = Vector3(p[0], room.h - 0.62, p[1])
		_bulb_light(Vector3(p[0], room.h - 0.72, p[1]), Color8(0xff, 0xe3, 0xb0), 0.35, 7.0)

	# luz ambiental principal — energías recalibradas a la escala de
	# Godot (los valores del Three.js original sobreexponían la sala:
	# allí 0.9-1.1 es moderado, aquí ya es luz muy intensa)
	var key := DirectionalLight3D.new()
	key.light_color = Color8(0xff, 0xf6, 0xdf)
	key.light_energy = 0.55
	key.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	# sombras en la luz principal: dan volumen real a las piezas en vez
	# del aspecto "plano" de solo luz ambiental + bombillas sin sombra
	key.shadow_enabled = true
	add_child(key)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color8(0xbf, 0xe6, 0xf5)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color8(0xff, 0xd9, 0xa0)
	e.ambient_light_energy = 0.18
	e.fog_enabled = true
	e.fog_light_color = Color8(0xbf, 0xe6, 0xf5)
	e.fog_density = 0.03
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# brillo sutil (glow) para las bombillas/leds/cadena de oro — un
	# toque de postprocesado que no depende de SSAO/SDFGI (no disponibles
	# en el renderer "mobile" de este proyecto, solo en Forward+)
	# intensity/strength altos (0.5/0.9) saturaban a blanco puro el patio
	# visto desde dentro por las rendijas de la puerta — el umbral HDR no
	# lo arregla (probado hasta 2.5 sin cambio visible), es la intensidad
	# del glow la que sobreexpone un área grande de cielo de fondo
	e.glow_enabled = true
	e.glow_intensity = 0.15
	e.glow_bloom = 0.05
	e.glow_strength = 0.5
	e.glow_hdr_threshold = 1.0
	# identidad visual pedida: lo más cercano posible a Synty POLYGON /
	# Schedule 1 (bloques de color planos, sin texturas, muy saturados) —
	# ya se construye así (primitivas + StandardMaterial3D sin textura,
	# rugosidad ~0.6 uniforme), pero el ajuste de color anterior se
	# quedaba corto: 1.05/1.08 seguía leyendo pastel/lavado, no el toque
	# "de juguete" saturado de esas referencias. Verificado en capturas
	# antes/después (style_before.png / style_after.png) sin clipping.
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.12
	e.adjustment_saturation = 1.25
	env.environment = e
	add_child(env)


func _wall(w: float, h: float, pos: Vector3, ry: float) -> void:
	var seg := _plane(w, h, MAT_WALL)
	# un plano por defecto queda horizontal (normal +Y): hay que
	# levantarlo a vertical con rotation.x=90° antes de orientarlo con
	# ry, o la pared entera queda invisible (normal mirando al techo/
	# suelo en vez de hacia la sala)
	seg.rotation = Vector3(PI / 2.0, ry, 0.0)
	seg.position = pos
	var base := _box(w, 0.12, 0.035, MAT_METAL_DARK)
	base.rotation.y = ry
	base.position = pos + Vector3(0.0, -h / 2.0 + 0.06, 0.0)


## ---------------- patio exterior ----------------

func _build_yard() -> void:
	var yard_z0: float = WorldData.YARD_Z0
	var yard_z1: float = WorldData.YARD_Z1
	var yard_w: float = WorldData.YARD_W

	# un plano horizontal ya mira hacia +Y sin rotación (ver fix del suelo
	# interior): este quedaba de canto, como una lámina vertical, en vez
	# de ser el suelo del patio
	var ground := _plane(yard_w, yard_z1 - yard_z0, _mat(Color8(0x8a, 0x8f, 0x96), 0.95))
	ground.position = Vector3(0.0, 0.0, yard_z0 + (yard_z1 - yard_z0) / 2.0)

	for p in [[-yard_w / 2.0, 0.0], [yard_w / 2.0, 0.0]]:
		var rail := _box(0.04, 0.06, yard_z1 - yard_z0, MAT_METAL_DARK)
		rail.position = Vector3(p[0], 0.95, yard_z0 + (yard_z1 - yard_z0) / 2.0)
		var fz := yard_z0
		while fz < yard_z1:
			var post := _box(0.05, 1.1, 0.05, MAT_METAL_DARK)
			post.position = Vector3(p[0], 0.55, fz)
			fz += 1.2

	# furgoneta de reparto — tamaño real de furgoneta de carga compacta
	# (p. ej. Citroën Nemo / Fiat Fiorino: ~3.9 m de largo, ~1.75 m de
	# ancho, techo a ~1.7 m). El primer ajuste de esta sesión (ver
	# YARD_VAN_FOOT) acertó la altura pero no el largo (3.2 m de punta a
	# punta en vez de 3.9): con esa proporción tan corta para lo alta que
	# es, de perfil lee como un cubo de juguete en vez de una furgoneta.
	var van := Node3D.new()
	add_child(van)
	var van_body := _box(2.9, 1.4, 1.75, _mat(Color8(0x3e, 0xc1, 0xff), 0.5), van)
	van_body.position = Vector3(0.0, 1.36, 0.0)
	var van_cab := _box(1.1, 1.2, 1.7, _mat(Color8(0xdf, 0xef, 0xfa), 0.5), van)
	van_cab.position = Vector3(1.9, 1.26, 0.0)
	for wp in [[-0.85, 0.8], [-0.85, -0.8], [1.6, 0.8], [1.6, -0.8]]:
		var wheel := _cyl(0.33, 0.33, 0.22, _mat(Color8(0x1b, 0x1c, 0x1f), 0.9), 16, van)
		# la furgoneta avanza en X (van_cab está en +X); una rueda
		# necesita su eje (el Y del cilindro por defecto) alineado con Z
		# (el ancho de vía), no con X — rotation.z la dejaba con la cara
		# plana mirando al frente, como un platillo pegado al parachoques,
		# en vez de verse de perfil como una rueda real
		wheel.rotation.x = PI / 2.0
		wheel.position = Vector3(wp[0], 0.33, wp[1])
		# arco de rueda oscuro tras el neumático (el cuerpo era una caja
		# plana con las ruedas pegadas debajo), tapacubos con tornillos y
		# faldón de barro: así la rueda "entra" en la carrocería
		var side_sign: float = 1.0 if wp[1] > 0.0 else -1.0
		var arch := _cyl(0.42, 0.42, 0.03, _mat(Color8(0x14, 0x15, 0x18), 0.9), 18, van)
		arch.rotation.x = PI / 2.0
		arch.position = Vector3(wp[0], 0.52, side_sign * 0.89)
		var hub := _cyl(0.15, 0.15, 0.02, MAT_METAL, 14, van)
		hub.rotation.x = PI / 2.0
		hub.position = Vector3(wp[0], 0.33, side_sign * 0.915)
		for lug in range(5):
			var la: float = TAU * lug / 5.0
			var bolt2 := _cyl(0.012, 0.012, 0.012, MAT_METAL_DARK, 6, van)
			bolt2.rotation.x = PI / 2.0
			bolt2.position = Vector3(wp[0] + cos(la) * 0.08, 0.33 + sin(la) * 0.08, side_sign * 0.93)
		var flap := _box(0.16, 0.2, 0.02, _mat(Color8(0x14, 0x15, 0x18), 0.9), van)
		flap.position = Vector3(wp[0] - 0.4, 0.42, side_sign * 0.88)
	# detalle real de furgoneta — hasta ahora eran dos cajas lisas sin
	# nada que las leyera como vehículo (ni parabrisas, ni faros, ni
	# ventanas, ni parachoques): con la proporción ya arreglada pero sin
	# ningún rasgo, seguía leyendo como un bloque sin forma
	var glass_mat := _mat(Color8(0x16, 0x2a, 0x38), 0.15)
	var trim_mat := _mat(Color8(0x2a, 0x2d, 0x32), 0.4)
	var headlight_mat := _glow_mat(Color8(0xff, 0xf4, 0xd0), 0.5)
	var taillight_mat := _glow_mat(Color8(0xff, 0x3b, 0x30), 0.5)

	# parabrisas — cara frontal superior de la cabina, inclinado hacia
	# atrás como uno real, no vertical y a plomo con el morro
	var windshield := _box(0.03, 0.55, 1.5, glass_mat, van)
	windshield.position = Vector3(2.18, 1.58, 0.0)
	windshield.rotation.z = -0.3

	# ventanas laterales de la cabina, una por lado
	for side in [-1.0, 1.0]:
		var side_win := _box(0.55, 0.42, 0.03, glass_mat, van)
		side_win.position = Vector3(1.85, 1.55, side * 0.865)
		# retrovisor — brazo + espejo, a la altura del parabrisas
		var mirror_arm := _box(0.12, 0.03, 0.03, trim_mat, van)
		mirror_arm.position = Vector3(2.15, 1.45, side * 0.92)
		var mirror_head := _box(0.04, 0.1, 0.08, trim_mat, van)
		mirror_head.position = Vector3(2.15, 1.45, side * 0.98)

	# rejilla + parachoques delantero
	var grille := _box(0.03, 0.3, 1.1, MAT_METAL_DARK, van)
	grille.position = Vector3(2.47, 0.95, 0.0)
	var bumper_f := _box(0.08, 0.16, 1.68, trim_mat, van)
	bumper_f.position = Vector3(2.49, 0.45, 0.0)
	# faros, un bloque a cada lado de la rejilla
	for side in [-1.0, 1.0]:
		var headlight := _box(0.03, 0.14, 0.22, headlight_mat, van)
		headlight.position = Vector3(2.48, 0.75, side * 0.65)

	# parachoques trasero + pilotos
	var bumper_r := _box(0.08, 0.16, 1.72, trim_mat, van)
	bumper_r.position = Vector3(-1.49, 0.45, 0.0)
	for side in [-1.0, 1.0]:
		var taillight := _box(0.03, 0.18, 0.16, taillight_mat, van)
		taillight.position = Vector3(-1.48, 1.0, side * 0.72)

	# junta de la puerta de carga trasera + línea de la puerta lateral
	# corredera (tiras finas en relieve — sin esto el lateral era una
	# pared lisa sin ninguna marca que la leyera como carrocería)
	var rear_seam := _box(0.02, 1.3, 0.02, trim_mat, van)
	rear_seam.position = Vector3(-1.46, 1.36, 0.0)
	var side_door_line := _box(1.6, 0.03, 0.02, trim_mat, van)
	side_door_line.position = Vector3(-0.1, 1.05, 0.875)
	var side_door_line2 := _box(1.6, 0.03, 0.02, trim_mat, van)
	side_door_line2.position = Vector3(-0.1, 1.05, -0.875)

	van.position = Vector3(-2.1, 0.0, yard_z0 + 2.2)
	van.rotation.y = 0.1
	_van_node = van
	_van_body_mat = van_body.material_override as StandardMaterial3D

	# guantera: historia del dueño anterior del taller (PENDIENTE.md sección B)
	var glove_area := Interactable.new()
	glove_area.interact_type = "glovebox"
	glove_area.label = "Abrir la guantera"
	van.add_child(glove_area)
	glove_area.position = Vector3(1.75, 1.0, 0.45)
	var glove_mesh := _box(0.1, 0.06, 0.05, MAT_PLASTIC, glove_area)
	glove_area.visual = glove_mesh
	var glove_shape := CollisionShape3D.new()
	var glove_box := BoxShape3D.new()
	glove_box.size = Vector3(0.3, 0.3, 0.3)
	glove_shape.shape = glove_box
	glove_area.add_child(glove_shape)

	# farola — el brazo faltaba por completo: la bombilla quedaba a
	# 0.45m del poste, flotando en el aire sin nada que la sostuviera
	var lamp_post := _cyl(0.04, 0.06, 2.4, MAT_METAL_DARK, 10)
	lamp_post.position = Vector3(2.4, 1.2, yard_z0 + 1.6)
	_rod_between(Vector3(2.4, 2.35, yard_z0 + 1.6), Vector3(2.85, 2.3, yard_z0 + 1.6), 0.025, MAT_METAL_DARK)
	_bulb_light(Vector3(2.85, 2.3, yard_z0 + 1.6), Color8(0xff, 0xf0, 0xc2), 0.45, 7.0)
	_build_salvage_bin()
	var yard_socket := _box(0.12, 0.12, 0.02, _mat(Color8(0xf2, 0xf0, 0xe8)))
	yard_socket.position = Vector3(2.4, 0.35, yard_z0 + 0.01)
	_run_cable([Vector3(2.44, 2.25, yard_z0 + 1.65), Vector3(2.44, 0.05, yard_z0 + 1.65), Vector3(2.44, 0.01, yard_z0 + 0.2), Vector3(2.4, 0.35, yard_z0 + 0.05)], _mat(Color8(0x22, 0x28, 0x31), 0.8))

	# contenedor + bidones
	var bin_out := _box(0.7, 0.7, 0.6, _mat(Color8(0x2b, 0x6b, 0xcc), 0.6))
	bin_out.position = Vector3(2.0, 0.35, yard_z0 + 1.2)
	for bo in range(2):
		var color: Color = [Color8(0xcc, 0x2b, 0x2b), Color8(0x4a, 0xde, 0x80)][bo]
		var drum := _cyl(0.22, 0.22, 0.6, _mat(color, 0.6), 16)
		drum.position = Vector3(2.3 - bo * 0.1, 0.3, yard_z0 + 3.0 + bo * 0.5)
		# bidón de chapa de verdad: aros de refuerzo estampados, tapa con
		# borde, tapón de llenado y una etiqueta — era un cilindro liso
		var dpos := drum.position
		for ring_y in [0.18, 0.42]:
			var ring := _torus(0.222, 0.012, _mat(color.darkened(0.25), 0.5), 18)
			ring.position = dpos + Vector3(0.0, ring_y - 0.3, 0.0)
		var lid := _cyl(0.214, 0.214, 0.02, MAT_METAL_DARK, 16)
		lid.position = dpos + Vector3(0.0, 0.305, 0.0)
		var lid_rim := _torus(0.22, 0.01, MAT_METAL, 16)
		lid_rim.position = dpos + Vector3(0.0, 0.31, 0.0)
		var bung := _cyl(0.035, 0.035, 0.03, MAT_METAL, 10)
		bung.position = dpos + Vector3(0.1, 0.325, 0.05)
		var label := _cyl(0.223, 0.223, 0.1, _mat(Color8(0xf2, 0xf0, 0xe8), 0.8), 16)
		label.position = dpos + Vector3(0.0, 0.0, 0.0)


## ---------------- pegboard de herramientas ----------------

func _pegboard_texture() -> ImageTexture:
	# agujeros del tablero perforado: 1 celda = 2.5 cm, un agujero oscuro
	# con borde claro, repetido por todo el panel
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0x4a, 0x7f, 0xc9))
	for yy in range(32):
		for xx in range(32):
			var d := Vector2(xx - 15.5, yy - 15.5).length()
			if d < 4.0:
				img.set_pixel(xx, yy, Color8(0x14, 0x24, 0x40))
			elif d < 6.0:
				img.set_pixel(xx, yy, Color8(0x3c, 0x6b, 0xaf))
	return ImageTexture.create_from_image(img)


func _build_pegboard() -> void:
	var room: Dictionary = WorldData.ROOM
	var zb: float = -room.d / 2.0
	var bw := 3.5
	var bh := 2.1
	var cy := 2.05
	# tablero perforado (textura de agujeros) sobre un respaldo
	var back := _box(bw, bh, 0.03, _mat(Color8(0x2c, 0x4f, 0x82), 0.9))
	back.position = Vector3(0.0, cy, zb + 0.015)
	var face_mat := _mat(Color8(0xff, 0xff, 0xff), 0.9)
	face_mat.albedo_texture = _pegboard_texture()
	face_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face_mat.uv1_scale = Vector3(bw / 0.05, bh / 0.05, 1.0)
	var face := _plane(bw, bh, face_mat)
	face.rotation.x = PI / 2.0
	face.position = Vector3(0.0, cy, zb + 0.032)
	# marco de madera
	var frame_mat := MAT_WOOD
	for sy in [-1.0, 1.0]:
		var rail := _box(bw + 0.1, 0.06, 0.05, frame_mat)
		rail.position = Vector3(0.0, cy + sy * (bh / 2.0 + 0.03), zb + 0.025)
	for sx in [-1.0, 1.0]:
		var post := _box(0.06, bh, 0.05, frame_mat)
		post.position = Vector3(sx * (bw / 2.0 + 0.03), cy, zb + 0.025)
	# tornillos de fijación en las esquinas
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var bolt := _cyl(0.014, 0.014, 0.01, MAT_METAL, 8)
			bolt.rotation.x = PI / 2.0
			bolt.position = Vector3(sx * (bw / 2.0 - 0.06), cy + sy * (bh / 2.0 - 0.06), zb + 0.04)

	var kit := ["destornillador", "pistola_calor", "iman", "calibre", "microfono", "bobinadora"]
	for hi in kit.size():
		var slot := Vector3(-1.2 + fmod(hi, 3) * 1.2, 2.5 - floor(hi / 3.0) * 0.8, 0.0)
		_shadow_outline(slot)
		_hang_game_tool(slot.x, slot.y, kit[hi])


func _shadow_outline(slot: Vector3) -> void:
	# silueta pintada detrás de cada herramienta (marca dónde va)
	var room: Dictionary = WorldData.ROOM
	var outline := _box(0.62, 0.36, 0.004, _mat(Color8(0x1a, 0x2e, 0x50), 0.95))
	outline.position = Vector3(slot.x, slot.y, -room.d / 2.0 + 0.036)


## escala y clavijas [x, y] (locales, bajo la herramienta) de cada herramienta del panel
const WALL_TOOLS := {
	"destornillador": {"pegs": [[-0.05, -0.024], [0.045, -0.01]]},
	"pistola_calor": {"pegs": [[-0.075, -0.023], [0.0, -0.023]]},
	"iman": {"pegs": [[-0.045, -0.011], [0.035, -0.011]]},
	"calibre": {"pegs": [[-0.02, -0.011], [0.07, -0.011]]},
	"microfono": {"pegs": [[-0.05, -0.02], [0.05, -0.02]]},
	"bobinadora": {"pegs": [[-0.05, -0.05], [0.05, -0.05]]},
}


func _hang_game_tool(x: float, y: float, kind: String) -> void:
	var room: Dictionary = WorldData.ROOM
	var zb: float = -room.d / 2.0
	var info: Dictionary = WALL_TOOLS[kind]
	var g := Node3D.new()
	add_child(g)
	g.position = Vector3(x, y + (0.04 if kind == "pistola_calor" else 0.0), zb + 0.085)
	g.scale = Vector3.ONE * TOOL_WORLD_SCALE
	if kind == "microfono":
		_wall_mic(g)
	elif kind == "bobinadora":
		_wall_winder(g)
	else:
		_fill_tool_model(kind, g)
	for pg in info["pegs"]:
		var shaft := _cyl(0.0035, 0.0035, 0.05, MAT_METAL, 8, g)
		shaft.rotation.x = PI / 2.0
		shaft.position = Vector3(pg[0], pg[1], -0.025)
		var tip := _cyl(0.0035, 0.0035, 0.018, MAT_METAL, 8, g)
		tip.position = Vector3(pg[0], pg[1] + 0.007, 0.004)
	_tool_prop_nodes[kind] = g
	var lbl := Label3D.new()
	lbl.text = String(GameState.TOOLS[kind]["name"])
	lbl.font_size = 36
	lbl.pixel_size = 0.002
	lbl.outline_size = 10
	lbl.no_depth_test = false
	lbl.position = Vector3(x, y - 0.3, zb + 0.045)
	add_child(lbl)
	_tool_labels[kind] = lbl


## micrófono de medida: cápsula metálica con rejilla, pinza y cable enrollado
func _wall_mic(g: Node3D) -> void:
	var chrome := _mat(Color8(0xc7, 0xcc, 0xd4), 0.3, 0.6)
	var body := _cyl(0.011, 0.011, 0.13, chrome, 12, g)
	body.rotation.z = PI / 2.0
	body.position.x = -0.01
	var grille := _sphere(0.0125, MAT_METAL_DARK, g)
	grille.position.x = 0.065
	var band := _cyl(0.0125, 0.0125, 0.012, MAT_RUBBER, 12, g)
	band.rotation.z = PI / 2.0
	band.position.x = 0.045
	var clip := _rbox(0.03, 0.03, 0.02, MAT_PLASTIC, g)
	clip.position = Vector3(-0.02, 0.0, 0.0)
	var cable := _torus(0.03, 0.004, MAT_RUBBER, 12, g)
	cable.rotation.x = 0.0
	cable.position = Vector3(-0.09, -0.02, 0.0)
	var plug := _cyl(0.005, 0.005, 0.03, MAT_METAL, 8, g)
	plug.rotation.z = PI / 2.0
	plug.position.x = -0.09


## bobinadora de mano: carrete con devanado de cobre, soporte y manivela
func _wall_winder(g: Node3D) -> void:
	var bracket := _rbox(0.14, 0.03, 0.02, MAT_METAL_DARK, g)
	bracket.position = Vector3(0.0, -0.035, 0.0)
	var spool_l := _cyl(0.04, 0.04, 0.006, MAT_METAL, 16, g)
	spool_l.rotation.x = PI / 2.0
	spool_l.position.z = -0.014
	var winding := _cyl(0.03, 0.03, 0.024, MAT_COPPER, 16, g)
	winding.rotation.x = PI / 2.0
	var hub := _cyl(0.008, 0.008, 0.05, MAT_METAL, 8, g)
	hub.rotation.x = PI / 2.0
	var crank := _box(0.06, 0.008, 0.008, MAT_METAL, g)
	crank.position = Vector3(0.03, 0.0, 0.026)
	var knob := _cyl(0.007, 0.007, 0.024, MAT_PLASTIC, 10, g)
	knob.position = Vector3(0.06, 0.0, 0.03)
	knob.rotation.x = PI / 2.0
	var counter := _box(0.03, 0.02, 0.018, MAT_PLASTIC, g)
	counter.position = Vector3(-0.055, 0.0, 0.0)


## ---------------- estación A: banco de soldar / dinamo ----------------

func _build_bench_station() -> void:
	var bench_z: float = WorldData.BENCH_Z
	var bench := _box(2.1, 0.9, 0.85, MAT_WOOD)
	bench.position = Vector3(0.0, 0.45, bench_z)
	for p in [[-0.95, -0.38], [0.95, -0.38], [-0.95, 0.38], [0.95, 0.38]]:
		var leg := _box(0.08, 0.9, 0.08, MAT_METAL_DARK)
		leg.position = Vector3(p[0], 0.45, bench_z + p[1])
		# cabeza de tornillo donde la pata se atornilla al tablero — un
		# detalle pequeño que rompe la lectura de "caja + palo" y lee
		# como mueble de verdad construido con piezas
		var bolt := _cyl(0.016, 0.016, 0.012, MAT_METAL, 8)
		bolt.position = Vector3(p[0], 0.895, bench_z + p[1])

	# DINAMO interactiva
	var dynamo_mount := _box(0.2, 0.06, 0.2, MAT_METAL_DARK)
	dynamo_mount.position = Vector3(-0.45, 0.93, bench_z)
	var iron_body := _cyl(0.12, 0.12, 0.3, _glow_mat(Color8(0xff, 0xb0, 0x20), 0.45), 20)
	iron_body.rotation.z = PI / 2.0
	iron_body.position = Vector3(-0.45, 1.1, bench_z)
	_interactable(iron_body, "click_station", "Girar dinamo (+W)")

	# la banda debe envolver el cuerpo de la dinamo, que yace horizontal
	# a lo largo del eje X (iron_body.rotation.z=PI/2 lo tumbó); el eje
	# del agujero de un toro por defecto es Y, así que hace falta
	# rotation.z (no rotation.y, que no mueve el eje Y) para alinearlo
	# con X — confirmado midiendo la transformación: rotation.y deja el
	# eje intacto en (0,1,0), rotation.z lo lleva a (-1,0,0)
	var dynamo_stripe := _torus(0.122, 0.012, _mat(Color8(0x2b, 0x2d, 0x33)), 16)
	dynamo_stripe.rotation.z = PI / 2.0
	dynamo_stripe.position = Vector3(-0.45, 1.1, bench_z + 0.07)

	# capas que faltaban para que lea como generador de verdad y no como
	# un bidón liso: casquillos metálicos en los dos extremos del cuerpo
	# (que marcan dónde "acaba" la carcasa), aletas de refrigeración
	# (anillos finos, como un motor eléctrico de verdad) y un pequeño
	# buje en el extremo del eje, entre el cuerpo y la manivela
	var dynamo_cap_mat := MAT_METAL_DARK
	for cap_x in [-0.597, -0.303]:
		var cap := _cyl(0.128, 0.128, 0.014, dynamo_cap_mat, 20)
		cap.rotation.z = PI / 2.0
		cap.position = Vector3(cap_x, 1.1, bench_z)
	var fin_mat := _mat(Color8(0x8a, 0x8f, 0x9c), 0.4, 0.6)
	for fin_x in [-0.555, -0.345]:
		var fin := _torus(0.133, 0.009, fin_mat, 16)
		fin.rotation.z = PI / 2.0
		fin.position = Vector3(fin_x, 1.1, bench_z)
	var shaft_boss := _cyl(0.045, 0.045, 0.03, MAT_METAL, 14)
	shaft_boss.rotation.z = PI / 2.0
	shaft_boss.position = Vector3(-0.615, 1.1, bench_z)

	# cable de la dinamo al multímetro — con un pequeño arqueo en el
	# medio para que no quede como una vara rígida flotando sobre la
	# mesa (dos tramos en vez de una línea recta)
	var cable_mat := _mat(Color8(0x1c, 0x1d, 0x20), 0.8)
	# caja de bornes en el frente de la dinamo; de ahí baja el cable a la mesa
	# y corre pegado a ella hasta el borne rojo del multímetro
	var term_box := _rbox(0.06, 0.045, 0.04, MAT_METAL_DARK)
	term_box.position = Vector3(-0.42, 1.0, bench_z + 0.14)
	var dyn_pts := [Vector3(-0.42, 1.0, bench_z + 0.165), Vector3(-0.4, 0.915, bench_z + 0.19), Vector3(-0.1, 0.912, bench_z + 0.15), Vector3(0.1, 0.912, bench_z + 0.09), Vector3(0.205, 0.92, bench_z + 0.06)]
	_run_cable(dyn_pts, cable_mat)

	# la manivela se monta en el extremo del eje del dinamo (eje X), no
	# desplazada en Z: así gira coaxial con la bobina en vez de flotar
	# delante de ella
	crank_pivot = Node3D.new()
	add_child(crank_pivot)
	crank_pivot.position = Vector3(-0.61, 1.1, bench_z)
	var crank_arm := _box(0.025, 0.17, 0.025, MAT_METAL, crank_pivot)
	crank_arm.position = Vector3(0.0, 0.085, 0.0)
	var crank_handle := _cyl(0.025, 0.025, 0.07, _mat(Color8(0x2b, 0x2d, 0x33)), 12, crank_pivot)
	crank_handle.position = Vector3(0.0, 0.17, 0.0)
	crank_handle.rotation.z = PI / 2.0

	# multímetro
	var multi_body := _box(0.14, 0.04, 0.2, _mat(Color8(0xff, 0xcf, 0x3b)))
	multi_body.position = Vector3(0.3, 0.92, bench_z)
	var multi_screen := _plane(0.08, 0.05, _glow_mat(Color8(0x7c, 0xff, 0xb0), 0.5))
	# normal debe mirar hacia +Z (el jugador está en el lado +Z del banco,
	# yaw=0 en el waypoint "workbench"); con -PI/2 miraba para el otro lado
	multi_screen.rotation.x = PI / 2.0
	multi_screen.position = Vector3(0.3, 0.945, bench_z - 0.03)
	# borne rojo (izq.), borne negro (der.) y selector giratorio
	var jack_red := _cyl(0.011, 0.011, 0.03, _mat(Color8(0xd0, 0x39, 0x3a), 0.5))
	jack_red.rotation.z = PI / 2.0
	jack_red.position = Vector3(0.225, 0.92, bench_z + 0.06)
	var jack_blk := _cyl(0.011, 0.011, 0.03, _mat(Color8(0x14, 0x15, 0x18), 0.5))
	jack_blk.rotation.z = PI / 2.0
	jack_blk.position = Vector3(0.375, 0.92, bench_z - 0.06)
	var dial := _cyl(0.026, 0.026, 0.012, MAT_RUBBER, 14)
	dial.position = Vector3(0.3, 0.946, bench_z + 0.055)
	var dial_mark := _box(0.004, 0.004, 0.026, MAT_PLASTIC)
	dial_mark.position = Vector3(0.3, 0.954, bench_z + 0.055)
	# --- detalle fino del multímetro ---
	var boot_mat := _mat(Color8(0x2b, 0x2d, 0x33), 0.9)
	for bx in [-1.0, 1.0]:
		for bz in [-1.0, 1.0]:
			# protectores de goma en las 4 esquinas
			var bumper := _rbox(0.03, 0.046, 0.03, boot_mat)
			bumper.position = Vector3(0.3 + bx * 0.055, 0.92, bench_z + bz * 0.085)
	# marco oscuro de la pantalla + dígitos LCD
	var lcd_frame := _box(0.1, 0.004, 0.062, boot_mat)
	lcd_frame.position = Vector3(0.3, 0.941, bench_z - 0.03)
	var lcd_txt := Label3D.new()
	lcd_txt.text = "12.40 V"
	lcd_txt.font_size = 30
	lcd_txt.pixel_size = 0.0011
	lcd_txt.modulate = Color8(0x12, 0x3a, 0x22)
	lcd_txt.rotation_degrees = Vector3(-90, 0, 0)
	lcd_txt.position = Vector3(0.3, 0.9468, bench_z - 0.03)
	add_child(lcd_txt)
	# graduaciones alrededor del selector (10 marcas) y puntero
	for ti in 10:
		var ang := -PI * 0.75 + ti * (PI * 1.5 / 9.0)
		var tick := _box(0.003, 0.002, 0.008, MAT_PLASTIC)
		tick.position = Vector3(0.3 + sin(ang) * 0.037, 0.9465, bench_z + 0.055 - cos(ang) * 0.037)
		tick.rotation.y = ang
	# tres pulsadores (azul HOLD + 2 grises) y tope inclinable trasero
	for bi in 3:
		var btn := _rbox(0.022, 0.006, 0.012, _mat(Color8(0x3e, 0x7c, 0xd8)) if bi == 0 else MAT_PLASTIC)
		btn.position = Vector3(0.3 + (bi - 1) * 0.034, 0.943, bench_z + 0.002)
	var kick := _box(0.1, 0.012, 0.01, boot_mat)
	kick.position = Vector3(0.3, 0.9, bench_z - 0.1)
	var model_plate := _box(0.05, 0.001, 0.012, MAT_PLASTIC)
	model_plate.position = Vector3(0.3, 0.9405, bench_z - 0.075)

	# monitor de pruebas — apoyado justo sobre la superficie del banco
	# (y=0.9), nunca hundido dentro de ella
	var bench_top := 0.9
	var mon_stand := _box(0.04, 0.15, 0.04, MAT_METAL_DARK)
	mon_stand.position = Vector3(0.85, bench_top + 0.075, bench_z - 0.15)
	var mon_body := _box(0.26, 0.2, 0.05, MAT_PLASTIC)
	mon_body.position = Vector3(0.85, bench_top + 0.15 + 0.1, bench_z - 0.15)
	var mon_screen := _plane(0.22, 0.15, _glow_mat(Color8(0x3e, 0xc1, 0xff), 0.5))
	mon_screen.rotation.x = PI / 2.0
	mon_screen.position = Vector3(0.85, mon_body.position.y, bench_z - 0.12)
	# --- detalle fino del monitor ---
	var mon_base := _rbox(0.16, 0.012, 0.11, MAT_METAL_DARK)
	mon_base.position = Vector3(0.85, bench_top + 0.006, bench_z - 0.15)
	var mon_hinge := _cyl(0.014, 0.014, 0.05, MAT_METAL, 10)
	mon_hinge.rotation.z = PI / 2.0
	mon_hinge.position = Vector3(0.85, bench_top + 0.15, bench_z - 0.16)
	var mon_bezel_y: float = mon_body.position.y
	for bi in 3:
		var mb := _rbox(0.016, 0.008, 0.005, MAT_PLASTIC)
		mb.position = Vector3(0.85 + 0.07 + bi * 0.0, mon_bezel_y - 0.088 + 0.0, bench_z - 0.123)
		mb.position.x = 0.85 + 0.075 - bi * 0.022
	var mon_led := _cyl(0.003, 0.003, 0.003, _glow_mat(Color8(0x3e, 0xff, 0x7a), 1.2), 8)
	mon_led.rotation.x = PI / 2.0
	mon_led.position = Vector3(0.85 - 0.1, mon_bezel_y - 0.088, bench_z - 0.123)
	var mon_logo := _box(0.04, 0.006, 0.002, MAT_METAL)
	mon_logo.position = Vector3(0.85, mon_bezel_y - 0.088, bench_z - 0.124)
	for vi in 6:
		var vent := _box(0.16, 0.004, 0.006, _mat(Color8(0x1a, 0x1b, 0x1f), 0.9))
		vent.position = Vector3(0.85, mon_bezel_y + 0.06 - vi * 0.016, bench_z - 0.178)
	var mon_inset := _box(0.234, 0.164, 0.004, _mat(Color8(0x1a, 0x1b, 0x1f), 0.7))
	mon_inset.position = Vector3(0.85, mon_bezel_y, bench_z - 0.1235)

	# cable del monitor al multímetro — sin esto el monitor quedaba
	# como un aparato suelto en la mesa, sin ninguna conexión visible a
	# nada (y narrativamente tiene sentido: el monitor lee lo que mide
	# el multímetro, que a su vez lee la dinamo)
	_run_cable([Vector3(0.85, bench_top + 0.02, bench_z - 0.15), Vector3(0.8, 0.912, bench_z - 0.1), Vector3(0.55, 0.912, bench_z - 0.04), Vector3(0.4, 0.92, bench_z - 0.06)], cable_mat)
	_build_power_run(Vector3(0.85, bench_top + 0.02, bench_z - 0.15), [Vector3(0.95, 0.9, bench_z - 0.42), Vector3(0.95, 0.01, bench_z - 0.55), Vector3(-1.4, 0.01, bench_z - 0.75)], cable_mat)

	var wall_socket := _box(0.12, 0.12, 0.02, _mat(Color8(0xf2, 0xf0, 0xe8)))
	wall_socket.position = Vector3(-2.2, 0.35, -WorldData.ROOM.d / 2.0 + 0.01)
	var power_strip := _box(0.4, 0.04, 0.1, _mat(Color8(0x22, 0x28, 0x31)))
	power_strip.position = POWER_STRIP_POS
	_rod_between(Vector3(-2.2, 0.35, -WorldData.ROOM.d / 2.0 + 0.05), Vector3(-2.2, 0.05, -4.5), 0.008, cable_mat)

	# lámpara de brazo — una vara recta conecta base y cabeza para que
	# no quede flotando desconectada
	var lamp_base_pos := Vector3(-0.9, 0.91, bench_z + 0.35)
	var lamp_head_pos := Vector3(-0.6, 1.42, bench_z + 0.6)
	var lamp_base := _cyl(0.09, 0.09, 0.03, MAT_METAL_DARK, 16)
	lamp_base.position = lamp_base_pos
	_rod_between(lamp_base_pos + Vector3(0.0, 0.02, 0.0), lamp_head_pos, 0.025, MAT_METAL_DARK)
	# la bombilla se colocaba a mano, 0.05 por DEBAJO del pivote de la
	# pantalla, asumiendo que esa era la boca abierta — pero con
	# rotation.z=PI*0.65 (~117°) la boca real queda gira hacia ARRIBA
	# y al lado (como con los toros: rotar de más saca la abertura por
	# el lado contrario al esperado). Inclinación realista de pantalla
	# de flexo (0.45 rad) + bombilla calculada en la boca real de la
	# pantalla, no a ojo.
	var lamp_head := _cone(0.09, 0.12, MAT_METAL_DARK, 16)
	lamp_head.rotation.z = 0.45
	lamp_head.position = lamp_head_pos
	_bulb_light(lamp_head_pos + Vector3(0.024, -0.054, 0.0), Color8(0xff, 0xd9, 0xa0), 0.4, 4.0)

	# cable de la lámpara, cayendo de la base hasta el suelo — por lo
	# demás quedaba flotando sobre la mesa sin ninguna fuente de
	# corriente visible, igual que le pasaba al monitor
	_build_power_run(lamp_base_pos, [Vector3(-1.15, 0.91, bench_z + 0.0), Vector3(-1.25, 0.01, bench_z + 0.0), Vector3(-1.25, 0.01, -3.6)], cable_mat)

	# taburete
	var stool_seat := _cyl(0.22, 0.22, 0.05, MAT_RUBBER, 16)
	stool_seat.position = Vector3(0.6, 0.5, bench_z + 1.0)
	var stool_pole := _cyl(0.03, 0.03, 0.42, MAT_METAL_DARK, 10)
	stool_pole.position = Vector3(0.6, 0.27, bench_z + 1.0)

	# cubo de basura + recortes de chapa dentro
	var bin_body := _cyl(0.18, 0.14, 0.32, MAT_METAL_DARK, 16)
	bin_body.position = Vector3(1.3, 0.16, bench_z + 0.8)
	for bi in range(3):
		var scrap := _box(0.05, 0.03, 0.08, _mat(Color8(0x7a, 0x82, 0x90)))
		scrap.position = Vector3(1.28 + randf() * 0.08, 0.33 + bi * 0.02, bench_z + 0.82 + randf() * 0.08)
		scrap.rotation.y = randf() * TAU

	# cables de prueba que se han caído del banco: cordones planos en el
	# suelo, no aros (un toro en el suelo se leía como un anillo)
	for ci in range(3):
		var cable_color: Color = [Color8(0xd0, 0x39, 0x3a), Color8(0x22, 0x28, 0x31), Color8(0xf2, 0xc2, 0x00)][ci]
		var cable_a := Vector3(-0.2 + randf() * 0.5, 0.01, bench_z + 0.25 + randf() * 0.3)
		var cable_b := cable_a + Vector3(randf() * 0.4 - 0.2, 0.0, randf() * 0.3 - 0.1)
		_rod_between(cable_a, cable_b, 0.012, _mat(cable_color))

	# extintor
	var ext := _cyl(0.07, 0.09, 0.32, _mat(Color8(0xcc, 0x2b, 0x2b)), 12)
	ext.position = Vector3(-WorldData.ROOM.w / 2.0 + 0.15, 1.1, bench_z + 0.8)
	var ext_cap := _cone(0.05, 0.08, MAT_METAL_DARK, 10)
	ext_cap.position = Vector3(-WorldData.ROOM.w / 2.0 + 0.15, 1.3, bench_z + 0.8)


func spin_crank() -> void:
	crank_target += TAU


func _process(_delta: float) -> void:
	if is_instance_valid(crank_pivot):
		crank_pivot.rotation.x += (crank_target - crank_pivot.rotation.x) * 0.15


## ---------------- estación B: estantería de piezas y mejoras ----------------

func _build_shelf_station() -> void:
	var shelf_x: float = WorldData.SHELF_X
	for zp in [-0.95, 0.95]:
		var upright := _box(0.06, 2.3, 0.06, MAT_METAL_DARK)
		upright.position = Vector3(shelf_x, 1.15, zp)
	for s in range(3):
		var plank := _box(0.62, 0.05, 2.1, MAT_METAL_DARK)
		plank.position = Vector3(shelf_x, 0.55 + s * 0.75, 0.0)
		# soportes en escuadra donde cada balda se atornilla al montante
		# — rompen la silueta de "tabla flotante" de las baldas
		for zp in [-0.95, 0.95]:
			var bracket := _box(0.05, 0.04, 0.12, MAT_METAL, self)
			bracket.position = Vector3(shelf_x, 0.55 + s * 0.75 - 0.045, zp)

	# balda inferior: resistencias + imanes decorativos
	for ri in range(5):
		var rz: float = -0.85 + ri * 0.1
		var res_body := _cyl(0.025, 0.025, 0.1, _mat(Color8(0xd8, 0xc9, 0xa3), 0.6), 10)
		res_body.rotation.z = PI / 2.0
		res_body.position = Vector3(shelf_x + 0.05, 0.6, rz)
	for mi in range(3):
		var mag_arc := _torus(0.06, 0.02, _mat(Color8(0xb2, 0x3b, 0x3b), 0.4, 0.3), 16)
		mag_arc.rotation.x = PI / 2.0
		# tumbado de lado, su radio (0.08) debe apoyarse sobre la balda
		# baja (superficie en y=0.575), no quedar centrado 2.5cm hundido
		mag_arc.position = Vector3(shelf_x + 0.05, 0.575 + 0.08, 0.15 + mi * 0.28)
	var crate_low := _box(0.26, 0.2, 0.22, MAT_CARDBOARD)
	crate_low.position = Vector3(shelf_x - 0.04, 0.68, 0.82)

	# balda media: los cuatro huecos de mejora
	for slot in SHELF_SLOTS:
		_make_upgrade_mesh(slot, shelf_x)
	_refresh_shelf()

	# balda superior: conos + bobinas de cobre decorativas — tumbados de
	# lado (rotation.x=90°), su medio radio queda bajo el centro, así que
	# tienen que apoyarse en radio + superficie de la balda (2.075), no a
	# solo 0.03 de ella, o quedan casi enteros hundidos dentro de la tabla
	const TOP_PLANK_SURFACE_Y := 2.075
	for coi in range(4):
		var cone_r: float = 0.11 - coi * 0.01
		var cone_mesh := _cone(cone_r, 0.06, _mat(Color8(0x3a, 0x3a, 0x3a), 0.7), 16)
		cone_mesh.rotation.x = PI / 2.0
		cone_mesh.position = Vector3(shelf_x + 0.08, TOP_PLANK_SURFACE_Y + cone_r, -0.85 + coi * 0.2)
	for spi in range(3):
		var spz: float = 0.15 + spi * 0.3
		# por defecto ya yace plano (eje del agujero en Y): rotation.y no
		# hace nada en un toro (es simétrico alrededor de su propio eje),
		# así que sobraba — la bobina ya estaba plana, solo que ese giro
		# no hacía ni deshacía nada
		var spool_wire := _torus(0.05, 0.018, MAT_COPPER, 12)
		spool_wire.position = Vector3(shelf_x + 0.07, TOP_PLANK_SURFACE_Y + 0.018, spz)
	var crate_top := _box(0.24, 0.18, 0.2, MAT_CARDBOARD)
	crate_top.position = Vector3(shelf_x - 0.04, TOP_PLANK_SURFACE_Y + 0.09, 0.82)

	# capas de estructura: riostras en X por detrás, labio frontal en cada
	# balda (para que nada resbale), placas de pie y etiquetas de color
	# bajo cada hueco de mejora
	var brace_mat := MAT_METAL_DARK
	_rod_between(Vector3(shelf_x - 0.3, 0.1, -0.95), Vector3(shelf_x - 0.3, 2.05, 0.95), 0.012, brace_mat)
	_rod_between(Vector3(shelf_x - 0.3, 0.1, 0.95), Vector3(shelf_x - 0.3, 2.05, -0.95), 0.012, brace_mat)
	for s2 in range(3):
		var lip := _box(0.02, 0.05, 2.1, MAT_METAL, self)
		lip.position = Vector3(shelf_x + 0.31, 0.55 + s2 * 0.75 + 0.04, 0.0)
	for zp2 in [-0.95, 0.95]:
		var foot_plate := _box(0.16, 0.012, 0.16, MAT_METAL, self)
		foot_plate.position = Vector3(shelf_x, 0.006, zp2)
	for tag_i in SHELF_SLOTS:
		var tag := _box(0.01, 0.05, 0.18, _glow_mat(UPGRADE_COLORS[tag_i], 0.35), self)
		tag.position = Vector3(shelf_x + 0.32, 1.27, UPGRADE_Z_SLOTS[tag_i])
	# balda baja: tarros con tapa, cajas de tornillos y un rollo de cable
	for ji in range(2):
		var jar := _cyl(0.04, 0.04, 0.1, _film_mat(Color(0.8, 0.9, 0.95), 0.5), 12)
		jar.position = Vector3(shelf_x + 0.02, 0.575 + 0.05, -0.32 + ji * 0.14)
		var jar_lid := _cyl(0.042, 0.042, 0.015, MAT_METAL_DARK, 12)
		jar_lid.position = Vector3(shelf_x + 0.02, 0.575 + 0.107, -0.32 + ji * 0.14)
	var screw_box := _box(0.1, 0.05, 0.07, _mat(Color8(0x3b, 0x6f, 0xc9), 0.7))
	screw_box.position = Vector3(shelf_x - 0.1, 0.6, -0.1)
	var cable_coil := _torus(0.07, 0.015, _mat(Color8(0x1c, 0x1d, 0x20), 0.8), 14)
	cable_coil.position = Vector3(shelf_x - 0.1, 0.59, 0.05)
	# balda alta: bote de pintura y caja de herramientas pequeña
	var paint := _cyl(0.06, 0.06, 0.13, MAT_METAL, 14)
	paint.position = Vector3(shelf_x + 0.05, 2.075 + 0.065, 0.45)
	var paint_lid := _cyl(0.062, 0.062, 0.012, MAT_METAL_DARK, 14)
	paint_lid.position = Vector3(shelf_x + 0.05, 2.075 + 0.136, 0.45)

	# cajas de cartón apiladas
	for cb in range(4):
		var cbox := _box(0.32, 0.28, 0.32, MAT_CARDBOARD)
		cbox.position = Vector3(shelf_x - 0.2, 0.14 + floor(cb / 2.0) * 0.3, -3.5 + fmod(cb, 2) * 0.38)
		cbox.rotation.y = fmod(cb, 2) * 0.12


func _box_mesh(w: float, h: float, d: float) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d)
	return bm


## Crea un hueco de la balda, todavía sin mejora asignada: se la da
## _refresh_shelf(), que vuelve a repartirlas cuando cambia la fase.
func _make_upgrade_mesh(i: int, shelf_x: float) -> void:
	var color: Color = UPGRADE_COLORS[i]
	var mat: Material = _locked_mat(color)
	var mesh: Mesh
	match i:
		0: mesh = _box_mesh(0.16, 0.16, 0.3)
		1: mesh = _box_mesh(0.3, 0.08, 0.14)
		2: mesh = _box_mesh(0.22, 0.06, 0.22)
		_:
			var tm := TorusMesh.new()
			tm.inner_radius = 0.08
			tm.outer_radius = 0.16
			mesh = tm
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	var area := Interactable.new()
	area.interact_type = "upgrade"
	area.upgrade_idx = -1
	add_child(area)
	area.position = Vector3(shelf_x + 0.06, 1.33, UPGRADE_Z_SLOTS[i])
	area.add_child(mi)
	area.visual = mi
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.36, 0.36, 0.36)
	shape.shape = box_shape
	area.add_child(shape)
	upgrade_meshes.append(mi)


func _locked_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Qué mejoras tocan ahora: de las abiertas en esta fase, primero las que
## aún no se han comprado, de la más barata a la más cara; si sobran huecos,
## se rellenan con las ya compradas más potentes, no con las de la fase 0.
func _shelf_picks() -> Array:
	var open: Array = []
	for i in GameState.upgrades.size():
		var u: Dictionary = GameState.upgrades[i]
		if int(u.get("minPhase", 0)) <= GameState.phase_index():
			open.append(i)
	open.sort_custom(func(a, b):
		var ua: Dictionary = GameState.upgrades[a]
		var ub: Dictionary = GameState.upgrades[b]
		var la: bool = ua["level"] <= 0
		var lb: bool = ub["level"] <= 0
		if la != lb:
			return la
		if la:
			return GameState.upgrade_cost(ua) < GameState.upgrade_cost(ub)
		return GameState.upgrade_cost(ua) > GameState.upgrade_cost(ub))
	var picks: Array = open.slice(0, SHELF_SLOTS)
	# colocadas en el orden de la lista: el hueco de una mejora no salta de
	# sitio cada vez que sube de precio
	picks.sort()
	return picks


## Reparte las mejoras del momento entre los huecos de la balda. Se llama en
## cada cambio de estado, así que sale pronto si no hay nada que mover.
func _refresh_shelf() -> void:
	var picks := _shelf_picks()
	var changed := picks != _slot_upgrade
	_slot_upgrade = picks
	for slot in upgrade_meshes.size():
		var mi: MeshInstance3D = upgrade_meshes[slot]
		var area := mi.get_parent() as Interactable
		if slot >= picks.size():
			if area:
				area.visible = false
				area.upgrade_idx = -1
			continue
		var idx: int = picks[slot]
		var u: Dictionary = GameState.upgrades[idx]
		var locked: bool = u["level"] <= 0
		var color: Color = UPGRADE_COLORS[slot]
		if changed or _slot_locked.get(slot, null) != locked:
			mi.material_override = _locked_mat(color) if locked else _glow_mat(color)
		_slot_locked[slot] = locked
		if area:
			area.visible = true
			area.upgrade_idx = idx
			area.label = ("Comprar: " if locked else "Mejorar: ") + str(u["name"]) + " — " + str(u["desc"])


## ---------------- estación D: banco de proyectos ----------------

func _build_projects_bench() -> void:
	var bench_pos := Vector3(-1.5, 0.0, -4.5)
	var bench_box := _box(0.6, 0.8, 0.5, _mat(Color8(0x50, 0x38, 0x28), 0.8))
	bench_box.position = bench_pos + Vector3(0, 0.4, 0)

	# capas que le faltaban a la caja lisa: canto metálico de la
	# encimera, un cajón con tirador en la cara frontal (+Z, el lado por
	# el que se acerca el jugador) y una prensa de banco de verdad sujeta
	# al canto — sin esto era un bloque de madera sin ningún uso visible
	var top_trim := _box(0.63, 0.04, 0.53, MAT_METAL_DARK)
	top_trim.position = bench_pos + Vector3(0, 0.82, 0)
	var drawer_face := _box(0.5, 0.22, 0.02, _mat(Color8(0x3d, 0x2a, 0x1e), 0.75))
	drawer_face.position = bench_pos + Vector3(0, 0.45, 0.26)
	var drawer_handle := _cyl(0.012, 0.012, 0.12, MAT_METAL, 8)
	drawer_handle.rotation.x = PI / 2.0
	drawer_handle.position = bench_pos + Vector3(0, 0.45, 0.285)
	var vise_base := _box(0.12, 0.06, 0.16, MAT_METAL_DARK)
	vise_base.position = bench_pos + Vector3(-0.2, 0.86, 0.17)
	var vise_jaw_fixed := _box(0.12, 0.09, 0.02, MAT_METAL)
	vise_jaw_fixed.position = bench_pos + Vector3(-0.2, 0.92, 0.1)
	var vise_jaw_move := _box(0.12, 0.09, 0.02, MAT_METAL)
	vise_jaw_move.position = bench_pos + Vector3(-0.2, 0.92, 0.2)
	var vise_screw := _cyl(0.012, 0.012, 0.14, MAT_METAL, 8)
	vise_screw.rotation.x = PI / 2.0
	vise_screw.position = bench_pos + Vector3(-0.2, 0.92, 0.27)
	var vise_handle := _cyl(0.008, 0.008, 0.1, MAT_METAL_DARK, 8)
	vise_handle.position = bench_pos + Vector3(-0.2, 0.92, 0.34)

	# Interactable para abrir la hoja de proyectos
	var area := Interactable.new()
	area.interact_type = "projects"
	area.label = "Banco de proyectos — mejora componentes"
	add_child(area)
	area.position = bench_pos + Vector3(0, 0.5, 0)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.7, 1.0, 0.65)
	shape.shape = box_shape
	area.add_child(shape)

	_build_toolbox(bench_pos + Vector3(0.9, 0.0, 0.0), "proyectos", "Caja de herramientas (proyectos)")
	_build_tool_prop("prensa", bench_pos + Vector3(0.95, 0.0, 0.32), 0.0)


## ---------------- línea de montaje (mitad trasera de la sala) ----------------

## Repite un modelo ya diseñado sin pasar por la mesa: consume componentes
## y tiempo de taller, no decisión.
## Instancia un modelo Kenney (CC0) de assets/kenney/factory, lo reescala y lo
## apoya con el centro de su base en `pos` (los GLB traen orígenes distintos).
func _mesh_bounds(n: Node3D, xf: Transform3D, acc: Array) -> void:
	for c in n.get_children():
		if c is Node3D:
			var t: Transform3D = xf * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				var a: AABB = t * (c as MeshInstance3D).get_aabb()
				acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
			_mesh_bounds(c, t, acc)


## `sc` = factor fijo; si `fit_h` > 0 el modelo se escala hasta medir esa altura (m).
func _kenney(model: String, pos: Vector3, sc: float, rot_y := 0.0, fit_h := 0.0, pack := "factory") -> Node3D:
	var res := load("res://assets/kenney/%s/%s.glb" % [pack, model]) as PackedScene
	var holder := Node3D.new()
	add_child(holder)
	if res == null:
		return holder
	var node: Node3D = res.instantiate()
	holder.add_child(node)
	var acc: Array = [null]
	_mesh_bounds(node, node.transform, acc)
	if acc[0] != null:
		var bb: AABB = acc[0]
		var ctr := bb.get_center()
		node.position += -Vector3(ctr.x, bb.position.y, ctr.z)
		if fit_h > 0.0 and bb.size.y > 0.001:
			sc = fit_h / bb.size.y
	holder.scale = Vector3.ONE * sc
	holder.rotation.y = rot_y
	holder.position = pos
	return holder


func _build_assembly_line() -> void:
	var pos := Vector3(0.7, 0.0, -4.55)
	# bancada oscura + cinta transportadora Kenney (rayas y bordes) a escala
	# 0.55 → 1.1 m de largo y dos cajas de piezas en la banda
	var base := _box(1.0, 0.3, 0.4, _mat(Color8(0x2d, 0x30, 0x36), 0.8))
	base.position = pos + Vector3(0, 0.15, 0)
	_kenney("conveyor-long-stripe-sides", pos + Vector3(0, 0.3, 0), 0.55)
	_kenney("box-small", pos + Vector3(0.12, 0.52, 0.02), 0.3, 0.3)
	_kenney("box-small", pos + Vector3(0.34, 0.52, -0.02), 0.3, -0.2)

	var ctrl_box := _box(0.16, 0.2, 0.1, MAT_PLASTIC)
	ctrl_box.position = pos + Vector3(0.56, 0.1, 0.28)
	var ctrl_light := _glow_mat(Color8(0x4a, 0xde, 0x80), 0.8)
	var ctrl_lamp := _cyl(0.018, 0.018, 0.02, ctrl_light, 10)
	ctrl_lamp.rotation.x = PI / 2.0
	ctrl_lamp.position = pos + Vector3(0.56, 0.17, 0.235)
	_rod_between(pos + Vector3(0.56, 0.0, 0.28), pos + Vector3(0.9, 0.0, 0.55), 0.01, _mat(Color8(0x1c, 0x1d, 0x20), 0.8))

	var area := Interactable.new()
	area.interact_type = "linea_station"
	area.label = "Línea de montaje — fabricar en serie"
	add_child(area)
	area.position = pos + Vector3(0, 0.3, 0)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.2, 0.7, 0.6)
	shape.shape = box_shape
	area.add_child(shape)


## ---------------- herramientas del taller (GameState.TOOLS) ----------------
## Las 6 herramientas que se equipan en desguace/proyectos no tenían ningún
## cuerpo en el mundo — solo existían como fila de botón en la hoja
## "Herramientas". Esto les da forma, a tamaño real (metros) y con las
## proporciones de la herramienta de verdad que imitan, no un bloque
## genérico. Medidas de referencia (buscadas, no inventadas):
##   - Destornillador de carraca: cuerpo 1/4" hex (DIN 3126 / ISO 1173 Forma
##     D 6.3), modelos compactos 90–150 mm; aquí 90 mm total.
##   - Pistola de calor: pistolas típicas ~250 mm de largo, boquilla
##     ~30–33 mm Ø (p. ej. Steinel HG 2320 E: 253 mm, boquilla 33 mm).
##   - Imán de clasificar: boli telescópico de recogida magnética, cuerpo
##     recogido ~140 mm, cabeza imantada 10–14 mm Ø.
##   - Calibre: pie de rey de 150 mm (ISO 13385 / DIN 862), ~190–229 mm
##     total con mordazas de ~40 mm y vástago de profundidad fino.
##   - Bobinadora de mano: devanadora manual con relación 1:8, mandril
##     ajustable y contador mecánico (tipo NZ-1).
##   - Prensa de conos: prensa de husillo/arbor de sobremesa compacta, marco
##     en C, palanca lateral y pisón vertical (tipo McMaster "compact arbor
##     press").
## Escala ÚNICA de todas las herramientas del juego (panel y suelo): los modelos
## están en cm reales y se amplían todos por igual para que se lean en pantalla.
const TOOL_WORLD_SCALE := 2.2
const TOOL_LIFT := {"destornillador": 0.019, "pistola_calor": 0.1, "iman": 0.0085, "calibre": 0.006}


func _build_tool_prop(kind: String, pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	add_child(g)
	g.rotation.y = rot_y
	_tool_prop_nodes[kind] = g
	g.scale = Vector3.ONE * TOOL_WORLD_SCALE
	g.position = pos + Vector3(0, TOOL_LIFT.get(kind, 0.0) * TOOL_WORLD_SCALE, 0)
	_fill_tool_model(kind, g)


## Modelo de una herramienta del juego (cm reales, ejes: X largo, Y arriba).
## Lo reutilizan el suelo de las estaciones y el panel de la pared.
func _fill_tool_model(kind: String, g: Node3D) -> void:
	match kind:
		"destornillador":
			# ratchet de 90 mm: mango ergonómico corto, anillo selector de
			# carraca, vástago 1/4" hex — no el destornillador plano de pala
			var grip := _cyl(0.017, 0.019, 0.085, _mat(Color8(0xd0, 0x39, 0x3a)), 12, g)
			grip.rotation.z = PI / 2.0
			grip.position.x = -0.044
			for ridge_i in range(3):
				var ridge := _cyl(0.0185, 0.0185, 0.008, _mat(Color8(0x8c, 0x1f, 0x22)), 12, g)
				ridge.rotation.z = PI / 2.0
				ridge.position.x = -0.07 + ridge_i * 0.022
			var ratchet_ring := _cyl(0.0195, 0.0195, 0.014, MAT_METAL, 14, g)
			ratchet_ring.rotation.z = PI / 2.0
			ratchet_ring.position.x = 0.005
			var shaft := _cyl(0.0045, 0.0045, 0.065, MAT_METAL, 8, g)
			shaft.rotation.z = PI / 2.0
			shaft.position.x = 0.045
			var tip := _cyl(0.004, 0.004, 0.012, MAT_METAL, 6, g)
			tip.rotation.z = PI / 2.0
			tip.position.x = 0.083
		"pistola_calor":
			# cuerpo + boquilla horizontales, empuñadura de pistola hacia
			# abajo en ángulo — apoyada sobre la culata como en la mesa de
			# cualquier taller real, no de pie sobre la boquilla
			var body := _cyl(0.0175, 0.0175, 0.165, _mat(Color8(0x3a, 0x3d, 0x44), 0.4), 14, g)
			body.rotation.z = PI / 2.0
			var nozzle := _cyl(0.0165, 0.013, 0.038, MAT_METAL_DARK, 14, g)
			nozzle.rotation.z = PI / 2.0
			nozzle.position.x = -0.1
			var vents := _cyl(0.0176, 0.0176, 0.01, MAT_METAL_DARK, 14, g)
			vents.rotation.z = PI / 2.0
			vents.position.x = 0.07
			var grip := _rbox(0.03, 0.09, 0.028, _mat(Color8(0x24, 0x26, 0x2b), 0.5), g)
			grip.rotation.z = -0.35
			grip.position = Vector3(0.05, -0.065, 0.0)
			var trigger := _box(0.012, 0.025, 0.01, MAT_PLASTIC, g)
			trigger.position = Vector3(0.025, -0.025, 0.016)
		"iman":
			# boli telescópico de recogida magnética, recogido: tapa de
			# color, cuerpo metálico fino, cabeza imantada oscura
			var shaft := _cyl(0.006, 0.006, 0.1, MAT_METAL, 10, g)
			shaft.rotation.z = PI / 2.0
			var cap := _cyl(0.0085, 0.0085, 0.028, _mat(Color8(0x3e, 0xc1, 0xff)), 10, g)
			cap.rotation.z = PI / 2.0
			cap.position.x = -0.064
			var clip := _box(0.004, 0.02, 0.006, MAT_METAL, g)
			clip.position = Vector3(-0.064, 0.012, 0.0)
			var tip_magnet := _cyl(0.007, 0.007, 0.01, MAT_METAL_DARK, 10, g)
			tip_magnet.rotation.z = PI / 2.0
			tip_magnet.position.x = 0.055
		"calibre":
			# pie de rey plano: mordazas fija y móvil, ruedecilla de ajuste
			# fino y vástago de profundidad asomando por detrás
			_box(0.17, 0.012, 0.006, MAT_METAL, g)
			var fixed_jaw := _box(0.014, 0.04, 0.009, MAT_METAL, g)
			fixed_jaw.position = Vector3(-0.078, -0.02, 0.0)
			var moving_jaw := _box(0.012, 0.036, 0.009, MAT_METAL, g)
			moving_jaw.position = Vector3(-0.045, -0.018, 0.0)
			var slider := _box(0.03, 0.02, 0.012, MAT_METAL_DARK, g)
			slider.position = Vector3(-0.04, 0.012, 0.0)
			var thumbwheel := _cyl(0.011, 0.011, 0.008, MAT_PLASTIC, 10, g)
			thumbwheel.rotation.z = PI / 2.0
			thumbwheel.position = Vector3(-0.015, 0.014, 0.0)
			var depth_rod := _cyl(0.0022, 0.0022, 0.05, MAT_METAL, 6, g)
			depth_rod.rotation.z = PI / 2.0
			depth_rod.position.x = 0.11
		"bobinadora":
			# devanadora de sobremesa: base, cuerpo con reductora, manivela
			# con pomo, mandril al frente y contador mecánico arriba
			var base := _box(0.16, 0.02, 0.1, MAT_WOOD, g)
			base.position.y = 0.01
			var body := _box(0.07, 0.09, 0.08, MAT_METAL_DARK, g)
			body.position = Vector3(-0.03, 0.065, 0.0)
			var mandrel := _cyl(0.009, 0.009, 0.08, MAT_METAL, 10, g)
			mandrel.rotation.x = PI / 2.0
			mandrel.position = Vector3(-0.03, 0.08, -0.06)
			var crank_arm := _box(0.045, 0.009, 0.009, MAT_METAL, g)
			crank_arm.position = Vector3(0.025, 0.07, 0.065)
			var crank_wheel := _cyl(0.032, 0.032, 0.01, MAT_METAL, 16, g)
			crank_wheel.rotation.x = PI / 2.0
			crank_wheel.position = Vector3(0.048, 0.07, 0.065)
			var knob := _cyl(0.008, 0.008, 0.022, MAT_PLASTIC, 10, g)
			knob.rotation.x = PI / 2.0
			knob.position = Vector3(0.048, 0.07, 0.095)
			var counter := _box(0.028, 0.022, 0.016, MAT_PLASTIC, g)
			counter.position = Vector3(-0.03, 0.115, 0.02)
		"prensa":
			# prensa de husillo compacta: base, columna en C, palanca
			# lateral y pisón que baja hasta la base — no un bloque de metal
			var base := _box(0.13, 0.02, 0.1, MAT_METAL_DARK, g)
			base.position.y = 0.01
			var column := _box(0.032, 0.17, 0.032, MAT_METAL_DARK, g)
			column.position = Vector3(-0.045, 0.1, 0.0)
			var arm_pivot := _cyl(0.013, 0.013, 0.034, MAT_METAL, 10, g)
			arm_pivot.rotation.x = PI / 2.0
			arm_pivot.position = Vector3(-0.045, 0.18, 0.0)
			var lever := _box(0.14, 0.016, 0.016, MAT_METAL, g)
			lever.rotation.z = 0.12
			lever.position = Vector3(0.04, 0.185, 0.0)
			var ram := _cyl(0.009, 0.009, 0.11, MAT_METAL,10, g)
			ram.position = Vector3(-0.045, 0.115, 0.0)
			var ram_tip := _cyl(0.014, 0.014, 0.012, MAT_METAL_DARK, 10, g)
			ram_tip.position = Vector3(-0.045, 0.058, 0.0)
		"sierra_banco":
			# sierra de mesa en miniatura: bancada, disco asomando por la
			# ranura, carcasa del motor por debajo y guía paralela — el disco
			# va de pie (normal en Z) para que sobresalga hacia arriba
			var bed := _box(0.17, 0.018, 0.13, MAT_METAL_DARK, g)
			bed.position.y = 0.009
			var motor_box := _rbox(0.09, 0.08, 0.09, MAT_METAL_DARK, g)
			motor_box.position = Vector3(0.0, -0.03, -0.045)
			var blade := _cyl(0.055, 0.055, 0.004, MAT_METAL, 20, g)
			blade.rotation.x = PI / 2.0
			blade.position = Vector3(0.0, 0.065, 0.01)
			var guard := _box(0.02, 0.05, 0.05, _mat(Color8(0xd0, 0x39, 0x3a)), g)
			guard.position = Vector3(0.0, 0.085, 0.01)
			var fence := _box(0.15, 0.015, 0.014, MAT_METAL, g)
			fence.position = Vector3(0.0, 0.026, 0.04)
		"fresadora":
			# fresadora de mano: cuerpo cilíndrico vertical con asas a los
			# lados, base de apoyo y fresa fina asomando por debajo
			var base_plate := _box(0.09, 0.01, 0.09, MAT_PLASTIC, g)
			base_plate.position.y = 0.018
			var body := _cyl(0.028, 0.028, 0.13, MAT_METAL_DARK, 14, g)
			body.position.y = 0.1
			for side in [-1.0, 1.0]:
				var handle := _cyl(0.012, 0.012, 0.05, MAT_PLASTIC, 10, g)
				handle.rotation.z = PI / 2.0
				handle.position = Vector3(side * 0.045, 0.1, 0.0)
			var depth_ring := _cyl(0.031, 0.031, 0.012, MAT_METAL, 14, g)
			depth_ring.position.y = 0.155
			var bit := _cyl(0.004, 0.004, 0.03, MAT_METAL, 6, g)
			bit.position.y = 0.0
		"microfono":
			# micrófono de medida sobre trípode de mesa: pie, varilla,
			# pinza y cápsula fina con punta redondeada
			var foot := _cyl(0.045, 0.045, 0.01, MAT_METAL_DARK, 16, g)
			foot.position.y = 0.005
			var rod := _cyl(0.004, 0.004, 0.12, MAT_METAL, 8, g)
			rod.position.y = 0.065
			var clip := _box(0.018, 0.022, 0.018, MAT_PLASTIC, g)
			clip.position.y = 0.13
			var capsule := _cyl(0.006, 0.006, 0.09, _mat(Color8(0xc7, 0xcc, 0xd4), 0.3, 0.6), 10, g)
			capsule.rotation.z = 0.12
			capsule.position = Vector3(0.015, 0.185, 0.0)
			var tip := _sphere(0.0065, _mat(Color8(0xc7, 0xcc, 0xd4), 0.3, 0.6), g)
			tip.position = Vector3(0.024, 0.228, 0.0)
		"camara_anecoica":
			# caja de espuma acústica de sobremesa: marco bajo con cuñas
			# piramidales (varios conos finos en rejilla) para amortiguar
			# reflejos al medir — versión de bolsillo, no la sala entera
			var frame := _box(0.16, 0.03, 0.16, MAT_METAL_DARK, g)
			frame.position.y = 0.015
			var foam_mat := _mat(Color8(0x1b, 0x1c, 0x1f), 0.9)
			for wi in range(3):
				for wj in range(3):
					var wedge := _cone(0.026, 0.045, foam_mat, 4, g)
					wedge.position = Vector3(-0.05 + wi * 0.05, 0.0525, -0.05 + wj * 0.05)


## ---------------- aparatos hallados (DISENO_COMPONENTES.md, 4 ter) ----------------

## Ocho piezas fijas, rotas a la vista, una por `GameState.FOUND_APPLIANCES`,
## cada una con su rareza pintada en una franja de color. Hoy son solo el
## objeto del mundo: tocarlo enseña qué es y de qué rareza, nada más — las
## ranuras y la reparación son trabajo futuro.
func _build_found_appliances() -> void:
	var y0: float = WorldData.YARD_Z0
	var layout := {
		"radio1":  {"pos": Vector3(-3.5, 0.0, 3.3), "rot": 0.4},
		"cascos1": {"pos": Vector3(3.3, 0.0, 3.2), "rot": -0.3},
		"tele1":   {"pos": Vector3(-3.4, 0.0, -2.0), "rot": PI / 2.0},
		"puerta1": {"pos": Vector3(-2.7, 0.0, y0 + 1.0), "rot": 0.6},
		"mueble1": {"pos": Vector3(-3.2, 0.0, -4.2), "rot": 0.3},
		"ampli1":  {"pos": Vector3(3.3, 0.0, y0 + 3.1), "rot": -0.5},
		"bafle1":  {"pos": Vector3(-1.0, 0.0, y0 + 4.6), "rot": 0.2},
		"cabina1": {"pos": Vector3(-1.3, 0.02, y0 + 2.05), "rot": 0.0},
	}
	for def in GameState.FOUND_APPLIANCES:
		# si viene de una partida guardada ya reparado, no se construye
		if bool(GameState.appliance_repaired.get(def["id"], false)):
			continue
		var L: Dictionary = layout[def["id"]]
		var node := _build_found_appliance(def, L["pos"], L["rot"])
		_appliance_nodes[String(def["id"])] = node
	GameState.appliance_fixed.connect(func(id: String):
		if _appliance_nodes.has(id) and is_instance_valid(_appliance_nodes[id]):
			_appliance_nodes[id].queue_free()
		_appliance_nodes.erase(id)
	)


const APPLIANCE_SCALE := {"cascos1": 0.55, "bafle1": 0.72, "ampli1": 0.8, "radio1": 0.85, "tele1": 0.85}


func _build_found_appliance(def: Dictionary, pos: Vector3, rot_y: float) -> Node3D:
	var rarity: Dictionary = GameState.rarity_def(String(def["rarity"]))
	var rim_color: Color = rarity["color"]
	var is_relic: bool = String(def["rarity"]) == "reliquia"
	var rim_mat := _glow_mat(rim_color, 1.1 if is_relic else 0.5)
	var body_mat := _mat(Color8(0x4a, 0x47, 0x42), 0.85)
	var grime_mat := _mat(Color8(0x33, 0x31, 0x2e), 0.9)

	var root := Node3D.new()
	add_child(root)
	root.position = pos
	root.rotation.y = rot_y
	# ajuste de proporciones medido con tools/asset_lineup.gd (cm reales)
	root.scale = Vector3.ONE * float(APPLIANCE_SCALE.get(String(def["id"]), 1.0))

	match String(def["kind"]):
		"radio":
			var body := _box(0.42, 0.26, 0.22, body_mat, root)
			body.position = Vector3(0, 0.15, 0)
			var dial := _cyl(0.05, 0.05, 0.03, grime_mat, 12, root)
			dial.rotation.x = PI / 2.0
			dial.position = Vector3(0.1, 0.17, 0.12)
			var rim := _box(0.44, 0.03, 0.24, rim_mat, root)
			rim.position = Vector3(0, 0.29, 0)
			# rejilla del altavoz, asa, antena y patas
			for gy in [0.1, 0.15, 0.2]:
				var slot := _box(0.16, 0.012, 0.01, grime_mat, root)
				slot.position = Vector3(-0.1, gy, 0.116)
			var radio_handle := _box(0.3, 0.02, 0.03, MAT_METAL_DARK, root)
			radio_handle.position = Vector3(0, 0.33, 0)
			for hx in [-0.14, 0.14]:
				var post := _box(0.02, 0.05, 0.03, MAT_METAL_DARK, root)
				post.position = Vector3(hx, 0.31, 0)
			var antenna := _rod_between(Vector3(0.18, 0.28, -0.05), Vector3(0.3, 0.62, -0.1), 0.006, MAT_METAL, root)
			var knob2 := _cyl(0.03, 0.03, 0.025, grime_mat, 10, root)
			knob2.rotation.x = PI / 2.0
			knob2.position = Vector3(0.1, 0.1, 0.12)
			for fx in [-0.18, 0.18]:
				var foot := _box(0.05, 0.02, 0.05, MAT_RUBBER, root)
				foot.position = Vector3(fx, 0.01, 0)
		"cascos":
			var band := _cyl(0.14, 0.14, 0.03, grime_mat, 16, root)
			band.rotation.z = PI / 2.0
			band.position = Vector3(0, 0.3, 0)
			for sx in [-0.14, 0.14]:
				var cup := _cyl(0.07, 0.07, 0.07, body_mat, 14, root)
				cup.rotation.z = PI / 2.0
				cup.position = Vector3(sx, 0.17, 0)
				var ring := _cyl(0.075, 0.075, 0.01, rim_mat, 14, root)
				ring.rotation.z = PI / 2.0
				ring.position = Vector3(sx, 0.17, 0.035)
			var hook := _box(0.04, 0.06, 0.04, MAT_METAL_DARK, root)
			hook.position = Vector3(0, 0.4, 0)
			# diadema curva, almohadillas y cable colgando
			var arc := _torus(0.14, 0.012, MAT_METAL_DARK, 16, root)
			arc.position = Vector3(0, 0.17, 0)
			arc.scale = Vector3(1.0, 1.0, 0.6)
			for sx2 in [-0.14, 0.14]:
				var pad := _cyl(0.06, 0.06, 0.02, MAT_RUBBER, 12, root)
				pad.rotation.z = PI / 2.0
				pad.position = Vector3(sx2 * 0.86, 0.17, 0.0)
			_rod_between(Vector3(0.14, 0.12, 0.0), Vector3(0.25, 0.01, 0.1), 0.006, grime_mat, root)
		"tele":
			var body := _box(0.6, 0.55, 0.55, body_mat, root)
			body.position = Vector3(0, 0.3, 0)
			var screen := _box(0.42, 0.34, 0.03, _mat(Color8(0x1a, 0x1c, 0x22), 0.3), root)
			screen.position = Vector3(0, 0.33, 0.27)
			var crack := _box(0.3, 0.015, 0.01, grime_mat, root)
			crack.rotation.z = 0.5
			crack.position = Vector3(0.02, 0.33, 0.29)
			var rim := _box(0.64, 0.03, 0.59, rim_mat, root)
			rim.position = Vector3(0, 0.03, 0)
			# caja trasera estrecha (tubo), marco de pantalla, mandos, antena y patas
			var tube := _box(0.4, 0.38, 0.35, grime_mat, root)
			tube.position = Vector3(0, 0.3, -0.42)
			var bezel := _box(0.5, 0.42, 0.02, MAT_PLASTIC, root)
			bezel.position = Vector3(0, 0.33, 0.265)
			for ky in [0.42, 0.3, 0.18]:
				var tele_knob := _cyl(0.025, 0.025, 0.02, MAT_METAL_DARK, 10, root)
				tele_knob.rotation.x = PI / 2.0
				tele_knob.position = Vector3(0.27, ky, 0.28)
			_rod_between(Vector3(-0.05, 0.58, -0.1), Vector3(-0.3, 0.9, -0.1), 0.006, MAT_METAL, root)
			_rod_between(Vector3(0.05, 0.58, -0.1), Vector3(0.3, 0.9, -0.1), 0.006, MAT_METAL, root)
			for fz in [-0.2, 0.2]:
				for fx2 in [-0.25, 0.25]:
					var tfoot := _box(0.06, 0.04, 0.06, MAT_RUBBER, root)
					tfoot.position = Vector3(fx2, 0.0, fz)
		"puerta":
			var panel := _box(0.1, 0.75, 1.0, body_mat, root)
			panel.position = Vector3(0, 0.4, 0)
			var speaker := _cyl(0.17, 0.17, 0.05, grime_mat, 18, root)
			speaker.rotation.z = PI / 2.0
			speaker.position = Vector3(0.08, 0.5, 0)
			var rim := _cyl(0.19, 0.19, 0.01, rim_mat, 18, root)
			rim.rotation.z = PI / 2.0
			rim.position = Vector3(0.11, 0.5, 0)
			# tirador, bisagras, marco de ventanilla y parche de óxido
			var door_handle := _box(0.04, 0.03, 0.2, MAT_METAL, root)
			door_handle.position = Vector3(0.07, 0.68, 0.3)
			for hy in [0.2, 0.62]:
				var hinge := _box(0.03, 0.08, 0.04, MAT_METAL_DARK, root)
				hinge.position = Vector3(0.06, hy, -0.5)
			var win_frame := _box(0.03, 0.12, 0.8, MAT_METAL_DARK, root)
			win_frame.position = Vector3(0.0, 0.82, 0.0)
			var rust := _box(0.012, 0.18, 0.22, _mat(Color8(0x7a, 0x3a, 0x1f), 0.95), root)
			rust.position = Vector3(0.056, 0.3, -0.25)
		"mueble":
			var cab := _box(1.1, 0.75, 0.4, body_mat, root)
			cab.position = Vector3(0, 0.4, 0)
			for sx in [-0.3, 0.3]:
				var spk := _cyl(0.14, 0.14, 0.04, grime_mat, 16, root)
				spk.rotation.x = PI / 2.0
				spk.position = Vector3(sx, 0.45, 0.21)
			var rim := _box(1.14, 0.04, 0.44, rim_mat, root)
			rim.position = Vector3(0, 0.78, 0)
			# patas, rejilla de tela, tirador, puertecitas y tiradores
			for lx in [-0.5, 0.5]:
				for lz in [-0.15, 0.15]:
					var mleg := _box(0.05, 0.05, 0.05, MAT_METAL_DARK, root)
					mleg.position = Vector3(lx, 0.015, lz)
			var cloth := _box(0.9, 0.5, 0.01, _mat(Color8(0x6b, 0x58, 0x3c), 0.95), root)
			cloth.position = Vector3(0, 0.45, 0.205)
			for kx in [-0.05, 0.05]:
				var kn := _cyl(0.015, 0.015, 0.02, MAT_METAL, 8, root)
				kn.rotation.x = PI / 2.0
				kn.position = Vector3(kx, 0.68, 0.21)
			var seam_v := _box(0.012, 0.7, 0.012, grime_mat, root)
			seam_v.position = Vector3(0, 0.4, 0.205)
		"ampli":
			var chassis := _box(0.55, 0.22, 0.4, MAT_METAL_DARK, root)
			chassis.position = Vector3(0, 0.3, 0)
			var burn := _box(0.3, 0.03, 0.2, _mat(Color8(0x15, 0x12, 0x10), 0.95), root)
			burn.position = Vector3(0.05, 0.41, 0)
			var rim := _box(0.59, 0.03, 0.44, rim_mat, root)
			rim.position = Vector3(0, 0.19, 0)
			# panel frontal con mandos, aletas de disipador, asas y patas
			for ax in [-0.18, -0.06, 0.06, 0.18]:
				var amp_knob := _cyl(0.025, 0.025, 0.03, MAT_METAL, 10, root)
				amp_knob.rotation.x = PI / 2.0
				amp_knob.position = Vector3(ax, 0.3, 0.215)
			for fi in range(5):
				var fin2 := _box(0.5, 0.04, 0.012, MAT_METAL_DARK, root)
				fin2.position = Vector3(0, 0.43, -0.12 + fi * 0.06)
			for hx2 in [-0.28, 0.28]:
				var amp_handle := _box(0.02, 0.05, 0.08, MAT_METAL, root)
				amp_handle.position = Vector3(hx2, 0.3, 0.2)
			for fx3 in [-0.22, 0.22]:
				var amp_foot := _box(0.06, 0.04, 0.06, MAT_RUBBER, root)
				amp_foot.position = Vector3(fx3, 0.18, 0.12)
		"bafle":
			var cab := _box(0.75, 1.15, 0.7, body_mat, root)
			cab.position = Vector3(0, 0.58, 0)
			var cone := _cyl(0.24, 0.24, 0.08, grime_mat, 20, root)
			cone.rotation.x = PI / 2.0
			cone.position = Vector3(0, 0.75, 0.36)
			var tear := _box(0.05, 0.3, 0.02, grime_mat, root)
			tear.rotation.z = 0.3
			tear.position = Vector3(0.18, 0.95, 0.37)
			var rim := _box(0.79, 0.04, 0.74, rim_mat, root)
			rim.position = Vector3(0, 1.17, 0)
			var wheel := _cyl(0.07, 0.07, 0.04, MAT_METAL_DARK, 10, root)
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(0.3, 0.05, 0.28)
			# tweeter, puerto, esquineras metálicas y asa lateral
			var tweeter := _cyl(0.06, 0.06, 0.05, grime_mat, 14, root)
			tweeter.rotation.x = PI / 2.0
			tweeter.position = Vector3(0, 1.0, 0.36)
			var port := _cyl(0.05, 0.05, 0.06, MAT_METAL_DARK, 12, root)
			port.rotation.x = PI / 2.0
			port.position = Vector3(-0.22, 0.3, 0.36)
			for cx in [-0.37, 0.37]:
				for cy in [0.03, 1.12]:
					var corner := _box(0.05, 0.05, 0.72, MAT_METAL_DARK, root)
					corner.position = Vector3(cx, cy, 0)
			var side_handle := _box(0.03, 0.04, 0.2, MAT_METAL, root)
			side_handle.position = Vector3(0.39, 0.8, 0)
			var wheel2 := _cyl(0.07, 0.07, 0.04, MAT_METAL_DARK, 10, root)
			wheel2.rotation.z = PI / 2.0
			wheel2.position = Vector3(-0.3, 0.05, 0.28)
		"cabina":
			# el hallazgo más raro: un rack entero bajo la furgoneta, apenas
			# visible, con un resplandor magenta que delata lo que es
			var rack := _box(0.5, 0.18, 0.7, MAT_METAL_DARK, root)
			rack.position = Vector3(0, 0.1, 0)
			for i in range(3):
				var slot := _box(0.44, 0.03, 0.12, body_mat, root)
				slot.position = Vector3(0, 0.1 + i * 0.045, -0.2 + i * 0.18)
			var rim := _box(0.54, 0.02, 0.74, rim_mat, root)
			rim.position = Vector3(0, 0.2, 0)
			# orejas de rack con tornillos, asas y fila de pilotos
			for ex in [-0.27, 0.27]:
				var ear2 := _box(0.03, 0.18, 0.1, MAT_METAL, root)
				ear2.position = Vector3(ex, 0.1, 0.3)
				var screw := _cyl(0.01, 0.01, 0.01, MAT_METAL_DARK, 8, root)
				screw.rotation.x = PI / 2.0
				screw.position = Vector3(ex, 0.14, 0.355)
			for li in range(4):
				var led := _box(0.025, 0.012, 0.01, _glow_mat(rim_color, 0.9), root)
				led.position = Vector3(-0.1 + li * 0.07, 0.17, 0.355)
			var rack_handle := _box(0.3, 0.02, 0.03, MAT_METAL, root)
			rack_handle.position = Vector3(0, 0.05, 0.37)
			var glow := OmniLight3D.new()
			glow.light_color = rim_color
			glow.light_energy = 0.4
			glow.omni_range = 1.2
			glow.position = Vector3(0, 0.25, 0)
			root.add_child(glow)

	var area := Interactable.new()
	area.interact_type = "aparato_hallado"
	area.label = "Hallazgo: %s (%s)" % [String(def["name"]), String(GameState.rarity_def(def["rarity"])["name"])]
	area.appliance_id = String(def["id"])
	root.add_child(area)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.8, 1.0, 0.8)
	shape.shape = box_shape
	area.position = Vector3(0, 0.4, 0)
	area.add_child(shape)
	return root


## ---------------- cabina de escucha (esquina del fondo) ----------------

## Cabina pequeña e insonorizada: mide un modelo ya construido y da sus
## estadísticas reales (sin ella, la mesa solo enseña un rango aproximado).
func _build_listening_booth() -> void:
	var pos := Vector3(2.4, 0.0, -4.4)
	var booth := _box(0.9, 1.6, 0.8, _mat(Color8(0x2c, 0x30, 0x3a), 0.9))
	booth.position = pos + Vector3(0, 0.8, 0)

	# detalle real de cabina — era una caja lisa con un único panel y una
	# luz: ni puerta, ni rejilla de espuma de verdad (un solo cuadrado),
	# ni ventanilla, ni mandos; así de fuera no se leía como cabina
	# insonorizada, solo como un armario
	var trim_mat := _mat(Color8(0x16, 0x18, 0x1e), 0.4)
	var foam_mat := _mat(Color8(0x1c, 0x1e, 0x24), 0.95)
	var window_mat := _mat(Color8(0x12, 0x20, 0x2a), 0.1)

	# cuña de espuma acústica — varias piezas piramidales en vez de un
	# panel plano, como la espuma real de una cabina de grabación;
	# a la izquierda, dejando sitio libre a la ventanilla y a la puerta
	for wx in range(2):
		for wy in range(2):
			var wedge := _cone(0.1, 0.07, foam_mat, 4)
			wedge.position = pos + Vector3(-0.38 + wx * 0.2, 1.32 - wy * 0.22, 0.41)

	# ventanilla de observación, a la altura de los ojos, en el hueco
	# entre la espuma y la puerta
	var window := _box(0.2, 0.24, 0.03, window_mat)
	window.position = pos + Vector3(0.22, 1.15, 0.39)
	var window_frame := _box(0.24, 0.28, 0.02, trim_mat)
	window_frame.position = pos + Vector3(0.22, 1.15, 0.405)

	# puerta — junta + tirador cerca del borde derecho, sin esto el
	# lateral era pared lisa
	var door_seam := _box(0.02, 1.5, 0.02, trim_mat)
	door_seam.position = pos + Vector3(0.42, 0.8, 0.41)
	var door_handle := _box(0.03, 0.14, 0.04, MAT_METAL_DARK)
	door_handle.position = pos + Vector3(0.34, 0.95, 0.41)

	# panel de mandos, bajo el piloto verde — perillas + indicador
	var panel := _box(0.26, 0.18, 0.03, trim_mat)
	panel.position = pos + Vector3(0, 1.28, 0.41)
	for ki in range(2):
		var knob := _cyl(0.025, 0.025, 0.025, MAT_METAL, 10)
		knob.rotation.x = PI / 2.0
		knob.position = pos + Vector3(-0.07 + ki * 0.14, 1.3, 0.425)

	var light := _box(0.3, 0.05, 0.05, _glow_mat(Color8(0x6a, 0xe0, 0x6a), 0.6))
	light.position = pos + Vector3(0, 1.5, 0.41)
	_build_toolbox(pos + Vector3(-0.9, 0.0, 0.0), "escucha", "Caja de herramientas (escucha)")
	_build_tool_prop("camara_anecoica", pos + Vector3(-1.2, 0.0, 0.22), -0.1)

	var area := Interactable.new()
	area.interact_type = "escucha_station"
	area.label = "Cabina de escucha — medir un modelo"
	add_child(area)
	area.position = pos + Vector3(0, 0.8, 0)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.0, 1.7, 0.9)
	shape.shape = box_shape
	area.add_child(shape)


## ---------------- estación C: mesa de diseño ----------------

func _build_table_station() -> void:
	var table_x: float = WorldData.TABLE_X
	_build_blueprint(Blueprints.MESA_DISENO, Vector3(table_x - 0.3, 0.0, 0.0))
	_build_toolbox(Vector3(table_x - 0.3, 0.0, 1.3), "mesa", "Caja de herramientas (mesa)")
	_build_tool_prop("sierra_banco", Vector3(table_x - 0.65, 0.0, 1.48), 0.4)
	_build_tool_prop("fresadora", Vector3(table_x - 0.65, 0.0, 1.12), -0.2)
	var drafting := _box(0.75, 0.04, 1.4, _glow_mat(Color8(0x3e, 0xc1, 0xff), 0.45))
	drafting.rotation.x = -0.12
	drafting.position = Vector3(table_x - 0.3, 0.86, 0.0)
	_interactable(drafting, "editor_station", "Mesa de diseño (diseñar y fabricar)", {"shape_size": Vector3(0.8, 0.3, 1.5)})

	# rollos de papel apoyados sobre la mesa (superficie en y=0.845); a
	# y=0.65 quedaban enteros hundidos dentro del cuerpo sólido de la mesa
	for pr in range(3):
		var roll_mesh := _cyl(0.025, 0.025, 0.5, _mat(Color8(0xf5, 0xef, 0xe0), 0.9), 10)
		roll_mesh.rotation.z = PI / 2.0 + 0.08
		roll_mesh.position = Vector3(table_x - 0.72, 0.845 + 0.025, -0.75 + pr * 0.06)

	var ruler := _box(0.4, 0.01, 0.04, _mat(Color8(0xe8, 0xc1, 0x5a), 0.5))
	ruler.rotation.x = -0.12
	ruler.rotation.y = 0.3
	ruler.position = Vector3(table_x + 0.1, 0.885, 0.5)

	var lamp_base_pos := Vector3(table_x - 0.05, 0.87, -0.8)
	var lamp_head_pos := Vector3(table_x + 0.15, 1.3, -0.65)
	var lamp_base := _cyl(0.08, 0.08, 0.03, MAT_METAL_DARK, 16)
	lamp_base.position = lamp_base_pos
	_rod_between(lamp_base_pos + Vector3(0.0, 0.02, 0.0), lamp_head_pos, 0.022, MAT_METAL_DARK)
	# mismo fallo que en el flexo del banco: bombilla a ojo, boca real
	# de la pantalla girada hacia el lado contrario con PI*0.6
	var lamp_head := _cone(0.09, 0.11, MAT_METAL_DARK, 16)
	lamp_head.rotation.z = 0.45
	lamp_head.position = lamp_head_pos
	_bulb_light(lamp_head_pos + Vector3(0.024, -0.05, 0.0), Color8(0xbf, 0xe9, 0xff), 0.35, 4.0)
	var table_socket := _box(0.02, 0.12, 0.12, _mat(Color8(0xf2, 0xf0, 0xe8)))
	table_socket.position = Vector3(WorldData.ROOM.w / 2.0 - 0.01, 0.35, -0.8)
	_run_cable([lamp_base_pos, Vector3(4.0, 0.86, -0.8), Vector3(4.0, 0.4, -0.8), Vector3(WorldData.ROOM.w / 2.0 - 0.05, 0.35, -0.8)], _mat(Color8(0x22, 0x28, 0x31), 0.8))

	var display_shelf := _box(1.0, 0.04, 0.3, MAT_METAL_DARK)
	display_shelf.position = Vector3(table_x + 0.3, 1.0, 0.0)

	models_group = Node3D.new()
	add_child(models_group)

	# un plano horizontal (normal +Y) necesita rotation.x=90° para quedar
	# vertical antes de orientarlo con rotation.y, igual que en _wall():
	# con solo rotation.y el póster quedaba flotando horizontal, invisible
	var poster := _plane(0.7, 0.5, _mat(Color8(0x4a, 0x7f, 0xc9)))
	poster.rotation = Vector3(PI / 2.0, -PI / 2.0, 0.0)
	poster.position = Vector3(table_x - 0.02, 1.9, 1.3)


const MODEL_MAT_COLOR := {
	"carton": Color8(0xd9, 0xab, 0x6e), "mdf": Color8(0xb9, 0x7a, 0x3f),
	"contrachapado": Color8(0x8a, 0x5a, 0x2e), "carbono": Color8(0x24, 0x25, 0x28),
}
const MODEL_MAT_ROUGH := {"carton": 0.9, "mdf": 0.75, "contrachapado": 0.6, "carbono": 0.25}
const MODEL_MAT_METAL := {"carton": 0.0, "mdf": 0.0, "contrachapado": 0.0, "carbono": 0.55}
const MODEL_DRIVER_SCALE := {
	"2": 0.5, "4": 0.65, "6.5": 0.85, "8": 1.0, "10": 1.15, "12": 1.3, "15": 1.45, "18": 1.6,
}

## cada altavoz fabricado tenía antes un cuerpo genérico (tamaño
## aleatorio, siempre madera marrón, un solo cono) sin relación con lo
## que el jugador eligió de verdad en la mesa de diseño. Ahora el
## tamaño sale de los litros reales, el color/acabado del material, el
## número y tamaño de conos del driver elegido, y cada boxType deja un
## rasgo visible (puerto de bass-reflex, cámara partida de bandpass).
func _add_model_prop(model: Dictionary = {}) -> void:
	if models_group == null:
		return
	# con el límite de 10 expositores, el más antiguo se retira para que
	# el último altavoz construido siempre sea el que se ve en la mesa
	while models_group.get_child_count() >= 10:
		var oldest := models_group.get_child(0)
		models_group.remove_child(oldest)
		oldest.queue_free()
		# los que quedan se recolocan en los huecos 0..k-1 para que el
		# nuevo no caiga encima de uno existente
		for k in models_group.get_child_count():
			(models_group.get_child(k) as Node3D).position = _model_slot(k)
	var n := models_group.get_child_count()
	var cfg: Dictionary = model.get("cfg", {})
	var liters: float = float(cfg.get("liters", 6.0))
	var material: String = str(cfg.get("material", "mdf"))
	var box_type: String = str(cfg.get("boxType", "sellada"))
	var driver_count: int = int(cfg.get("driverCount", 1))
	var driver_size_id: String = str(cfg.get("driverSizeId", "6.5"))

	var table_x: float = WorldData.TABLE_X
	var w: float = clampf(0.1 + pow(max(0.5, liters), 1.0 / 3.0) * 0.06, 0.1, 0.3)
	var h: float = w * 0.95
	var d: float = w * 0.85

	var body_mat := _mat(
		MODEL_MAT_COLOR.get(material, Color8(0xb9, 0x7a, 0x3f)),
		MODEL_MAT_ROUGH.get(material, 0.75),
		MODEL_MAT_METAL.get(material, 0.0),
	)

	var wrapper := Node3D.new()
	models_group.add_child(wrapper)
	wrapper.position = _model_slot(n)

	_box(w, h, d, body_mat, wrapper)

	# rejilla de conos: uno por driver (hasta 4 visibles), escalados por
	# el tamaño de driver real elegido en la mesa de diseño. Puestos
	# mirando hacia ARRIBA (grilla ancha hacia arriba, no la punta): el
	# jugador ve estos modelos desde un ángulo variable sobre la mesa,
	# no desde un lado fijo como el banco, así que "de cara" aquí es
	# "boca arriba" — con rotation.x=PI/2 (como en el banco) la punta
	# quedaba hacia el jugador y la boca ancha hacia dentro de la caja,
	# es decir, el cono se veía "dado la vuelta"
	var cone_r: float = w * 0.22 * float(MODEL_DRIVER_SCALE.get(driver_size_id, 0.85))
	var count: int = clampi(driver_count, 1, 4)
	for i in count:
		var cx: float = (float(i) - float(count - 1) / 2.0) * (cone_r * 2.2)
		var cone_deco := _cone(cone_r, 0.05, _mat(Color8(0x1b, 0x1c, 0x1f), 0.7), 10, wrapper)
		cone_deco.rotation.x = PI
		cone_deco.position = Vector3(cx, h / 2.0 + 0.02, d * 0.15)

	if box_type == "bassreflex":
		var port := _cyl(w * 0.1, w * 0.1, 0.02, _mat(Color8(0x12, 0x12, 0x14), 0.8), 10, wrapper)
		port.position = Vector3(0.0, h / 2.0 + 0.011, -d * 0.3)
	elif box_type == "bandpass":
		var seam := _box(w * 1.01, 0.012, d * 0.3, _mat(Color8(0x14, 0x14, 0x16), 0.5), wrapper)
		seam.position = Vector3(0.0, h / 2.0 + 0.007, -d * 0.3)


## posición del expositor número "i" sobre la mesa de diseño (hasta 10)
func _model_slot(i: int) -> Vector3:
	var table_x: float = WorldData.TABLE_X
	return Vector3(table_x - 0.1 + fmod(i, 3) * 0.24, 1.02 + floor(i / 3.0) * 0.17, -0.4 + fmod(i, 3) * 0.13)


## ---------------- decorado de la entrada ----------------

## Radios viejas apiladas cerca de la puerta (guiño temático): tres
## cuerpos de madera con su altavoz circular y un botón, apilados en
## una pequeña escalera para que no se vean clavadas en el suelo.
func _build_entrance_decor() -> void:
	for rd in range(3):
		var x: float = -3.0 + rd * 0.05
		var y: float = 0.08 + rd * 0.15
		var z: float = 3.6 - rd * 0.02
		var radio_body := _box(0.22, 0.14, 0.12, _mat(Color8(0x6b, 0x4a, 0x2f), 0.7))
		radio_body.position = Vector3(x, y, z)
		var radio_spk := _cyl(0.045, 0.045, 0.02, _mat(Color8(0x1b, 0x1c, 0x1f)), 16)
		radio_spk.rotation.x = PI / 2.0
		radio_spk.position = Vector3(x - 0.05, y + 0.01, z + 0.06)
		var radio_knob := _cyl(0.015, 0.015, 0.02, MAT_METAL, 8)
		radio_knob.position = Vector3(x + 0.06, y + 0.01, z + 0.06)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_build_debug_boxes()
		_debug_boxes_visible = not _debug_boxes_visible
		for box in _debug_box_nodes:
			box.visible = _debug_boxes_visible


func _build_debug_boxes() -> void:
	if _debug_boxes_built:
		return
	_debug_boxes_built = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.15, 1.0, 0.35)
	mat.no_depth_test = true
	var meshes: Array = []
	_collect_mesh_instances(self, meshes)
	for mi in meshes:
		var aabb: AABB = (mi as MeshInstance3D).get_aabb()
		if aabb.size.length() < 0.001:
			continue
		var box := _wireframe_box_mesh(aabb, mat)
		box.visible = false
		mi.add_child(box)
		_debug_box_nodes.append(box)


func _collect_mesh_instances(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child)
		_collect_mesh_instances(child, out)


func _wireframe_box_mesh(aabb: AABB, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var o: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array = []
	for i in range(8):
		corners.append(o + Vector3(s.x * (i & 1), s.y * ((i >> 1) & 1), s.z * ((i >> 2) & 1)))
	var edges := [[0, 1], [0, 2], [0, 4], [1, 3], [1, 5], [2, 3], [2, 6], [3, 7], [4, 5], [4, 6], [5, 7], [6, 7]]
	for e in edges:
		st.add_vertex(corners[e[0]])
		st.add_vertex(corners[e[1]])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## ---------------- cuerpo del jugador (primera persona) ----------------

## Técnico electrónico rasta, elegante — "del ghetto pero elegante":
## cadena de oro, chaqueta abierta, rastas bajo el gorro, pantalón
## ancho, zapatillas limpias. Colgado del nodo Player (gira con el
## yaw) y no de Head (no gira con el pitch), como un cuerpo de
## primera persona normal. El origen de Player está a la altura de
## los ojos (WorldData.EYE_Y), así que todo va en Y negativo salvo el
## gorro/rastas, que quedan por detrás del eje de la cámara (Z local
## positivo = "detrás" para yaw=0) para que nunca entren en el
## frustum de la propia cámara.
func _build_player_body() -> void:
	if player == null:
		return
	var mat_gold := _mat(Color8(0xd4, 0xaf, 0x37), 0.25, 0.85)
	var mat_jacket := _mat(Color8(0x1f, 0x5c, 0x3f), 0.55)
	var mat_shirt := _mat(Color8(0xe8, 0xe2, 0xcf), 0.7)
	var mat_pants := _mat(Color8(0x26, 0x27, 0x2c), 0.75)
	var mat_locks := _mat(Color8(0x2a, 0x1d, 0x14), 0.85)
	var mat_tam := _mat(Color8(0xb2, 0x3b, 0x3b), 0.8)
	var mat_glove := _mat(Color8(0x1b, 0x1c, 0x1f), 0.6)
	var mat_sneaker := _mat(Color8(0xf2, 0xf0, 0xe6), 0.5)
	var mat_sole := _mat(Color8(0x2a, 0x2b, 0x30), 0.9)

	var body := Node3D.new()
	body.name = "PlayerBody"
	player.add_child(body)

	# gorro rasta (tam) + rastas — la cámara propia del jugador excluye
	# la capa 20 (Camera3D.cull_mask en main.tscn), así que esta geometría
	# nunca puede invadir su propio frustum por muy cerca que quede del
	# origen; queda lista para un espejo o cámara externa futuros
	const HEAD_ONLY_LAYER := 1 << 19
	var tam := _cyl(0.14, 0.145, 0.16, mat_tam, 16, body)
	tam.position = Vector3(0.0, 0.14, 0.0)
	tam.layers = HEAD_ONLY_LAYER
	var tam_band := _cyl(0.148, 0.148, 0.03, mat_gold, 16, body)
	tam_band.position = Vector3(0.0, 0.065, 0.0)
	tam_band.layers = HEAD_ONLY_LAYER
	for li in range(7):
		var ang: float = (float(li) / 7.0) * TAU
		var lx: float = sin(ang) * 0.1
		var lz: float = cos(ang) * 0.1
		if lz < 0.0:
			continue  # solo las que caen por detrás/lados, no hacia la cara
		var lock := _cyl(0.018, 0.013, 0.22, mat_locks, 6, body)
		lock.position = Vector3(lx, -0.06, lz)
		lock.rotation.x = -0.15
		lock.layers = HEAD_ONLY_LAYER

	# cadena de oro + colgante — delante del pecho (Z negativo = frente,
	# ya que avanzar es -Z); con Z positivo quedaba detrás de la
	# camiseta, dentro de su propio cuerpo, invisible
	var chain := _torus(0.1, 0.012, mat_gold, 16, body)
	chain.rotation.x = PI / 2.0
	chain.position = Vector3(0.0, -0.22, -0.09)
	var pendant := _box(0.035, 0.045, 0.012, mat_gold, body)
	pendant.position = Vector3(0.0, -0.33, -0.1)

	# torso: camiseta + chaqueta abierta (dos faldones angulados)
	var shirt := _box(0.34, 0.42, 0.2, mat_shirt, body)
	shirt.position = Vector3(0.0, -0.46, 0.0)
	for side in [-1.0, 1.0]:
		var flap := _box(0.15, 0.46, 0.05, mat_jacket, body)
		flap.position = Vector3(side * 0.13, -0.46, 0.09)
		flap.rotation.z = side * -0.08
	var collar := _box(0.36, 0.08, 0.22, mat_jacket, body)
	collar.position = Vector3(0.0, -0.22, 0.0)

	# brazos — cuelgan a los lados, ligeramente hacia delante para que
	# se vean de reojo, como en un cuerpo de primera persona típico
	for side in [-1.0, 1.0]:
		var sleeve := _cyl(0.07, 0.06, 0.48, mat_jacket, 10, body)
		sleeve.position = Vector3(side * 0.22, -0.56, -0.05)
		sleeve.rotation.z = side * 0.12
		var glove := _box(0.07, 0.09, 0.07, mat_glove, body)
		glove.position = Vector3(side * 0.25, -0.82, -0.08)
		var ring := _torus(0.028, 0.006, mat_gold, 10, body)
		ring.rotation.x = PI / 2.0
		ring.position = Vector3(side * 0.25, -0.78, -0.1)

	# pantalón ancho + zapatillas
	for side in [-1.0, 1.0]:
		var thigh := _cyl(0.1, 0.095, 0.34, mat_pants, 10, body)
		thigh.position = Vector3(side * 0.11, -0.95, 0.0)
		var shin := _cyl(0.085, 0.07, 0.36, mat_pants, 10, body)
		shin.position = Vector3(side * 0.11, -1.28, 0.0)
		var sneaker := _box(0.12, 0.08, 0.26, mat_sneaker, body)
		sneaker.position = Vector3(side * 0.11, -1.5, 0.04)
		var sole := _box(0.13, 0.03, 0.27, mat_sole, body)
		sole.position = Vector3(side * 0.11, -1.545, 0.04)


## ---------------- marcadores de teletransporte ----------------

func _build_waypoints() -> void:
	var shelf_x: float = WorldData.SHELF_X
	var table_x: float = WorldData.TABLE_X
	_add_marker("workbench", Vector3(0.0, 0.0, -1.4), "Dinamo")
	_add_marker("shelf", Vector3(shelf_x + 1.3, 0.0, 0.0), "Estantería")
	_add_marker("table", Vector3(table_x - 1.3, 0.0, 0.0), "Mesa de diseño")
	_add_marker("overview", Vector3(0.0, 0.0, 2.4), "Entrada")
	_add_marker("salvage", Vector3(WorldData.SALVAGE_POS.x, 0.0, WorldData.SALVAGE_POS.z - 1.6), "Contenedor")
	_add_marker("escucha", Vector3(2.4, 0.0, -3.6), "Cabina de escucha")
	_add_marker("linea", Vector3(0.7, 0.0, -3.6), "Línea de montaje")


func _add_marker(key: String, pos: Vector3, label: String) -> void:
	# sin aro visible en el suelo: solo la zona de interacción invisible
	# (radio 0.3) para poder pulsar y ir a esa posición
	var area := Interactable.new()
	area.interact_type = "waypoint"
	area.waypoint_key = key
	area.label = "Ir a: " + label
	add_child(area)
	area.position = pos

	var shape := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 0.3
	cshape.height = 0.2
	shape.shape = cshape
	area.add_child(shape)
