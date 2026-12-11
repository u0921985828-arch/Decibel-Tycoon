extends SceneTree
## Saca el PLANO de todo lo que hay en el mundo del juego:
##  - docs/planos/<objeto>.json : despiece completo en mm (forma, medidas,
##    posición, giro, material) de cada pieza.
##  - docs/planos/<objeto>.png  : alzado, perfil y planta acotados.
##  - docs/planos/INDICE.md     : tabla de objetos con medidas totales y nº de piezas.
## Uso: godot --display-driver x11 --rendering-driver opengl3 --path . --script res://tools/bake_blueprints.gd
## (los nodos se aíslan con WorldBuilder._group; los aparatos y herramientas
## se construyen sueltos con sus propias funciones)

var wb: Node3D
var studio := Node3D.new()
var out_dir := "res://docs/planos"
var cur_node: Node3D

func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.get_node("UI").root.visible = false
	main.get_node("Player").visible = false
	for n in main.find_children("*", "WorldEnvironment", true, false): n.queue_free()
	for n in main.find_children("*", "Light3D", true, false): n.queue_free()
	wb = main.get_node("WorldBuilder")
	root.add_child(studio)
	_studio_env()
	root.msaa_3d = Viewport.MSAA_4X
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	await process_frame

	var items: Array = []  # [id, titulo, nodo]
	for gname in ["Sala", "Patio", "Panel_herramientas", "Estacion_dinamo", "Estacion_estanteria", "Estacion_mesa_diseno", "Estacion_proyectos", "Estacion_escucha", "Estacion_linea"]:
		var g: Node3D = wb.get_node_or_null(gname)
		if g != null:
			items.append([gname.to_lower(), gname.replace("_", " "), g])
	for def in root.get_node("GameState").FOUND_APPLIANCES:
		var a: Node3D = wb._build_found_appliance(def, Vector3.ZERO, 0.0)
		a.get_parent().remove_child(a)
		a.visible = false
		studio.add_child(a)
		items.append(["aparato_" + String(def["id"]), "Aparato " + String(def["name"]), a])
	for k in ["destornillador", "pistola_calor", "iman", "calibre", "bobinadora", "prensa", "sierra_banco", "fresadora", "microfono", "camara_anecoica"]:
		var t := Node3D.new()
		studio.add_child(t)
		t.visible = false
		wb._fill_tool_model(k, t)
		items.append(["herramienta_" + k, "Herramienta " + k, t])
	# todo el wb fuera de vista salvo el objeto en curso
	var index := ["# Índice de planos\n", "Generado por `tools/bake_blueprints.gd`. Medidas en mm (ancho × alto × fondo, caja envolvente).\n", "| Objeto | Piezas | Ancho | Alto | Fondo | Plano |", "|---|---|---|---|---|---|"]
	for it in items:
		var id: String = it[0]
		var node: Node3D = it[2]
		for c in wb.get_children():
			if c is Node3D: c.visible = false
		for it2 in items: (it2[2] as Node3D).visible = false
		node.visible = true
		cur_node = node
		var parts: Array = []
		_collect(node, parts, node)
		var bb: AABB = _bounds_of(parts)
		var sz := bb.size * 1000.0
		var data := {"id": id, "titulo": it[1], "unidad": "mm", "caja": {"ancho": snappedf(sz.x, 1), "alto": snappedf(sz.y, 1), "fondo": snappedf(sz.z, 1)}, "origen_caja_mm": [snappedf(bb.position.x * 1000, 1), snappedf(bb.position.y * 1000, 1), snappedf(bb.position.z * 1000, 1)], "piezas": parts}
		var f := FileAccess.open("%s/%s.json" % [out_dir, id], FileAccess.WRITE)
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
		await _render_views(node, bb, id, it[1], sz)
		index.append("| %s | %d | %.0f | %.0f | %.0f | ![](%s.png) |" % [it[1], parts.size(), sz.x, sz.y, sz.z, id])
		print("PLANO ", id, " piezas=", parts.size(), " ", sz)
	var fi := FileAccess.open("%s/INDICE.md" % out_dir, FileAccess.WRITE)
	fi.store_string("\n".join(index) + "\n")
	fi.close()
	quit()

func _studio_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.96, 0.97, 0.99)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new(); we.environment = env; studio.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); sun.light_energy = 0.7; sun.shadow_enabled = false; studio.add_child(sun)

func _mat_info(mi: MeshInstance3D) -> Dictionary:
	var m = mi.material_override
	if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		m = mi.mesh.surface_get_material(0)
	if m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		var d := {"color": "#" + sm.albedo_color.to_html(sm.albedo_color.a < 1.0), "rugosidad": snappedf(sm.roughness, 0.01)}
		if sm.metallic > 0.0: d["metal"] = snappedf(sm.metallic, 0.01)
		if sm.emission_enabled: d["emision"] = "#" + sm.emission.to_html(false)
		return d
	return {}

func _collect(n: Node, out: Array, rootn: Node3D) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as Node3D).is_visible_in_tree() or (c is MeshInstance3D and (c as MeshInstance3D).mesh != null and c.visible):
			var mi := c as MeshInstance3D
			var gt: Transform3D = mi.global_transform
			var sc := gt.basis.get_scale()
			var mesh: Mesh = mi.mesh
			var p := {"nodo": String(mi.name), "pos_mm": [snappedf(gt.origin.x * 1000, 0.1), snappedf(gt.origin.y * 1000, 0.1), snappedf(gt.origin.z * 1000, 0.1)]}
			var e := gt.basis.orthonormalized().get_euler() * 180.0 / PI
			if e.length() > 0.05: p["giro_grados"] = [snappedf(e.x, 0.1), snappedf(e.y, 0.1), snappedf(e.z, 0.1)]
			if mesh is BoxMesh:
				p["forma"] = "caja"; var s: Vector3 = (mesh as BoxMesh).size * sc * 1000.0
				p["medidas_mm"] = [snappedf(s.x, 0.1), snappedf(s.y, 0.1), snappedf(s.z, 0.1)]
			elif mesh is CylinderMesh:
				var cm := mesh as CylinderMesh
				p["forma"] = "cono" if (cm.top_radius < 0.0001 or cm.bottom_radius < 0.0001) else "cilindro"
				p["radio_sup_mm"] = snappedf(cm.top_radius * sc.x * 1000, 0.1); p["radio_inf_mm"] = snappedf(cm.bottom_radius * sc.x * 1000, 0.1); p["alto_mm"] = snappedf(cm.height * sc.y * 1000, 0.1)
			elif mesh is SphereMesh:
				p["forma"] = "esfera"; p["radio_mm"] = snappedf((mesh as SphereMesh).radius * sc.x * 1000, 0.1)
			elif mesh is CapsuleMesh:
				p["forma"] = "capsula"; p["radio_mm"] = snappedf((mesh as CapsuleMesh).radius * sc.x * 1000, 0.1); p["alto_mm"] = snappedf((mesh as CapsuleMesh).height * sc.y * 1000, 0.1)
			elif mesh is TorusMesh:
				p["forma"] = "toro"; p["radio_int_mm"] = snappedf((mesh as TorusMesh).inner_radius * sc.x * 1000, 0.1); p["radio_ext_mm"] = snappedf((mesh as TorusMesh).outer_radius * sc.x * 1000, 0.1)
			elif mesh is PlaneMesh:
				p["forma"] = "plano"; var ps: Vector2 = (mesh as PlaneMesh).size
				p["medidas_mm"] = [snappedf(ps.x * sc.x * 1000, 0.1), snappedf(ps.y * sc.z * 1000, 0.1)]
			else:
				p["forma"] = mesh.get_class()
				var ab: AABB = mesh.get_aabb(); p["caja_mm"] = [snappedf(ab.size.x * sc.x * 1000, 0.1), snappedf(ab.size.y * sc.y * 1000, 0.1), snappedf(ab.size.z * sc.z * 1000, 0.1)]
			var mi_info := _mat_info(mi)
			if not mi_info.is_empty(): p["material"] = mi_info
			out.append(p)
		if c is Node:
			_collect(c, out, rootn)

func _bounds_of(parts_nodes: Array) -> AABB:
	# caja envolvente real de los mallas del nodo mostrado (en m)
	var acc: Array = [null]
	wb._mesh_bounds(cur_node, cur_node.global_transform, acc)
	return acc[0] if acc[0] != null else AABB()

func _line(a: Vector3, b: Vector3, parent: Node3D, col := Color(0.85, 0.1, 0.1), t := 0.006) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new()
	var d := b - a
	bm.size = Vector3(maxf(absf(d.x), t), maxf(absf(d.y), t), maxf(absf(d.z), t))
	mi.mesh = bm; mi.material_override = m; mi.position = (a + b) * 0.5; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _dim(text: String, a: Vector3, b: Vector3, off: Vector3, parent: Node3D, size_m: float) -> void:
	var t := size_m * 0.004
	var a2 := a + off; var b2 := b + off
	_line(a, a2, parent, Color(0.4, 0.4, 0.45), t * 0.5); _line(b, b2, parent, Color(0.4, 0.4, 0.45), t * 0.5)
	_line(a2, b2, parent, Color(0.85, 0.1, 0.1), t)
	var l := Label3D.new(); l.text = text; l.font_size = 48; l.pixel_size = size_m * 0.0011; l.modulate = Color(0.75, 0.05, 0.05); l.outline_size = 12; l.outline_modulate = Color.WHITE
	l.no_depth_test = true; l.position = (a2 + b2) * 0.5 + off.normalized() * size_m * 0.03
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)

func _render_views(node: Node3D, bb: AABB, id: String, title: String, sz_mm: Vector3) -> void:
	var holder := Node3D.new(); studio.add_child(holder)
	var span := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	var c := bb.get_center()
	var cam := Camera3D.new(); studio.add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span * 1.55 * 0.6 + 0.2
	cam.size = maxf(cam.size, 0.3)
	var imgs: Array[Image] = []
	var views := [["ALZADO", Vector3(0, 0, 1), Vector3.UP], ["PERFIL", Vector3(1, 0, 0), Vector3.UP], ["PLANTA", Vector3(0, 1, 0), Vector3(0, 0, -1)]]
	for v in views:
		for ch in holder.get_children(): ch.queue_free()
		var dir: Vector3 = v[1]
		var up: Vector3 = v[2]
		# ancho/alto mostrados de esta vista
		var right := up.cross(dir).normalized() if dir != Vector3(0, 1, 0) else Vector3(1, 0, 0)
		var w_m := absf(bb.size.dot(right.abs())) ; var h_m := absf(bb.size.dot(up.abs()))
		cam.size = maxf(maxf(w_m * 720.0 / 1280.0 * 1.0, h_m), 0.1) * 1.9
		cam.position = c + dir * (span * 3.0 + 3.0)
		cam.look_at(c, up)
		# cotas: ancho abajo, alto a la derecha
		var half_r := right * w_m * 0.5; var half_u := up * h_m * 0.5
		var bl := c - half_r - half_u; var br := c + half_r - half_u; var tr := c + half_r + half_u
		var off_dir := -up * span * 0.12
		_dim("%d mm" % int(round(w_m * 1000.0)), bl, br, off_dir, holder, cam.size)
		_dim("%d mm" % int(round(h_m * 1000.0)), br, tr, right * span * 0.12, holder, cam.size)
		var tl := Label3D.new(); tl.text = "%s — %s" % [title, v[0]]; tl.font_size = 56; tl.pixel_size = cam.size * 0.0011; tl.modulate = Color(0.1, 0.1, 0.15); tl.outline_size = 10; tl.outline_modulate = Color.WHITE
		tl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tl.no_depth_test = true
		tl.position = c + up * (h_m * 0.5 + span * 0.14) ; holder.add_child(tl)
		for i in 3: await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8); im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
		imgs.append(im)
	var sheet := Image.create(2400, 450, false, Image.FORMAT_RGB8)
	for i in 3: sheet.blit_rect(imgs[i], Rect2i(0, 0, 800, 450), Vector2i(i * 800, 0))
	sheet.save_png(ProjectSettings.globalize_path("%s/%s.png" % [out_dir, id]))
	holder.queue_free(); cam.queue_free()
