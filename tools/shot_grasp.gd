extends SceneTree
## Captura el agarre de cada aparato hallado en primera y tercera persona.
## godot --display-driver x11 --rendering-driver opengl3 --path . --script res://tools/shot_grasp.gd -- /carpeta [id]
func _initialize() -> void:
	Engine.set_meta("sin_fusion", true)
	var out := "/tmp"
	var only := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: only = args[1]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3: await process_frame
	main.get_node("UI").root.visible = false
	var p = main.get_node("Player")
	var wb = main.get_node("WorldBuilder")
	for id in wb._appliance_nodes:
		if only != "" and id != only: continue
		var node: Node3D = wb._appliance_nodes[id]
		var c: Vector3 = node.get_node("Solido").global_position
		var spot := Vector3.INF
		for rad in [1.0, 1.3, 0.8, 1.6]:
			for k in 24:
				var a := float(k) / 24.0 * TAU
				var cand := Vector3(c.x + sin(a) * rad, 1.55, c.z + cos(a) * rad)
				if WorldData.clamp_player(cand).distance_to(cand) < 0.01:
					spot = cand
					break
			if spot != Vector3.INF:
				break
		if spot == Vector3.INF:
			print("SIN_SITIO ", id)
			continue
		p.set_third_person(false)
		p._reach_t = 0.0; p._crouch = 0.0; p._crouch_target = 0.0
		p.position = spot
		p.yaw = atan2(-(c.x - spot.x), -(c.z - spot.z))
		p.pitch = -0.2
		p._apply_yaw_pitch()
		for i in 4: await process_frame
		p.grasp_appliance(node, id)
		p._reach_t = 60.0
		for i in 25: await process_frame
		_shot("fp_" + id, out)
		p.set_third_person(true)
		p.tp_dist = 2.2
		p.tp_orbit = PI / 2.0 + 0.4
		for i in 3: await process_frame
		_shot("tp_" + id, out)
	print("SHOT_DONE")
	quit()

func _shot(n: String, out: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/g_%s.png" % [out, n])
