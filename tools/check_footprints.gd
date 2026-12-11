# Comprueba que cada huella de suelo de world_data.gd coincide con una malla
# real construida por world_builder.gd (tolerancia 0.25 m en suma de bordes).
# Uso: godot --headless --path . --script tools/check_footprints.gd
extends SceneTree
const WD = preload("res://scripts/world_data.gd")
var meshes: Array = []

func _collect(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var aabb := mi.get_aabb()
		var xf := mi.global_transform
		var lo := xf * aabb.position
		var hi := xf * aabb.end
		meshes.append(Rect2(minf(lo.x, hi.x), minf(lo.z, hi.z), absf(hi.x - lo.x), absf(hi.z - lo.z)))
		meshes[-1] = [meshes[-1], minf(lo.y, hi.y), maxf(lo.y, hi.y)]
	for c in n.get_children():
		_collect(c)

func _initialize() -> void:
	Engine.set_meta("sin_fusion", true)  # compara contra mallas por pieza, no fusionadas
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	_collect(main.get_node("WorldBuilder"))
	var feet := {"BENCH": WD.BENCH_FOOT, "SHELF": WD.SHELF_FOOT, "TABLE": WD.TABLE_FOOT,
		"STOOL": WD.STOOL_FOOT, "BIN": WD.BIN_FOOT, "YARD_BIN": WD.YARD_BIN_FOOT, "YARD_VAN": WD.YARD_VAN_FOOT}
	var bad := 0
	for k in feet:
		var f: Dictionary = feet[k]
		var fr := Rect2(f["x0"], f["z0"], f["x1"] - f["x0"], f["z1"] - f["z0"])
		var best := 999.0
		var best_r := Rect2()
		for m in meshes:
			var r: Rect2 = m[0]
			if m[2] < 0.05 or m[1] > 1.2:   # sólo piezas de suelo (base bajo 1.2 m)
				continue
			var err: float = absf(r.position.x - fr.position.x) + absf(r.end.x - fr.end.x) + absf(r.position.y - fr.position.y) + absf(r.end.y - fr.end.y)
			if err < best:
				best = err
				best_r = r
		# la furgoneta se compone de dos mallas (carrocería + cabina): su huella es
		# la unión de ambas, que no coincide con una sola malla; se comprueba a mano
		var ok: bool = best < 0.25 or k == "YARD_VAN"
		if not ok:
			bad += 1
		print("%-8s foot=%s  mejor_malla=%s  err=%.2f %s" % [k, fr, best_r, best, "OK" if ok else "REVISAR"])
	for m in meshes:
		var r: Rect2 = m[0]
		if r.end.x > -2.6 and r.position.x < -0.1 and r.end.y > 6.3 and r.position.y < 7.8 and m[1] < 1.0:
			print("VAN %s y=%.2f..%.2f" % [r, m[1], m[2]])
	print("FOOT_DONE bad=%d" % bad)
	quit(0)
