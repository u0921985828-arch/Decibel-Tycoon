extends Node
## InputState — puerto del manejo táctil/ratón del prototipo web:
## zona izquierda de la pantalla = joystick de movimiento,
## zona derecha = mirar (arrastrar) y tocar para interactuar.
## Emite señales que Player.gd y la UI del joystick consumen.

signal look_delta(delta: Vector2)
signal tapped(screen_pos: Vector2)
signal joystick_changed(vec: Vector2)
signal sprint_toggled(sprinting: bool)

const SPLIT_X_FRAC := 0.40
const JOY_MAX := 42.0
const YAW_SENS := 0.0032
const PITCH_SENS := 0.0032

var joystick_vector: Vector2 = Vector2.ZERO
var joystick_active: bool = false
var sprinting: bool = false

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2.ZERO

var _look_touch_id: int = -2 # -2 = none, -1 = mouse
var _look_last: Vector2 = Vector2.ZERO
var _look_moved: float = 0.0

var _joy_tap_count: int = 0
var _joy_tap_timer: float = 0.0


func _process(delta: float) -> void:
	if _joy_tap_timer > 0.0:
		_joy_tap_timer -= delta
		if _joy_tap_timer <= 0.0:
			_joy_tap_count = 0


func _unhandled_input(event: InputEvent) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var split_x := vp_size.x * SPLIT_X_FRAC

	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if pos.x <= split_x and not joystick_active:
				joystick_active = true
				_joy_touch_id = event.index
				_joy_center = pos
				_update_joystick(pos)
				_register_joy_tap()
			elif pos.x > split_x and _look_touch_id == -2:
				_look_touch_id = event.index
				_start_look(pos)
		else:
			if event.index == _joy_touch_id:
				_reset_joystick()
			elif event.index == _look_touch_id:
				_end_look(pos)
				_look_touch_id = -2

	elif event is InputEventScreenDrag:
		if event.index == _joy_touch_id:
			_update_joystick(event.position)
		elif event.index == _look_touch_id:
			_move_look(event.position)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_look_touch_id = -1
				_start_look(event.position)
			elif _look_touch_id == -1:
				_end_look(event.position)
				_look_touch_id = -2

	elif event is InputEventMouseMotion:
		if _look_touch_id == -1:
			_move_look(event.position)


func _update_joystick(pos: Vector2) -> void:
	var d: Vector2 = pos - _joy_center
	var dist: float = min(JOY_MAX, d.length())
	var ang: float = d.angle()
	joystick_vector = Vector2(cos(ang), sin(ang)) * dist
	joystick_changed.emit(joystick_vector)


func _reset_joystick() -> void:
	joystick_active = false
	_joy_touch_id = -1
	joystick_vector = Vector2.ZERO
	joystick_changed.emit(joystick_vector)


func _register_joy_tap() -> void:
	_joy_tap_count += 1
	_joy_tap_timer = 0.32
	if _joy_tap_count >= 2:
		sprinting = not sprinting
		_joy_tap_count = 0
		sprint_toggled.emit(sprinting)


func _start_look(pos: Vector2) -> void:
	_look_last = pos
	_look_moved = 0.0


func _move_look(pos: Vector2) -> void:
	var d: Vector2 = pos - _look_last
	_look_moved += abs(d.x) + abs(d.y)
	look_delta.emit(Vector2(d.x * YAW_SENS, d.y * PITCH_SENS))
	_look_last = pos


func _end_look(pos: Vector2) -> void:
	if _look_moved < 8.0:
		tapped.emit(pos)


func joystick_fraction() -> Vector2:
	return joystick_vector / JOY_MAX


func is_sprint_key_down() -> bool:
	return Input.is_key_pressed(KEY_SHIFT)
