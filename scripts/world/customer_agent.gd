class_name CustomerAgent
extends RefCounted

enum State {
	ENTERING,
	WALKING_TO_SHELF,
	BROWSING,
	WALKING_TO_COUNTER,
	PAYING,
	EXITING
}

const DOOR_X: float = 594.0
const COUNTER_X: float = 500.0
const FLOOR_Y: float = 378.0
const QUEUE_SPACING: float = 32.0

var customer_def: Dictionary
var product_def: Dictionary
var texture: Texture2D
var product_icon: Texture2D

var x: float = DOOR_X + 26.0
var y: float = FLOOR_Y
var state: int = State.ENTERING
var target_x: float = DOOR_X
var shelf_offset: float = 0.0
var queue_index: int = 0
var state_timer: float = 0.0
var walk_phase: float = 0.0
var facing_left: bool = true
var got_item: bool = false
var bubble_text: String = ""
var bubble_is_error: bool = false
var finished: bool = false

func setup(c_def: Dictionary, p_def: Dictionary, station_x: float, x_jitter: float = 0.0) -> void:
	customer_def = c_def
	product_def = p_def
	shelf_offset = x_jitter
	target_x = station_x + shelf_offset
	x = DOOR_X + 28.0
	y = FLOOR_Y
	state = State.ENTERING

	var c_path: String = str(c_def.get("sprite", ""))
	if ResourceLoader.exists(c_path):
		texture = load(c_path)
	var p_path: String = str(p_def.get("icon", ""))
	if ResourceLoader.exists(p_path):
		product_icon = load(p_path)

func is_in_counter_line() -> bool:
	return state == State.WALKING_TO_COUNTER or state == State.PAYING

func update(delta: float, economy: EconomyManager) -> void:
	if finished:
		return

	var speed: float = float(customer_def.get("speed", 75.0))

	match state:
		State.ENTERING:
			if _move_toward(DOOR_X - 18.0, speed, delta):
				state = State.WALKING_TO_SHELF
				bubble_text = str(product_def["name"])

		State.WALKING_TO_SHELF:
			if _move_toward(target_x, speed, delta):
				state = State.BROWSING
				state_timer = 0.60

		State.BROWSING:
			walk_phase = 0.0
			state_timer -= delta
			if state_timer <= 0.0:
				var pid: String = str(product_def["id"])
				if economy.try_fulfill_shelf_pickup(pid):
					got_item = true
					bubble_is_error = false
					state = State.WALKING_TO_COUNTER
				else:
					got_item = false
					bubble_is_error = true
					bubble_text = "Bitti!"
					state = State.EXITING

		State.WALKING_TO_COUNTER:
			var slot_x: float = COUNTER_X - float(queue_index) * QUEUE_SPACING
			if _move_toward(slot_x, speed, delta):
				if queue_index == 0:
					state = State.PAYING
					state_timer = economy.get_cashier_pay_duration()
				else:
					walk_phase = 0.0
					facing_left = false

		State.PAYING:
			walk_phase = 0.0
			facing_left = false
			state_timer -= delta
			if state_timer <= 0.0:
				economy.complete_counter_payment(str(product_def["id"]), customer_def)
				bubble_text = ""
				state = State.EXITING

		State.EXITING:
			if _move_toward(DOOR_X + 36.0, speed * 1.08, delta):
				finished = true

func _move_toward(dest_x: float, speed: float, delta: float) -> bool:
	var diff: float = dest_x - x
	if absf(diff) <= 2.5:
		x = dest_x
		walk_phase = 0.0
		return true
	facing_left = diff < 0.0
	x += signf(diff) * speed * delta
	walk_phase += delta * 11.5
	return false
