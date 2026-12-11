# Bot de progresión: godot --headless --path . --script res://tools/soak.gd  (guarda y restaura tu partida a mano: reset_progress la borra)
extends SceneTree
# bot: 4 giros/s de manivela, compra mejoras baratas, fabrica piezas y modelos. Mide hitos en segundos simulados.
func _initialize() -> void:
	var gs = root.get_node("GameState")
	gs.reset_progress()
	var t := 0.0; var dt := 0.25
	var mile := {}
	var cfg := {"liters": 2.0, "thick": 12.0, "boxType": "sellada", "boxLabel": "Sellada", "material": "carton", "materialLabel": "Cartón", "driverCount": 1, "driverSizeId": "4"}
	while t < 3600.0 * 2.0:
		t += dt
		gs.gain_watts(gs.click_gain() * 4.0 * dt)
		gs.tick_passive(dt); gs.tick_jobs(dt); gs.tick_salvage(dt)
		# comprar la mejora más barata asequible
		var best := -1; var bc := 1e30
		for i in gs.upgrades.size():
			var c = gs.upgrade_cost(gs.upgrades[i])
			if c < bc and c <= gs.watts and gs.upgrades[i]["minPhase"] <= gs.phase_index(): best = i; bc = c
		if best >= 0:
			gs.buy_upgrade(best)
		var cost = gs.build_cost_for(cfg)
		for k in cost["pieces"]:
			if gs.pieces[k] < cost["pieces"][k]: gs.craft_piece(k)
		if gs.models.size() < 8 and gs.can_build(cfg)["ok"]:
			gs.build_model(cfg)
		if gs.models.size() == 1 and not mile.has("1er modelo"): mile["1er modelo"] = t
		if gs.models.size() == 5 and not mile.has("5 modelos"): mile["5 modelos"] = t
		if gs.phase_index() >= 1 and not mile.has("fase1"): mile["fase1"] = t
		if gs.phase_index() >= 2 and not mile.has("fase2"): mile["fase2"] = t
		if gs.phase_index() >= 3 and not mile.has("fase3"): mile["fase3"] = t
	print("SOAK ", mile, " watts=", snappedf(gs.watts, 1), " wps=", snappedf(gs.watts_per_sec, 0.1), " models=", gs.models.size(), " fase=", gs.phase_index())
	quit()
