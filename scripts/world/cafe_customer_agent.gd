class_name CafeCustomerAgent
extends Node2D

signal reached_seat
signal left_cafe

enum State {
	ENTERING,
	WAITING_FOR_TEA,
	DRINKING,
	EXITING,
	FINISHED
}

const TURKISH_TEA_GLASS: Texture2D = preload("res://assets/sprites/products/turkish_tea_glass.png")
const SIP_DURATION: float = 2.8

var customer_def: Dictionary
var seat_index: int = -1
var order_text: String = "ÇAY"
var state: int = State.ENTERING

var _sprite: Sprite2D
var _tea_glass: Sprite2D
var _route: PackedVector2Array
var _waypoint_index: int = 1
var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _sip_time: float = 0.0
var _facing_left: bool = true

func setup(definition: Dictionary, assigned_seat: int, route: PackedVector2Array) -> bool:
	if definition.is_empty() or route.size() < 2:
		push_error("Cafe customer requires a definition and a route with at least two points.")
		return false

	var sprite_path: String = str(definition.get("sprite", ""))
	var customer_texture: Texture2D = ResourceLoader.load(sprite_path) as Texture2D
	if customer_texture == null:
		push_error("Could not load café customer sprite: %s" % sprite_path)
		return false

	customer_def = definition
	seat_index = assigned_seat
	order_text = str(definition.get("order", "ÇAY"))
	_route = route.duplicate()
	position = _route[0]
	_waypoint_index = 1
	state = State.ENTERING

	_sprite = Sprite2D.new()
	_sprite.texture = customer_texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = true
	_sprite.position = Vector2(0, -25)
	_sprite.scale = Vector2(2.0, 2.0)
	add_child(_sprite)

	_tea_glass = Sprite2D.new()
	_tea_glass.texture = TURKISH_TEA_GLASS
	_tea_glass.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tea_glass.visible = false
	add_child(_tea_glass)
	return true

func advance(delta: float) -> void:
	match state:
		State.ENTERING, State.EXITING:
			_advance_along_route(delta)
		State.WAITING_FOR_TEA:
			_idle_phase += delta
			_sprite.position.y = -21.0 + sin(_idle_phase * 2.0) * 0.6
		State.DRINKING:
			_advance_drink(delta)

func is_waiting() -> bool:
	return state == State.WAITING_FOR_TEA

func serve_tea() -> bool:
	if state != State.WAITING_FOR_TEA:
		return false
	state = State.DRINKING
	order_text = "ÇAY İÇİYOR"
	_sip_time = 0.0
	_tea_glass.visible = true
	_tea_glass.position = Vector2(-12.0 if _sprite.flip_h else 12.0, _sprite.position.y + 2.0)
	queue_redraw()
	return true

func _advance_along_route(delta: float) -> void:
	if _waypoint_index >= _route.size():
		_finish_route()
		return

	var destination: Vector2 = _route[_waypoint_index]
	var previous_position: Vector2 = position
	position = position.move_toward(destination, 92.0 * delta)
	_walk_phase += delta * 10.0
	_sprite.position.y = -25.0 + absf(sin(_walk_phase)) * 1.5
	if not is_equal_approx(previous_position.x, position.x):
		_facing_left = position.x < previous_position.x
		_sprite.flip_h = _facing_left

	if position.distance_to(destination) <= 0.5:
		position = destination
		_waypoint_index += 1
		if _waypoint_index >= _route.size():
			_finish_route()

func _arrive_at_seat() -> void:
	state = State.WAITING_FOR_TEA
	order_text = str(customer_def.get("order", "ÇAY"))
	_sprite.position.y = -21.0
	_sprite.scale = Vector2(2.0, 1.65)
	_sprite.flip_h = seat_index % 2 == 1
	queue_redraw()
	reached_seat.emit()

func _advance_drink(delta: float) -> void:
	_sip_time += delta
	var lift: float = maxf(0.0, sin(_sip_time * 7.0))
	_sprite.position.y = -21.0 - lift * 4.0
	_tea_glass.position = Vector2(-12.0 if _sprite.flip_h else 12.0, _sprite.position.y + 2.0)
	if _sip_time >= SIP_DURATION:
		_begin_exit()

func _begin_exit() -> void:
	state = State.EXITING
	order_text = "TEŞEKKÜRLER"
	var reversed_route := PackedVector2Array()
	for index in range(_route.size() - 1, -1, -1):
		reversed_route.append(_route[index])
	_route = reversed_route
	_waypoint_index = 1
	_sprite.scale = Vector2(2.0, 2.0)
	_tea_glass.visible = false
	queue_redraw()

func _finish_route() -> void:
	if state == State.ENTERING:
		_arrive_at_seat()
	elif state == State.EXITING:
		state = State.FINISHED
		left_cafe.emit()

func _draw() -> void:
	draw_rect(Rect2(-12, 1, 24, 3), Color("#30241b", 0.42))
	if state not in [State.WAITING_FOR_TEA, State.DRINKING, State.EXITING]:
		return

	var font: Font = ThemeDB.fallback_font
	var font_size: int = 11
	var text_size: Vector2 = font.get_string_size(order_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var bubble_size := Vector2(maxf(42.0, text_size.x + 14.0), 22.0)
	var bubble_rect := Rect2(-bubble_size.x * 0.5, -66.0, bubble_size.x, bubble_size.y)

	draw_rect(bubble_rect.grow(2.0), Color("#5c3822"))
	draw_rect(bubble_rect, Color("#fff8e6"))
	draw_rect(Rect2(-2, -44, 4, 4), Color("#fff8e6"))
	draw_string(
		font,
		Vector2(-text_size.x * 0.5, -50.0),
		order_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		bubble_size.x - 8.0,
		font_size,
		Color("#472e1c")
	)
