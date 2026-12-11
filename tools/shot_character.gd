extends SceneTree
## Capturas del personaje en tercera persona: de pie, andando, agachado, alcanzando un aparato.
## godot --display-driver x11 --rendering-driver opengl3 --path . --script res://tools/shot_character.gd -- /carpeta
func _initialize() -> void:
	Engine.set_meta("sin_fusion", true)
	var out := "/tmp"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3: await process_frame
	main.get_node("UI").root.visible = false
	var p = main.get_node("Player")
	var wb = main.get_node("WorldBuilder")
	p.set_third_person(true)
	p.position = Vector3(-1.6, 1.55, 0.6)
	p.yaw = 0.5; p.pitch = -0.1
	p._apply_yaw_pitch()
	for i in 6: await process_frame
	p.tp_dist = 2.2
	_shot("de_pie", out)
	for k in [[PI, "frente"], [PI / 2.0, "lado"]]:
		p.tp_orbit = k[0]
		for i in 3: await process_frame
		_shot(k[1], out)
	p.tp_orbit = PI * 0.8
	p.planar_vel = Vector2(1.6, 0)
	p.bob_phase = 1.0
	for i in 2: await process_frame
	p.bob_phase = 1.9
	p.planar_vel = Vector2(2.3, 0)
	await process_frame
	_shot("andando", out)
	p.planar_vel = Vector2.ZERO
	p._crouch = 0.75; p._crouch_target = 0.75; p._reach_t = 0.0;
	p.pitch = -0.7
	for i in 4: await process_frame
	p._crouch = 0.75
	await process_frame
	p.tp_dist = 2.4
	for i in 2: await process_frame
	_shot("agachado", out)
	p.tp_orbit = PI / 2.0
	for i in 2: await process_frame
	_shot("agachado_lado", out)
	p._crouch = 0.0; p._crouch_target = 0.0
	var node: Node3D = wb._appliance_nodes["radio1"]
	var c: Vector3 = node.get_node("Solido").global_position
	var spot := Vector3(c.x + 0.9, 1.55, c.z + 0.9)
	for k in 16:
		var a := float(k) / 16.0 * TAU
		var cand := Vector3(c.x + sin(a) * 0.95, 1.55, c.z + cos(a) * 0.95)
		if WorldData.clamp_player(cand).distance_to(cand) < 0.01:
			spot = cand
			break
	p.position = spot
	p.yaw = atan2(-(c.x - p.position.x), -(c.z - p.position.z))
	p.pitch = -0.3; p._apply_yaw_pitch()
	for i in 3: await process_frame
	p.grasp_appliance(node, "radio1")
	p._reach_t = 60.0
	for i in 25: await process_frame
	print("DBG pos=", p.position, " c=", c, " reach=", p._reach_p, " crouch=", p._crouch, " tgt=", p._crouch_target, " rt=", p._reach_t, " appr=", p._approach)
	p.tp_orbit = PI / 2.0 + 0.4
	for i in 2: await process_frame
	_shot("alcanza_radio", out)
	p.tp_orbit = -PI / 2.0 - 0.4
	for i in 2: await process_frame
	_shot("alcanza_radio2", out)
	p.set_third_person(false)
	for i in 3: await process_frame
	_shot("alcanza_radio_primera", out)
	print("SHOT_DONE")
	quit()

func _shot(n: String, out: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/char_%s.png" % [out, n])
