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
var _highlight_mesh: MeshInstance3D = null
var _highlight_saved: Dictionary = {}
var _highlight_label: Label3D

func _ready() -> void:
	player.look_target_changed.connect(_on_look_target_changed)
	player.interacted.connect(_on_interacted)
	sfx = Sfx.new()
	add_child(sfx)
	_highlight_label = Label3D.new()
	_highlight_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_highlight_label.font_size = 30
	_highlight_label.outline_size = 14
	_highlight_label.no_depth_test = true
	_highlight_label.visible = false
	add_child(_highlight_label)
	GameState.upgrade_bought.connect(func(_i): sfx.play("buy"))
	GameState.tool_equipped.connect(func(id): player.hold_tool(id, world_builder))
	GameState.series_auto_stopped.connect(func(_i): ui.toast("La línea paró: faltan piezas o W para seguir la serie", true))
	GameState.reform_bought.connect(func(_id): sfx.play("reform"))
	GameState.model_built.connect(func(_m): sfx.play("build"))
	GameState.piece_crafted.connect(func(_id): sfx.play("craft"))
	GameState.upgrade_bought.connect(func(_i): GameState.guide_advance(3))
	GameState.achievement_unlocked.connect(func(id): ui.toast("Logro: " + GameState.achievement_name(id)))
	GameState.model_built.connect(func(_m): GameState.guide_advance(5))
	GameState.job_finished.connect(_on_job_finished)
	GameState.salvage_arrived.connect(func(_n):
		sfx.play_at("arrival", WorldData.SALVAGE_POS)
		world_builder._van_arrival_fx()
	)


## Lo que deja un trabajo al terminar se cuenta aquí, no en GameState: el
## estado no sabe de avisos.
func _on_job_finished(_station: String, job: Dictionary) -> void:
	if String(job.get("kind", "")) == "measure":
		sfx.play_at("craft", WorldData.STATION_WORLD_POS["escucha"])
		_spark_at(WorldData.STATION_WORLD_POS["escucha"], Color8(0x3e, 0xc1, 0xff))
		ui.toast("Medición completa")
		return
	if String(job.get("kind", "")) == "series":
		sfx.play_at("build", WorldData.STATION_WORLD_POS["linea"])
		_spark_at(WorldData.STATION_WORLD_POS["linea"], Color8(0x4a, 0xde, 0x80))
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
	_spark_at(WorldData.SALVAGE_POS, Color8(0x9a, 0x8a, 0x6a))
	ui.toast("Del desguace: " + ", ".join(parts))


## Resalte al apuntar (PENDIENTE.md A.1): antes, mirar un objeto solo
## cambiaba el texto de abajo. Ahora también sube una etiqueta flotante
## sobre él, y si el objeto expone "visual" (dinamo, mesa de diseño,
## reformas, ranuras de mejora) se le suma un brillo propio — el resto de
## interactuables no lo expone (su malla vive fuera del Area3D) y se queda
## solo con la etiqueta, que no depende de esa estructura.
func _on_look_target_changed(node: Node3D) -> void:
	_clear_highlight()
	if node and node is Interactable and (node as Interactable).label != "":
		var it: Interactable = node
		ui.show_look_prompt(it.label)
		_highlight_label.text = it.label
		_highlight_label.global_position = node.global_position + Vector3(0, 0.4, 0)
		_highlight_label.visible = true
		var vis: Node3D = it.visual
		if vis is MeshInstance3D and (vis as MeshInstance3D).material_override is StandardMaterial3D:
			_highlight_mesh = vis
			var mat: StandardMaterial3D = _highlight_mesh.material_override
			_highlight_saved = {"enabled": mat.emission_enabled, "color": mat.emission, "energy": mat.emission_energy_multiplier}
			mat.emission_enabled = true
			mat.emission = _highlight_saved["color"] if _highlight_saved["enabled"] else Color(1, 1, 1)
			mat.emission_energy_multiplier = float(_highlight_saved["energy"]) + 0.5
	else:
		ui.hide_look_prompt()
		_highlight_label.visible = false


## Confirmación visual (PENDIENTE.md A.2): antes, girar la dinamo, desguazar
## o terminar un trabajo solo sonaban y avisaban en texto. Una chispa corta
## (sin luz, GPUParticles3D de usar y tirar) en el punto donde pasó.
func _spark_at(pos: Vector3, color: Color) -> void:
	var p := GPUParticles3D.new()
	add_child(p)
	p.global_position = pos
	p.amount = 14
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = true
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 60.0
	mat.initial_velocity_min = 0.7
	mat.initial_velocity_max = 1.5
	mat.gravity = Vector3(0, -2.2, 0)
	mat.scale_min = 0.04
	mat.scale_max = 0.08
	mat.color = color
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.albedo_color = color
	qmat.emission_enabled = true
	qmat.emission = color
	qmat.emission_energy_multiplier = 2.0
	quad.material = qmat
	p.draw_pass_1 = quad
	var t := get_tree().create_timer(p.lifetime + 0.1)
	t.timeout.connect(func(): p.queue_free())


func _clear_highlight() -> void:
	if _highlight_mesh and is_instance_valid(_highlight_mesh) and _highlight_mesh.material_override is StandardMaterial3D:
		var mat: StandardMaterial3D = _highlight_mesh.material_override
		mat.emission_enabled = bool(_highlight_saved.get("enabled", false))
		mat.emission = _highlight_saved.get("color", Color.BLACK)
		mat.emission_energy_multiplier = float(_highlight_saved.get("energy", 0.0))
	_highlight_mesh = null
	_highlight_saved = {}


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
			_spark_at(it.global_position, Color8(0xff, 0xcf, 0x3b))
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
			if not _unlock_or_toast("escucha"):
				return
			if GameState.models.is_empty():
				ui.toast("Aún no has fabricado ningún modelo", true)
			else:
				GameState.guide_advance(7)
				ui.open_sheet("editor", "models")
		"aparato_hallado":
			if not _unlock_or_toast("aparatos"):
				return
			player.grasp_appliance(it.get_parent(), it.appliance_id)
			ui.open_sheet("aparato", it.appliance_id)
		"linea_station":
			if not _unlock_or_toast("linea"):
				return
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
				_spark_at(it.global_position, Color8(0x9a, 0x8a, 0x6a))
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
				_spark_at(it.global_position, Color8(0x3e, 0xc1, 0xff))
				it.pulse()
			else:
				sfx.play("error")
				ui.toast("Faltan W para: " + reform_name, true)
		"glovebox":
			sfx.play_at("click", it.global_position)
			ui.toast(GameState.next_glovebox_note(), false, 6.0)
			it.pulse()


## Abre un puesto de pago al usarlo por primera vez. false si faltan W.
func _unlock_or_toast(id: String) -> bool:
	if GameState.station_unlocked(id):
		return true
	var def: Dictionary = GameState.STATION_UNLOCKS[id]
	if GameState.unlock_station(id):
		sfx.play("buy")
		ui.toast("Abierto: %s (−%s W)" % [def["name"], ui.fmt(def["cost"])])
		return true
	sfx.play("error")
	ui.toast("%s: faltan W (cuesta %s)" % [def["name"], ui.fmt(def["cost"])], true)
	return false
