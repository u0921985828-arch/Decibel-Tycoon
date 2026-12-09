extends RefCounted
## Iconos de interfaz como modelos 3D low poly: cada icono se construye
## con primitivas y prismas extruidos en un SubViewport propio que se
## renderiza una sola vez; la textura resultante se cachea y se usa
## como cualquier Texture2D.

const VIEW_PX := 96
static var _cache: Dictionary = {}


static func get_tex(name: String, host: Node) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var vp := SubViewport.new()
	vp.size = Vector2i(VIEW_PX, VIEW_PX)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(vp)
	var root := Node3D.new()
	root.scale = Vector3.ONE * 0.8
	vp.add_child(root)
	_add_stage(vp)
	_build(name, root)
	var tex := vp.get_texture()
	_cache[name] = tex
	return tex


static func _add_stage(vp: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 35, 0)
	light.light_energy = 1.1
	vp.add_child(light)
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.position = Vector3(0, 0.3, 4.2)
	vp.add_child(cam)
	cam.current = true
	cam.look_at(Vector3.ZERO)


## Iconos monocromos: todo el modelo es blanco y el sombreado lo da la luz.
## El color de cada pieza no se usa en la interfaz de juego.
static func _mat(_col: Color, _metallic: float, _rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.metallic = 0.0
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _part(root: Node3D, mesh: Mesh, col: Color, metallic: float, rough: float, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col, metallic, rough)
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(top_r: float, bottom_r: float, h: float, segs: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = h
	c.radial_segments = segs
	return c


static func _torus(inner_r: float, outer_r: float, rings: int, segs: int) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = segs
	return t


static func _half_ring_pts(r_in: float, r_out: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var a := PI * float(i) / segs
		pts.append(Vector2(cos(a) * r_out, sin(a) * r_out))
	for i in range(segs, -1, -1):
		var a := PI * float(i) / segs
		pts.append(Vector2(cos(a) * r_in, sin(a) * r_in))
	return pts


static func _prism(pts: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := depth * 0.5
	var tris := Geometry2D.triangulate_polygon(pts)
	for i in range(0, tris.size(), 3):
		for k in [0, 1, 2]:
			var p: Vector2 = pts[tris[i + k]]
			st.add_vertex(Vector3(p.x, p.y, h))
		for k in [2, 1, 0]:
			var p: Vector2 = pts[tris[i + k]]
			st.add_vertex(Vector3(p.x, p.y, -h))
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		st.add_vertex(Vector3(a.x, a.y, h))
		st.add_vertex(Vector3(b.x, b.y, h))
		st.add_vertex(Vector3(b.x, b.y, -h))
		st.add_vertex(Vector3(a.x, a.y, h))
		st.add_vertex(Vector3(b.x, b.y, -h))
		st.add_vertex(Vector3(a.x, a.y, -h))
	st.generate_normals()
	return st.commit()


static func _build(name: String, root: Node3D) -> void:
	match name:
		"bolt":
			var pts := PackedVector2Array([Vector2(0.28, 1.0), Vector2(-0.32, 0.08), Vector2(-0.02, 0.08), Vector2(-0.22, -1.0), Vector2(0.34, 0.02), Vector2(0.04, 0.02), Vector2(0.3, 1.0)])
			_part(root, _prism(pts, 0.3), Color8(0xff, 0xc8, 0x3d), 0.2, 0.35)
		"rep":
			_part(root, _cyl(0.55, 0.55, 0.12, 10), Color8(0xf0, 0xb4, 0x3c), 0.7, 0.3, Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
			_part(root, _box(Vector3(0.32, 1.0, 0.05)), Color8(0xd9, 0x42, 0x3f), 0.0, 0.6, Vector3(-0.22, 0.85, -0.12), Vector3(0, 0, 0.28))
			_part(root, _box(Vector3(0.32, 1.0, 0.05)), Color8(0xd9, 0x42, 0x3f), 0.0, 0.6, Vector3(0.22, 0.85, -0.12), Vector3(0, 0, -0.28))
		"cone":
			_part(root, _cyl(0.08, 0.6, 0.9, 8), Color8(0x8a, 0x94, 0xa6), 0.1, 0.5, Vector3.ZERO, Vector3(-PI / 2.0, 0, 0))
			_part(root, _cyl(0.7, 0.7, 0.12, 10), Color8(0x2b, 0x2d, 0x33), 0.2, 0.6, Vector3(0, 0, 0.45), Vector3(-PI / 2.0, 0, 0))
		"magnet":
			_part(root, _prism(_half_ring_pts(0.36, 0.66, 12), 0.2), Color8(0xd9, 0x42, 0x3f), 0.0, 0.5)
			_part(root, _box(Vector3(0.28, 0.5, 0.2)), Color8(0xd9, 0x42, 0x3f), 0.0, 0.5, Vector3(-0.48, -0.25, 0))
			_part(root, _box(Vector3(0.28, 0.5, 0.2)), Color8(0xdd, 0xdf, 0xe4), 0.6, 0.35, Vector3(0.48, -0.25, 0))
		"coil":
			_part(root, _torus(0.26, 0.6, 10, 6), Color8(0xe0, 0x8a, 0x3a), 0.5, 0.4, Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
		"panel":
			_part(root, _box(Vector3(1.2, 1.2, 0.14)), Color8(0xb9, 0x7a, 0x3f), 0.0, 0.8)
			for gy in [-0.4, 0.0, 0.4]:
				_part(root, _box(Vector3(1.0, 0.05, 0.02)), Color8(0x8a, 0x55, 0x26), 0.0, 0.8, Vector3(0, gy, 0.08))
		"wrench":
			var w := Node3D.new()
			w.rotation = Vector3(0, 0, 0.5)
			root.add_child(w)
			_part(w, _box(Vector3(1.2, 0.2, 0.12)), Color8(0xc7, 0xcc, 0xd6), 0.8, 0.3)
			for sy in [-0.22, 0.22]:
				_part(w, _box(Vector3(0.22, 0.42, 0.14)), Color8(0xc7, 0xcc, 0xd6), 0.8, 0.3, Vector3(-0.78, sy, 0))
			_part(w, _torus(0.14, 0.33, 10, 6), Color8(0xc7, 0xcc, 0xd6), 0.8, 0.3, Vector3(0.72, 0, 0), Vector3(PI / 2.0, 0, 0))
			_part(w, _cyl(0.14, 0.14, 0.16, 6), Color8(0x2b, 0x2d, 0x33), 0.0, 0.8, Vector3(0.72, 0, 0), Vector3(PI / 2.0, 0, 0))
		"ruler":
			_part(root, _prism(PackedVector2Array([Vector2(-0.75, -0.75), Vector2(-0.75, 0.75), Vector2(0.75, -0.75)]), 0.12), Color8(0xe8, 0xc1, 0x5a), 0.0, 0.5)
		"lock":
			_part(root, _box(Vector3(0.9, 0.72, 0.26)), Color8(0xc7, 0xcc, 0xd6), 0.7, 0.35, Vector3(0, -0.2, 0))
			_part(root, _prism(_half_ring_pts(0.2, 0.34, 12), 0.16), Color8(0xc7, 0xcc, 0xd6), 0.7, 0.35, Vector3(0, 0.3, 0))
			_part(root, _cyl(0.08, 0.08, 0.04, 8), Color8(0x2b, 0x2d, 0x33), 0.0, 0.6, Vector3(0, -0.15, 0.14), Vector3(PI / 2.0, 0, 0))
		"close":
			_part(root, _box(Vector3(1.3, 0.26, 0.26)), Color8(0xf2, 0xf0, 0xe8), 0.0, 0.5, Vector3.ZERO, Vector3(0, 0, PI / 4.0))
			_part(root, _box(Vector3(1.3, 0.26, 0.26)), Color8(0xf2, 0xf0, 0xe8), 0.0, 0.5, Vector3.ZERO, Vector3(0, 0, -PI / 4.0))
