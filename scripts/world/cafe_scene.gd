class_name CafeScene
extends Control

signal return_to_village
signal stage_upgrade_requested

const CAFE_BACKGROUND: Texture2D = preload("res://assets/sprites/business/cafe_interior.png")
const CAFE_STAGE_BACKGROUNDS: Array[Texture2D] = [
	CAFE_BACKGROUND,
	preload("res://assets/sprites/business/cafe_interior_stage_02.png"),
	preload("res://assets/sprites/business/cafe_interior_stage_03.png")
]
const TURKISH_TEA_GLASS: Texture2D = preload("res://assets/sprites/products/turkish_tea_glass.png")
const CAFE_DESIGN_SIZE := Vector2(720.0, 1280.0)
const CAFE_SEAT_ROUTES: Array[PackedVector2Array] = [
	PackedVector2Array([
		Vector2(636, 590),
		Vector2(636, 690),
		Vector2(565, 755),
		Vector2(475, 815),
		Vector2(370, 865),
		Vector2(255, 915),
		Vector2(142, 946)
	]),
	PackedVector2Array([
		Vector2(636, 590),
		Vector2(636, 690),
		Vector2(632, 780),
		Vector2(615, 850),
		Vector2(586, 920)
	]),
	PackedVector2Array([
		Vector2(636, 590),
		Vector2(625, 690),
		Vector2(580, 770),
		Vector2(520, 850),
		Vector2(465, 925),
		Vector2(415, 990),
		Vector2(360, 1054)
	]),
	PackedVector2Array([
		Vector2(636, 590),
		Vector2(625, 690),
		Vector2(580, 770),
		Vector2(520, 850),
		Vector2(460, 910),
		Vector2(380, 970),
		Vector2(285, 1038)
	]),
	PackedVector2Array([
		Vector2(636, 590),
		Vector2(625, 690),
		Vector2(580, 770),
		Vector2(520, 850),
		Vector2(480, 930),
		Vector2(465, 1010),
		Vector2(455, 1085)
	])
]

@export_range(3.0, 45.0, 0.5) var customer_arrival_interval: float = 12.0
@export_range(1, 5, 1) var customer_capacity: int = 3

var _wallet_label: Label
var _stage_label: Label
var _customer_status_label: Label
var _background: TextureRect
var _background_transition: TextureRect
var _background_transition_tween: Tween
var _customer_layer: Node2D
var _customer_input_layer: Control
var _customers: Array[CafeCustomerAgent] = []
var _customer_hit_targets: Dictionary = {}
var _arrival_timer: float = 0.0
var _prepared_teas: int = 0
var _tea_button: Button
var _stage_upgrade_button: Button
var _current_stage: int = 1
var _stage_info_initialized: bool = false
var _stage_feedback_time_left: float = 0.0
var _stage_feedback_text: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()
	customer_capacity = clampi(customer_capacity, 1, CAFE_SEAT_ROUTES.size())
	_arrival_timer = _rng.randf_range(1.5, 3.5)

	_background = TextureRect.new()
	_background.texture = CAFE_BACKGROUND
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_SCALE
	_background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	move_child(_background, 0)

	_customer_layer = Node2D.new()
	_customer_layer.name = "CustomerLayer"
	_customer_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_customer_layer)

	_customer_input_layer = Control.new()
	_customer_input_layer.name = "CustomerInputLayer"
	_customer_input_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_customer_input_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_customer_input_layer)

	resized.connect(_layout_customer_layer)
	call_deferred("_layout_customer_layer")

	var header := PanelContainer.new()
	header.anchor_left = 0.05
	header.anchor_right = 0.95
	header.anchor_top = 0.035
	header.anchor_bottom = 0.17
	header.add_theme_stylebox_override("panel", _panel_style(Color("#493323", 0.94), Color("#d0a45f")))
	add_child(header)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 8)
	header.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 3)
	row.add_child(titles)

	var heading := _make_label("KÖY KAHVESİ", 20, Color("#fff1c8"), true)
	titles.add_child(heading)
	var subtitle := _make_label("ÇAY TAZE, SOHBET DEMLİ.", 11, Color("#e7c995"))
	titles.add_child(subtitle)
	_stage_label = _make_label("", 9, Color("#f0d48e"))
	titles.add_child(_stage_label)
	_customer_status_label = _make_label("", 9, Color("#f0d48e"))
	titles.add_child(_customer_status_label)

	_stage_upgrade_button = Button.new()
	_stage_upgrade_button.custom_minimum_size = Vector2(148, 48)
	_stage_upgrade_button.focus_mode = Control.FOCUS_NONE
	_stage_upgrade_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stage_upgrade_button.add_theme_font_size_override("font_size", 10)
	_stage_upgrade_button.add_theme_color_override("font_color", Color("#fff8e8"))
	_stage_upgrade_button.add_theme_stylebox_override("normal", _panel_style(Color("#52734d"), Color("#dfbd75")))
	_stage_upgrade_button.add_theme_stylebox_override("hover", _panel_style(Color("#64875a"), Color("#f0d48e")))
	_stage_upgrade_button.add_theme_stylebox_override("pressed", _panel_style(Color("#405e3c"), Color("#d1a95f")))
	_stage_upgrade_button.add_theme_stylebox_override("disabled", _panel_style(Color("#554a37"), Color("#8d7954")))
	_stage_upgrade_button.pressed.connect(func(): stage_upgrade_requested.emit())
	row.add_child(_stage_upgrade_button)

	_wallet_label = _make_label("₺0", 18, Color("#f0d48e"), true)
	_wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wallet_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_wallet_label)

	_tea_button = Button.new()
	_tea_button.text = ""
	_tea_button.icon = TURKISH_TEA_GLASS
	_tea_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tea_button.focus_mode = Control.FOCUS_NONE
	_tea_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tea_button.add_theme_font_size_override("font_size", 13)
	_tea_button.add_theme_color_override("font_color", Color("#fff8e8"))
	_tea_button.add_theme_stylebox_override("normal", _panel_style(Color("#8d4935"), Color("#dfbd75")))
	_tea_button.add_theme_stylebox_override("hover", _panel_style(Color("#a7593e"), Color("#f0d48e")))
	_tea_button.add_theme_stylebox_override("pressed", _panel_style(Color("#703827"), Color("#d1a95f")))
	_tea_button.anchor_left = 0.08
	_tea_button.anchor_right = 0.53
	_tea_button.anchor_top = 0.89
	_tea_button.anchor_bottom = 0.96
	_tea_button.pressed.connect(_prepare_tea)
	add_child(_tea_button)

	var return_button := Button.new()
	return_button.text = "KÖY HARİTASINA DÖN"
	return_button.anchor_left = 0.56
	return_button.anchor_right = 0.92
	return_button.anchor_top = 0.89
	return_button.anchor_bottom = 0.96
	return_button.focus_mode = Control.FOCUS_NONE
	return_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return_button.add_theme_font_size_override("font_size", 15)
	return_button.add_theme_color_override("font_color", Color("#fff8e8"))
	return_button.add_theme_stylebox_override("normal", _panel_style(Color("#52734d"), Color("#dfbd75")))
	return_button.add_theme_stylebox_override("hover", _panel_style(Color("#64875a"), Color("#f0d48e")))
	return_button.add_theme_stylebox_override("pressed", _panel_style(Color("#405e3c"), Color("#d1a95f")))
	return_button.pressed.connect(func(): return_to_village.emit())
	add_child(return_button)
	_update_customer_status()

func _process(delta: float) -> void:
	if _stage_feedback_time_left > 0.0:
		_stage_feedback_time_left = maxf(0.0, _stage_feedback_time_left - delta)
		if _stage_feedback_time_left == 0.0:
			_stage_feedback_text = ""
			if _customer_status_label != null:
				_customer_status_label.add_theme_color_override("font_color", Color("#f0d48e"))
				_customer_status_label.add_theme_font_size_override("font_size", 9)
			_update_customer_status()

	if not is_visible_in_tree():
		return

	for index in range(_customers.size() - 1, -1, -1):
		var customer: CafeCustomerAgent = _customers[index]
		customer.advance(delta)
		_update_customer_hit_target(customer)

	if _customers.size() >= customer_capacity:
		return
	_arrival_timer -= delta
	if _arrival_timer <= 0.0:
		_spawn_customer()
		_arrival_timer = customer_arrival_interval

func configure_customer_flow(arrival_interval: float, max_customers: int) -> void:
	var next_interval: float = maxf(2.0, arrival_interval)
	var next_capacity: int = clampi(max_customers, 1, CAFE_SEAT_ROUTES.size())
	if is_equal_approx(customer_arrival_interval, next_interval) and customer_capacity == next_capacity:
		return
	customer_arrival_interval = next_interval
	customer_capacity = next_capacity
	_arrival_timer = minf(_arrival_timer, customer_arrival_interval)
	_update_customer_status()

func _spawn_customer() -> void:
	var occupied_seats: Dictionary = {}
	for customer in _customers:
		occupied_seats[customer.seat_index] = true

	var available_seats: Array[int] = []
	for seat_index in range(customer_capacity):
		if not occupied_seats.has(seat_index):
			available_seats.append(seat_index)
	if available_seats.is_empty():
		return

	var seat_index: int = available_seats[_rng.randi_range(0, available_seats.size() - 1)]
	var customer_def: Dictionary = GameCatalog.CAFE_CUSTOMER_DEFS[
		_rng.randi_range(0, GameCatalog.CAFE_CUSTOMER_DEFS.size() - 1)
	]
	var customer := CafeCustomerAgent.new()
	if not customer.setup(customer_def, seat_index, CAFE_SEAT_ROUTES[seat_index]):
		return
	customer.reached_seat.connect(_update_customer_status)
	customer.left_cafe.connect(_on_customer_left.bind(customer))
	_customer_layer.add_child(customer)
	_customers.append(customer)

	var hit_target := Button.new()
	hit_target.text = ""
	hit_target.focus_mode = Control.FOCUS_NONE
	hit_target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit_target.add_theme_stylebox_override("normal", _customer_hit_style())
	hit_target.add_theme_stylebox_override("hover", _customer_hit_style(true))
	hit_target.add_theme_stylebox_override("pressed", _customer_hit_style(true))
	hit_target.add_theme_stylebox_override("disabled", _customer_hit_style())
	hit_target.pressed.connect(_serve_customer.bind(customer))
	_customer_input_layer.add_child(hit_target)
	_customer_hit_targets[customer] = hit_target
	_update_customer_status()
	_update_customer_hit_target(customer)

func _prepare_tea() -> void:
	_prepared_teas += 1
	_update_customer_status()
	for customer in _customers:
		_update_customer_hit_target(customer)
	_tea_button.modulate = Color("#ffe4a3")
	create_tween().tween_property(_tea_button, "modulate", Color.WHITE, 0.35)

func _serve_customer(customer: CafeCustomerAgent) -> void:
	if _prepared_teas <= 0 or not _customers.has(customer):
		return
	if not customer.serve_tea():
		return
	_prepared_teas -= 1
	_update_customer_status()
	_update_customer_hit_target(customer)

func _on_customer_left(customer: CafeCustomerAgent) -> void:
	if not _customers.has(customer):
		return
	_customers.erase(customer)
	var hit_target: Button = _customer_hit_targets.get(customer) as Button
	_customer_hit_targets.erase(customer)
	if hit_target != null:
		hit_target.queue_free()
	customer.queue_free()
	_update_customer_status()

func _update_customer_status() -> void:
	if _customer_status_label == null:
		return
	if _stage_feedback_time_left > 0.0:
		_customer_status_label.text = _stage_feedback_text
		return
	var waiting_count: int = 0
	for customer in _customers:
		if customer.is_waiting():
			waiting_count += 1
	_customer_status_label.text = "MÜŞTERİ: %s/%s  ·  ÇAY BEKLEYEN: %s  ·  HAZIR: %s" % [
		_customers.size(),
		customer_capacity,
		waiting_count,
		_prepared_teas
	]
	if _tea_button != null:
		_tea_button.text = "ÇAY HAZIRLA  ·  HAZIR: %s" % _prepared_teas

func _layout_customer_layer() -> void:
	if _customer_layer == null:
		return
	_customer_layer.position = Vector2.ZERO
	_customer_layer.scale = Vector2(
		size.x / CAFE_DESIGN_SIZE.x,
		size.y / CAFE_DESIGN_SIZE.y
	)
	for customer in _customers:
		_update_customer_hit_target(customer)

func _update_customer_hit_target(customer: CafeCustomerAgent) -> void:
	var hit_target: Button = _customer_hit_targets.get(customer) as Button
	if hit_target == null:
		return
	hit_target.visible = customer.is_waiting()
	hit_target.disabled = _prepared_teas <= 0
	var customer_position: Vector2 = _customer_layer.position + customer.position * _customer_layer.scale
	var target_size := Vector2(88.0, 102.0) * _customer_layer.scale
	hit_target.position = customer_position - Vector2(target_size.x * 0.5, target_size.y - 4.0)
	hit_target.size = target_size

func _customer_hit_style(highlighted: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f0d48e", 0.10) if highlighted else Color(0, 0, 0, 0)
	style.border_color = Color("#f0d48e", 0.75) if highlighted else Color(0, 0, 0, 0)
	style.set_border_width_all(2 if highlighted else 0)
	style.set_corner_radius_all(7)
	return style

func set_wallet_text(text: String) -> void:
	if _wallet_label != null:
		_wallet_label.text = text

func set_stage_info(stage_definition: Dictionary, upgrade_cost_text: String, can_upgrade: bool) -> void:
	var next_stage: int = clampi(int(stage_definition.get("stage", 1)), 1, GameCatalog.CAFE_STAGES.size())
	var stage_changed: bool = next_stage != _current_stage
	_current_stage = next_stage
	var capacity: int = int(stage_definition.get("customer_capacity", 3))
	var interval: float = float(stage_definition.get("arrival_interval", 12.0))
	if _stage_label != null:
		_stage_label.text = "AŞAMA %s · %s · %s KİŞİ · %s SN" % [
			_current_stage,
			str(stage_definition.get("title", "Başlangıç Kahvehanesi")).to_upper(),
			capacity,
			int(interval)
		]
	if _stage_upgrade_button != null:
		_stage_upgrade_button.disabled = not can_upgrade
		_stage_upgrade_button.text = (
			"MAKSİMUM AŞAMA"
			if _current_stage >= GameCatalog.CAFE_STAGES.size()
			else "YÜKSELT\n%s" % upgrade_cost_text
		)
	_update_stage_background(_stage_info_initialized and stage_changed)
	_stage_info_initialized = true
	configure_customer_flow(interval, capacity)

func show_stage_upgrade_feedback(stage_definition: Dictionary) -> void:
	if _customer_status_label == null:
		return
	_stage_feedback_text = "AŞAMA %s AÇILDI · %s MÜŞTERİ · %s SN ARALIK" % [
		int(stage_definition.get("stage", _current_stage)),
		int(stage_definition.get("customer_capacity", customer_capacity)),
		int(stage_definition.get("arrival_interval", customer_arrival_interval))
	]
	_stage_feedback_time_left = 3.0
	_customer_status_label.add_theme_color_override("font_color", Color("#fff1c8"))
	_customer_status_label.add_theme_font_size_override("font_size", 10)
	_customer_status_label.text = _stage_feedback_text

func _update_stage_background(animate: bool) -> void:
	if _background == null:
		return
	var stage_index: int = _current_stage - 1
	if stage_index < 0 or stage_index >= CAFE_STAGE_BACKGROUNDS.size():
		return
	var target_texture: Texture2D = CAFE_STAGE_BACKGROUNDS[stage_index]
	if _background_transition != null and _background_transition.texture == target_texture:
		return
	if _background.texture == target_texture and _background_transition == null:
		return

	if _background_transition != null:
		if _background_transition_tween != null and _background_transition_tween.is_running():
			_background_transition_tween.kill()
		_background.texture = _background_transition.texture
		remove_child(_background_transition)
		_background_transition.queue_free()
		_background_transition = null
		_background_transition_tween = null

	if not animate:
		_background.texture = target_texture
		return

	_background_transition = TextureRect.new()
	_background_transition.texture = target_texture
	_background_transition.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_transition.stretch_mode = TextureRect.STRETCH_SCALE
	_background_transition.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_background_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_transition.modulate.a = 0.0
	add_child(_background_transition)
	move_child(_background_transition, 1)

	var transition_layer: TextureRect = _background_transition
	_background_transition_tween = create_tween()
	_background_transition_tween.tween_property(transition_layer, "modulate:a", 1.0, 0.4)
	_background_transition_tween.tween_callback(func():
		if not is_instance_valid(transition_layer):
			return
		_background.texture = transition_layer.texture
		transition_layer.queue_free()
		if _background_transition == transition_layer:
			_background_transition = null
			_background_transition_tween = null
	)

func _make_label(text: String, font_size: int, color: Color, shadow: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if shadow:
		label.add_theme_color_override("font_shadow_color", Color("#30231b"))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style
