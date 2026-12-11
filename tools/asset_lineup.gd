extends SceneTree
## Hoja de modelos estilo Blender: cada objeto aislado en fila, con separación
## fija, caja envolvente, regla en cm y medidas (ancho x alto x fondo) contra
## una referencia real.
## Uso: godot --display-driver x11 --rendering-driver opengl3 --path . --script res://tools/asset_lineup.gd -- <carpeta_salida>

# referencia real en cm: [ancho, alto, fondo]; <=0 = no se compara ese eje
const REF := {
	"destornillador": [20, 4, 4], "pistola_calor": [26, 20, 6], "iman": [18, 2, 2],
	"calibre": [20, 8, 2], "bobinadora": [30, 20, 25], "prensa": [30, 45, 25],
	"sierra_banco": [50, 30, 40], "fresadora": [20, 28, 18], "microfono": [20, 5, 5],
	"camara_anecoica": [40, 25, 40],
	"radio1": [45, 30, 20], "cascos1": [20, 20, 10], "tele1": [50, 45, 45],
	"puerta1": [80, 200, 5], "mueble1": [120, 80, 45], "ampli1": [43, 18, 35],
	"bafle1": [40, 65, 35], "cabina1": [48, 50, 45],
}
var wb: Node3D
var studio := Node3D.new()
var out_dir := "/tmp"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.get_node("UI").root.visible = false
	for n in main.find_children("*", "WorldEnvironment", true, false): n.queue_free()
	for n in main.find_children("*", "Light3D", true, false): n.queue_free()
	wb = main.get_node("WorldBuilder")
	wb.visible = false
	main.get_node("Player").visible = false
	root.add_child(studio)
	_studio_env()
	root.msaa_3d = Viewport.MSAA_4X
	await process_frame

	var tools: Array = []
	for k in ["destornillador", "pistola_calor", "iman", "calibre", "bobinadora", "prensa", "sierra_banco", "fresadora", "microfono", "camara_anecoica"]:
		var g := Node3D.new()
		wb._fill_tool_model(k, g)
		g.scale = Vector3.ONE * wb.TOOL_WORLD_SCALE
		tools.append([k, g])
	var apps: Array = []
	for def in root.get_node("GameState").FOUND_APPLIANCES:
		var n: Node3D = wb._build_found_appliance(def, Vector3.ZERO, 0.0)
		n.get_parent().remove_child(n)
		apps.append([String(def["id"]), n])
	await _row("herramientas_1", tools.slice(0, 5))
	await _row("herramientas_2", tools.slice(5, 10))
	await _row("aparatos_1", apps.slice(0, 4))
	await _row("aparatos_2", apps.slice(4, 8))
	var stations: Array = []
	for gname in ["Panel_herramientas", "Estacion_dinamo", "Estacion_estanteria", "Estacion_mesa_diseno", "Estacion_proyectos", "Estacion_escucha", "Estacion_linea", "Patio"]:
		var gn: Node3D = wb.get_node_or_null(gname)
		if gn != null:
			gn.get_parent().remove_child(gn)
			stations.append([gname, gn])
	await _row("estaciones_1", stations.slice(0, 3))
	await _row("estaciones_2", stations.slice(3, 6))
	await _row("estaciones_3", stations.slice(6, 8))
	quit()

func _studio_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.21, 0.23)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.77, 0.82)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new(); we.environment = env; studio.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, -35, 0); sun.light_energy = 0.9; studio.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-30, 140, 0); fill.light_energy = 0.35; studio.add_child(fill)

func _bounds(n: Node3D) -> AABB:
	var acc: Array = [null]
	wb._mesh_bounds(n, n.transform, acc)
	return acc[0] if acc[0] != null else AABB()

func _line_box(a: AABB, parent: Node3D, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var t := 0.004
	for ax in 3:
		for i in 4:
			var s := Vector3(t, t, t); s[ax] = a.size[ax]
			var p := a.position + a.size * 0.5
			var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
			p[o1] = a.position[o1] + (a.size[o1] if i & 1 else 0.0)
			p[o2] = a.position[o2] + (a.size[o2] if i & 2 else 0.0)
			var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s
			mi.mesh = bm; mi.material_override = m; mi.position = p; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)

func _label(text: String, pos: Vector3, parent: Node3D, size := 34, col := Color.WHITE) -> void:
	var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = 0.0016
	l.modulate = col; l.outline_size = 8; l.position = pos; l.no_depth_test = true; l.fixed_size = false
	parent.add_child(l)

func _row(title: String, items: Array) -> void:
	for c in studio.get_children():
		if c is Node3D and c.name.begins_with("row_"):
			studio.remove_child(c)
			c.free()
	var rowroot := Node3D.new(); rowroot.name = "row_" + title; studio.add_child(rowroot)
	var x := 0.0
	var report := []
	var maxh := 0.0
	for it in items:
		var key: String = it[0]; var n: Node3D = it[1]
		rowroot.add_child(n)
		var bb := _bounds(n)
		n.position = Vector3(x - bb.position.x, -bb.position.y, -(bb.position.z + bb.size.z * 0.5))
		var w := AABB(Vector3(x, 0, -bb.size.z * 0.5), bb.size)
		_line_box(w, rowroot, Color(1.0, 0.8, 0.2, 1))
		var cm := bb.size * 100.0
		var ref: Array = REF.get(key, [0, 0, 0])
		var flag := ""
		for i in 3:
			if ref[i] > 0 and (cm[i] / ref[i] > 1.35 or cm[i] / ref[i] < 0.7):
				flag = " (!)"
		_label("%s\n%.0f x %.0f x %.0f cm%s\nref %d x %d x %d" % [key, cm.x, cm.y, cm.z, flag, ref[0], ref[1], ref[2]], Vector3(x + bb.size.x * 0.5, -0.1, 0.0), rowroot, 30, Color(1, 0.5, 0.4) if flag != "" else Color(0.7, 1, 0.7))
		report.append("%s: %.1f x %.1f x %.1f cm  ref %s%s" % [key, cm.x, cm.y, cm.z, str(ref), flag])
		maxh = maxf(maxh, bb.size.y)
		x += bb.size.x + 0.18
	# suelo, regla de 10 en 10 cm (marcas altas cada metro)
	var floor_m := StandardMaterial3D.new(); floor_m.albedo_color = Color(0.3, 0.31, 0.34)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(x + 2, 3); fl.mesh = pm; fl.material_override = floor_m
	fl.position = Vector3(x * 0.5, -0.001, 0); rowroot.add_child(fl)
	var tick_m := StandardMaterial3D.new(); tick_m.albedo_color = Color(0.9, 0.9, 0.9); tick_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for ti in range(0, int(x * 10.0) + 2):
		var tk := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.004, 0.03 if ti % 10 else 0.08, 0.004)
		tk.mesh = bm; tk.material_override = tick_m; tk.position = Vector3(ti * 0.1, -0.2 + bm.size.y * 0.5, 0.6); rowroot.add_child(tk)
	# vistas
	var cam := Camera3D.new(); studio.add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var span := x + 0.4
	cam.size = maxf(span * 720.0 / 1280.0, maxh + 0.7)
	var cy := -0.5 + cam.size * 0.5
	cam.position = Vector3(x * 0.5, cy, 6.0)
	cam.look_at(Vector3(x * 0.5, cy, 0.0))
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("%s/lineup_%s_frente.png" % [out_dir, title])
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 40
	var dist := span * 0.9
	cam.position = Vector3(x * 0.5 + span * 0.18, span * 0.28, dist)
	cam.look_at(Vector3(x * 0.5, 0.25, 0.0))
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("%s/lineup_%s_persp.png" % [out_dir, title])
	cam.queue_free()
	var f := FileAccess.open("%s/lineup_%s.txt" % [out_dir, title], FileAccess.WRITE)
	f.store_string("\n".join(report))
	f.close()
