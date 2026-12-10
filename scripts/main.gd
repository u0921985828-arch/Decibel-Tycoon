extends Node3D
const Interactable = preload("res://scripts/interactable.gd")
const Sfx = preload("res://scripts/sfx.gd")
const WorldData = preload("res://scripts/world_data.gd")
## Main — puerto del cierre del IIFE principal del prototipo web: conecta
## Player (mira/toques/movimiento), WorldBuilder (geometría + estaciones)
## y UI (HUD + sheets), y traduce "userData.type" en acciones de juego,
## igual que hacía handleTap() en el original.

@onready var player: CharacterBody3D = $Player
@onready var world_builder: Node3D = $WorldBuilder
@onready var ui: CanvasLayer = $UI


var sfx: Node

func _ready() -> void:
	player.look_target_changed.connect(_on_look_target_changed)
	player.interacted.connect(_on_interacted)
	sfx = Sfx.new()
	add_child(sfx)
	GameState.upgrade_bought.connect(func(_i): sfx.play("buy"))
	GameState.reform_bought.connect(func(_id): sfx.play("reform"))
	GameState.model_built.connect(func(_m): sfx.play("build"))
	GameState.piece_crafted.connect(func(_id): sfx.play("craft"))
	GameState.upgrade_bought.connect(func(_i): GameState.guide_advance(3))
	GameState.achievement_unlocked.connect(func(id): ui.toast("Logro: " + GameState.achievement_name(id)))
	GameState.model_built.connect(func(_m): GameState.guide_advance(5))
	GameState.job_finished.connect(_on_job_finished)


## Lo que deja un trabajo al terminar se cuenta aquí, no en GameState: el
## estado no sabe de avisos.
func _on_job_finished(_station: String, job: Dictionary) -> void:
	if String(job.get("kind", "")) == "measure":
		sfx.play_at("craft", WorldData.STATION_WORLD_POS["escucha"])
		ui.toast("Medición completa")
		return
	if String(job.get("kind", "")) == "series":
		sfx.play_at("build", WorldData.STATION_WORLD_POS["linea"])
		ui.toast("Línea de montaje: unidad lista")
		return
	if String(job.get("kind", "")) != "salvage":
		return
	var got: Dictionary = job.get("data", {}).get("got", {})
	if got.is_empty():
		ui.toast("Lote desmontado, pero no cabía nada más", true)
		return
	var parts: Array = []
	for k in GameState.PIECE_ORDER:
		if got.has(k):
			parts.append("%d %s" % [int(got[k]), String(GameState.PIECE_TYPES[k]["name"]).to_lower()])
	sfx.play_at("craft", WorldData.SALVAGE_POS)
	ui.toast("Del desguace: " + ", ".join(parts))


func _on_look_target_changed(node: Node3D) -> void:
	if node and node is Interactable and (node as Interactable).label != "":
		ui.show_look_prompt((node as Interactable).label)
	else:
		ui.hide_look_prompt()


func _on_interacted(node: Node3D) -> void:
	if not (node is Interactable):
		return
	var it: Interactable = node
	match it.interact_type:
		"waypoint":
			player.teleport_to(it.waypoint_key)
			ui.hide_walk_hint()
		"click_station":
			sfx.play_at("crank", it.global_position)
			# el primer clic cumple a la vez "acércate" (paso 0) y "pulsa E"
			# (paso 1): sin este guide_advance(0) el tutorial se quedaba
			# parado en el paso 0 para siempre, porque nada mas hacia esa
			# primera transicion
			GameState.guide_advance(0)
			GameState.guide_advance(1)
			GameState.gain_watts(GameState.click_gain())
			ui.toast("+" + ui.fmt(GameState.click_gain()) + " W")
			it.pulse()
			world_builder.spin_crank()
		"upgrade":
			ui.open_sheet("upgrades")
		"projects":
			ui.open_sheet("proyectos")
		"tools":
			GameState.guide_advance(6)
			ui.open_sheet("tools", it.station_id)
		"escucha_station":
			if GameState.models.is_empty():
				ui.toast("Aún no has fabricado ningún modelo", true)
			else:
				GameState.guide_advance(7)
				ui.open_sheet("editor", "models")
		"aparato_hallado":
			ui.open_sheet("aparato", it.appliance_id)
		"linea_station":
			if GameState.models.is_empty():
				ui.toast("Diseña un modelo en la mesa primero", true)
			else:
				GameState.guide_advance(8)
				ui.open_sheet("editor", "models")
		"editor_station":
			GameState.guide_advance(4)
			ui.open_sheet("editor")
		"salvage":
			if GameState.start_salvage():
				sfx.play_at("craft", it.global_position)
				ui.toast("Desmontando: " + str(GameState.current_lot()["name"]))
				it.pulse()
			elif GameState.station_busy("desguace"):
				ui.toast("El desguace ya está desmontando", true)
			else:
				sfx.play("error")
				ui.toast("No hay ningún lote todavía", true)
		"reform":
			var reform_name := ""
			for r in GameState.REFORMS_DEF:
				if r["id"] == it.reform_id:
					reform_name = r["name"]
			if GameState.buy_reform(it.reform_id):
				ui.toast("Reformado: " + reform_name)
				it.pulse()
			else:
				sfx.play("error")
				ui.toast("Faltan W para: " + reform_name, true)
