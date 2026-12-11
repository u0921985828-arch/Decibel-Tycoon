# Bot de progresión (2 giros/s por defecto). Ojo: reset_progress BORRA tu partida; haz copia antes.
# godot --headless --path . --script res://tools/soak.gd -- <cm_add> <coste_x> <cantidad_x> <giros_s>   (ej.: 0 1 1 2)
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var cm_add := float(a[0]); var cs := float(a[1]); var amt := float(a[2]); var cps := float(a[3])
	var gs = root.get_node("GameState")
	gs.reset_progress()
	for u in gs.upgrades:
		u["costMult"] = u["costMult"] + cm_add
		u["baseCost"] = u["baseCost"] * cs
		u["amount"] = u["amount"] * amt
	var t := 0.0; var dt := 0.5
	var mile := {}
	var cfg := {"liters": 2.0, "thick": 12.0, "boxType": "sellada", "boxLabel": "Sellada", "material": "carton", "materialLabel": "Cartón", "driverCount": 1, "driverSizeId": "4"}
	var nxt := 1
	while t < 3600.0 * 60.0 and nxt <= 8:
		t += dt
		gs.gain_watts(gs.click_gain() * cps * dt)
		gs.tick_passive(dt); gs.tick_jobs(dt); gs.tick_salvage(dt)
		var best := -1; var bc := 1e30
		for i in gs.upgrades.size():
			var u = gs.upgrades[i]
			var c = gs.upgrade_cost(u)
			if c < bc and c <= gs.watts and u["minPhase"] <= gs.phase_index(): best = i; bc = c
		if best >= 0: gs.buy_upgrade(best)
		var cost = gs.build_cost_for(cfg)
		for k in cost["pieces"]:
			if gs.pieces[k] < cost["pieces"][k]: gs.craft_piece(k)
		if gs.models.size() < 8 and gs.can_build(cfg)["ok"]: gs.build_model(cfg)
		if gs.phase_index() >= nxt:
			mile["f%d" % nxt] = snappedf(t / 3600.0, 0.01); nxt += 1
	print("TUNE ", a, " ", mile)
	quit()
