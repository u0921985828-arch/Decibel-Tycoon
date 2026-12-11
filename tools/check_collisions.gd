extends SceneTree
## Física de colisiones: (1) el jugador nunca queda dentro de una huella ni de un aparato,
## (2) pegado a cada mueble, mirándolo, ni los brazos ni los dedos entran en un sólido.
## godot --display-driver x11 --rendering-driver opengl3 --path . --script res://tools/check_collisions.gd  (necesita pantalla/xvfb)
func _initialize() -> void:
	Engine.set_meta("sin_fusion", true)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3: await process_frame
	main.get_node("UI").root.visible = false
	var WD = load("res://scripts/world_data.gd")
	var p = main.get_node("Player")
	var bad := 0
	var feet: Dictionary = WD.footprints()
	# (1) rejilla de posiciones: tras el empuje nunca dentro de huella (margen real)
	var inside := 0; var n := 0
	for xi in range(-40, 41):
		for zi in range(-48, 112):
			var pos := Vector3(xi * 0.1, 1.55, zi * 0.1)
			var out: Vector3 = WD.clamp_player(pos)
			n += 1
			for k in feet:
				var f: Dictionary = feet[k]
				if out.x > f["x0"] + 0.01 and out.x < f["x1"] - 0.01 and out.z > f["z0"] + 0.01 and out.z < f["z1"] - 0.01:
					inside += 1
					if inside <= 6: print("COLL dentro: ", k, " pos=", pos.snapped(Vector3(0.1, 0.1, 0.1)), " -> ", out.snapped(Vector3(0.01, 0.01, 0.01)))
	# aparatos hallados (rectángulos orientados)
	var inside_obb := 0
	for id in WD.dyn_obbs:
		var o: Dictionary = WD.dyn_obbs[id]
		for xi in range(-12, 13):
			for zi in range(-12, 13):
				var q := Vector3(o["pos"].x + xi * 0.1, 1.55, o["pos"].y + zi * 0.1)
				var o2: Vector3 = WD.clamp_player(q)
				var loc := (Vector2(o2.x, o2.z) - (o["pos"] as Vector2)).rotated(o["rot"])
				var c: Vector2 = o["c"]; var hh: Vector2 = o["h"]
				if absf(loc.x - c.x) < hh.x - 0.01 and absf(loc.y - c.y) < hh.y - 0.01:
					inside_obb += 1
	print("COLL aparatos=%d dentro_de_aparato=%d" % [WD.dyn_obbs.size(), inside_obb])
	bad += 1 if inside_obb > 0 else 0
	print("COLL rejilla=%d dentro_de_huella=%d" % [n, inside])
	bad += 1 if inside > 0 else 0
	# (2) pegado a cada mueble, mirando al centro
	var pen_total := 0
	for k in feet:
		var f: Dictionary = feet[k]
		var c := Vector2((f["x0"] + f["x1"]) / 2.0, (f["z0"] + f["z1"]) / 2.0)
		for side in 4:
			var from: Vector2
			match side:
				0: from = Vector2(c.x, f["z1"] + 0.36)
				1: from = Vector2(c.x, f["z0"] - 0.36)
				2: from = Vector2(f["x1"] + 0.36, c.y)
				_: from = Vector2(f["x0"] - 0.36, c.y)
			var pos: Vector3 = WD.clamp_player(Vector3(from.x, 1.55, from.y))
			# sitios inalcanzables (pared detrás, otro mueble): no hay jugador posible
			if pos.distance_to(Vector3(from.x, 1.55, from.y)) > 0.05:
				continue
			p.global_position = Vector3(pos.x, 1.55, pos.z)
			var d := c - Vector2(pos.x, pos.z)
			p.yaw = atan2(-d.x, -d.y)
			p.pitch = -0.2
			p._held_t = 0.0
			for i in 14: await process_frame
			var pen := 0
			for mi in p.get_node("Head/Camera3D").find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				var bb: AABB = m.global_transform * m.get_aabb()
				if bb.size.length() > 0.5: continue
				if p._blocked(bb.get_center(), 0.004):
					pen += 1
					if pen == 1:
						var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.004; q.shape = sp; q.transform = Transform3D(Basis(), bb.get_center()); q.collision_mask = 4
						for r in p.get_world_3d().direct_space_state.intersect_shape(q, 2): print("COLL   solido: ", r["collider"].get_parent().name, "/", r["collider"].name, " en ", (r["collider"] as Node3D).global_position.snapped(Vector3(0.01, 0.01, 0.01)), " forma ", ((r["collider"] as Node).get_child(0) as CollisionShape3D).shape.size)
					if pen == 1: print("COLL   ej: ", k, " lado ", side, " jugador=", pos.snapped(Vector3(0.01, 0.01, 0.01)), " pieza=", m.get_path().get_concatenated_names().right(30), " en ", bb.get_center().snapped(Vector3(0.01, 0.01, 0.01)), " retract=", snappedf(p._retract, 0.01))
			pen_total += pen
			if pen > 0: print("COLL penetra: %s lado %d (%d piezas de mano dentro)" % [k, side, pen])
	print("COLL manos_dentro_de_solidos=", pen_total)
	bad += 1 if pen_total > 0 else 0
	print("COLL_DONE bad=%d" % bad)
	quit(bad)
