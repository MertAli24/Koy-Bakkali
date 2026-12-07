class_name BakeryCustomerAgent
extends Node2D

signal left_bakery

enum State {
	ENTERING,
	WAITING_FOR_BREAD,
	REJECTING,
	EXITING,
	FINISHED
}

var customer_def: Dictionary
var route_index: int = -1
var state: int = State.ENTERING

var _sprite: Sprite2D
var _route: PackedVector2Array
var _waypoint_index: int = 1
var _walk_phase: float = 0.0
var _bubble_text: String = ""
var _has_bread_reserved: bool = false
var _departure_timer: float = 0.0
var _sad_exit: bool = false

func setup(definition: Dictionary, assigned_route: int, route: PackedVector2Array, has_bread: bool) -> bool:
	if definition.is_empty() or route.size() < 2:
		push_error("Bakery customer requires a definition and a route with at least two points.")
		return false

	var sprite_path: String = str(definition.get("sprite", ""))
	var customer_texture: Texture2D = ResourceLoader.load(sprite_path) as Texture2D
	if customer_texture == null:
		push_error("Could not load bakery customer sprite: %s" % sprite_path)
		return false

	customer_def = definition
	route_index = assigned_route
	_route = route.duplicate()
	_has_bread_reserved = has_bread
	position = _route[0]

	_sprite = Sprite2D.new()
	_sprite.texture = customer_texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = true
	_sprite.position = Vector2(0, -26)
	_sprite.scale = Vector2(2.0, 2.0)
	add_child(_sprite)
	return true

func advance(delta: float) -> void:
	match state:
		State.ENTERING, State.EXITING:
			_advance_along_route(delta)
		State.WAITING_FOR_BREAD:
			_walk_phase += delta
			_sprite.position.y = -24.0 + sin(_walk_phase * 2.0) * 0.6
		State.REJECTING:
			_departure_timer -= delta
			if _departure_timer <= 0.0:
				_begin_exit("YOK", true)

func is_waiting() -> bool:
	return state == State.WAITING_FOR_BREAD

func has_bread_reserved() -> bool:
	return _has_bread_reserved

func serve_bread() -> bool:
	if state != State.WAITING_FOR_BREAD or not _has_bread_reserved:
		return false
	_has_bread_reserved = false
	_begin_exit("SAĞ OL", false)
	return true

func _advance_along_route(delta: float) -> void:
	if _waypoint_index >= _route.size():
		_finish_route()
		return

	var destination: Vector2 = _route[_waypoint_index]
	var previous_position: Vector2 = position
	position = position.move_toward(destination, 98.0 * delta)
	_walk_phase += delta * 10.0
	_sprite.position.y = -26.0 + absf(sin(_walk_phase)) * 1.5
	if not is_equal_approx(previous_position.x, position.x):
		_sprite.flip_h = position.x < previous_position.x

	if position.distance_to(destination) <= 0.5:
		position = destination
		_waypoint_index += 1
		if _waypoint_index >= _route.size():
			_finish_route()

func _arrive_at_counter() -> void:
	_sprite.position.y = -24.0
	_sprite.scale = Vector2(2.0, 1.8)
	if _has_bread_reserved:
		state = State.WAITING_FOR_BREAD
		_bubble_text = "EKMEK"
	else:
		state = State.REJECTING
		_bubble_text = "EKMEK YOK"
		_sad_exit = true
		_departure_timer = 0.9
		_sprite.modulate = Color("#d2b7a0")
	queue_redraw()

func _begin_exit(message: String, is_sad: bool) -> void:
	state = State.EXITING
	_bubble_text = message
	_sad_exit = is_sad
	var reversed_route := PackedVector2Array()
	for index in range(_route.size() - 1, -1, -1):
		reversed_route.append(_route[index])
	_route = reversed_route
	_waypoint_index = 1
	_sprite.scale = Vector2(2.0, 2.0)
	queue_redraw()

func _finish_route() -> void:
	if state == State.ENTERING:
		_arrive_at_counter()
	elif state == State.EXITING:
		state = State.FINISHED
		left_bakery.emit()

func _draw() -> void:
	draw_rect(Rect2(-13, 1, 26, 4), Color("#30241b", 0.42))
	if state not in [State.WAITING_FOR_BREAD, State.REJECTING, State.EXITING]:
		return

	var font: Font = ThemeDB.fallback_font
	var font_size: int = 10
	var text_size: Vector2 = font.get_string_size(_bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var bubble_size := Vector2(maxf(44.0, text_size.x + 14.0), 22.0)
	var bubble_rect := Rect2(-bubble_size.x * 0.5, -70.0, bubble_size.x, bubble_size.y)
	draw_rect(bubble_rect.grow(2.0), Color("#5c3822"))
	draw_rect(bubble_rect, Color("#fff8e6"))
	draw_rect(Rect2(-2, -48, 4, 4), Color("#fff8e6"))
	draw_string(
		font,
		Vector2(-text_size.x * 0.5, -54.0),
		_bubble_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		bubble_size.x - 8.0,
		font_size,
		Color("#8d4433") if _sad_exit else Color("#472e1c")
	)
