extends Node3D
const Interactable = preload("res://scripts/interactable.gd")
const Sfx = preload("res://scripts/sfx.gd")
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
	GameState.upgrade_bought.connect(func(_i): GameState.guide_advance(1))
	GameState.achievement_unlocked.connect(func(id): ui.toast("Logro: " + GameState.achievement_name(id)))
	GameState.model_built.connect(func(_m): GameState.guide_advance(2))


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
			sfx.play("crank")
			GameState.guide_advance(0)
			GameState.gain_watts(GameState.click_gain())
			ui.toast("+" + ui.fmt(GameState.click_gain()) + " W")
			it.pulse()
			world_builder.spin_crank()
		"upgrade":
			ui.open_sheet("upgrades")
		"editor_station":
			ui.open_sheet("editor")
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
