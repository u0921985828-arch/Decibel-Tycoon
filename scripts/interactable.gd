extends Area3D
## Interactable — puerto de "obj.userData = {type, label, ...}" del
## prototipo web. Cada objeto tocable del taller (dinamo, pieza de
## mejora, mesa de diseño, marcador de teletransporte) lleva uno de
## estos con su "type" y los datos que necesite ese tipo.
class_name Interactable

@export var interact_type: String = "" # click_station | upgrade | editor_station | waypoint
@export var label: String = ""
@export var upgrade_idx: int = -1
@export var waypoint_key: String = ""
@export var reform_id: String = ""
@export var station_id: String = ""
@export var appliance_id: String = ""

## Nodo visual cuya escala se anima (pulso al tocar / idle bob). Si se
## deja vacío, se anima este mismo nodo.
@export var visual: Node3D

var _idle_t: float = randf() * TAU


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0


## El nodo que de verdad se anima: "visual" si se asignó (tras crear el
## Area3D puede tardar un frame en llegar), o este mismo Area3D en su
## defecto. Resuelto en cada uso, nunca cacheado en _ready(), porque
## world_builder.gd a veces asigna "visual" después de add_child().
func _visual_target() -> Node3D:
	return visual if visual != null else self


func _process(delta: float) -> void:
	_idle_t += delta * 2.2
	var target := _visual_target()
	if interact_type == "waypoint":
		var mesh := target as MeshInstance3D
		if mesh and mesh.material_override is StandardMaterial3D:
			var mat: StandardMaterial3D = mesh.material_override
			mat.albedo_color.a = 0.55 + sin(_idle_t) * 0.25
		return
	var sc: float = 1.0 + sin(_idle_t) * 0.045
	target.scale = Vector3.ONE * sc


func pulse() -> void:
	var target := _visual_target()
	target.scale = Vector3.ONE * 1.35
	var t := get_tree().create_timer(0.12)
	t.timeout.connect(func(): target.scale = Vector3.ONE)
