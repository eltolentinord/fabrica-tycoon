extends Control
## Joystick virtual táctil para dispositivos móviles (720x1280 vertical).
## Se activa al tocar en la mitad inferior de la pantalla y emite dirección normalizada.

signal direction_changed(direction: Vector2)

@export var max_radius: float = 85.0
@export var deadzone: float = 0.12

var _touch_index: int = -1
var _base_pos: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _default_pos: Vector2 = Vector2(150.0, 1080.0)
var _direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_default_pos()
	resized.connect(_update_default_pos)


func _update_default_pos() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	max_radius = clampf(vp_size.x * 0.115, 62.0, 84.0)
	_default_pos = Vector2(clampf(vp_size.x * 0.19, 86.0, 142.0), vp_size.y - clampf(vp_size.y * 0.13, 120.0, 182.0))
	if _touch_index == -1:
		_base_pos = _default_pos
		_knob_pos = _default_pos
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event
		if touch_event.pressed:
			if _touch_index == -1 and _is_in_touch_zone(touch_event.position):
				_touch_index = touch_event.index
				_base_pos = touch_event.position
				_knob_pos = touch_event.position
				_update_direction()
				queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed and event.index == _touch_index:
		_reset_joystick()
	elif event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event
		if drag_event.index == _touch_index:
			var offset: Vector2 = drag_event.position - _base_pos
			if offset.length() > max_radius:
				offset = offset.normalized() * max_radius
			_knob_pos = _base_pos + offset
			_update_direction()
			queue_redraw()


func _is_in_touch_zone(pos: Vector2) -> bool:
	var vp_size: Vector2 = get_viewport_rect().size
	return pos.y >= vp_size.y * 0.52 and pos.x <= vp_size.x*0.54


func _update_direction() -> void:
	var offset: Vector2 = _knob_pos - _base_pos
	var raw_len: float = offset.length() / max_radius
	if raw_len < deadzone:
		_direction = Vector2.ZERO
	else:
		var scaled: float = (raw_len - deadzone) / (1.0 - deadzone)
		_direction = offset.normalized() * clampf(scaled, 0.0, 1.0)
	direction_changed.emit(_direction)


func _reset_joystick() -> void:
	_touch_index = -1
	_base_pos = _default_pos
	_knob_pos = _default_pos
	_direction = Vector2.ZERO
	direction_changed.emit(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	var base_alpha: float = 0.34 if _touch_index != -1 else 0.18
	var knob_alpha: float = 0.90 if _touch_index != -1 else 0.62
	draw_circle(_base_pos, max_radius, Color(0.306, 0.173, 0.133, base_alpha))
	draw_arc(_base_pos, max_radius, 0.0, TAU, 48, Color(1.0, 0.973, 0.925, base_alpha + 0.24), 4.0)
	draw_circle(_knob_pos, 35.0, Color(0.306, 0.173, 0.133, knob_alpha * 0.45))
	draw_circle(_knob_pos + Vector2(0.0, -2.0), 31.0, Color(1.0, 0.96, 0.88, knob_alpha))

