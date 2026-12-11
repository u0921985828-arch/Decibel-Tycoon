extends SceneTree
## Comprueba que el guardado es robusto: ida y vuelta, datos corruptos y puestos de pago.
## godot --headless --path . --script res://tools/check_save.gd   (borra la partida: usa tools/run_checks.sh)
func _initialize() -> void:
	var gs = root.get_node("GameState")
	var bad := 0
	gs.reset_progress(); gs.gain_watts(5000.0); gs.buy_upgrade(0)
	var a: Dictionary = gs.serialize(); a.erase("lastSave")
	gs.deserialize(JSON.parse_string(JSON.stringify(gs.serialize())))
	var b: Dictionary = gs.serialize(); b.erase("lastSave")
	if JSON.stringify(a) != JSON.stringify(b): print("SAVE roundtrip FAIL"); bad += 1
	for junk in [{"models": 5}, {"upgrades": [1, 2]}, {"watts": "x"}, {"toolsBought": null}, {"pieces": {"conos": 99999}, "watts": -50}, {"jobs": 3}, {"toolsInStation": {"banco": 7}}]:
		gs.reset_progress()
		gs.deserialize(junk)
		if gs.watts < 0.0 or gs.pieces["conos"] > 16.0: print("SAVE junk FAIL ", junk); bad += 1
	gs.reset_progress(); gs.gain_watts(2000.0)
	if gs.unlock_station("linea") or not gs.unlock_station("escucha"): print("SAVE puestos FAIL"); bad += 1
	var f := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE); f.store_string("{truncado"); f.close()
	gs.load_game()
	print("SAVE_DONE bad=%d" % bad)
	quit(bad)
