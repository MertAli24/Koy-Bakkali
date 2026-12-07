class_name BakeryScene
extends Control

signal return_to_village
signal stage_upgrade_requested

const BAKERY_BACKGROUND_STAGE_01: Texture2D = preload("res://assets/sprites/business/bakery_interior_stage_01.png")
const BAKERY_STAGE_BACKGROUNDS: Array[Texture2D] = [
	BAKERY_BACKGROUND_STAGE_01,
	preload("res://assets/sprites/business/bakery_interior_stage_02.png"),
	preload("res://assets/sprites/business/bakery_interior_stage_03.png")
]
const DESIGN_SIZE := Vector2(720.0, 1280.0)
const CUSTOMER_ROUTES: Array[PackedVector2Array] = [
	PackedVector2Array([
		Vector2(650, 540),
		Vector2(642, 640),
		Vector2(580, 718),
		Vector2(460, 770),
		Vector2(300, 815)
	]),
	PackedVector2Array([
		Vector2(650, 540),
		Vector2(642, 640),
		Vector2(600, 720),
		Vector2(540, 780),
		Vector2(475, 840)
	]),
	PackedVector2Array([
		Vector2(650, 540),
		Vector2(642, 640),
		Vector2(590, 720),
		Vector2(520, 800),
		Vector2(385, 930)
	]),
	PackedVector2Array([
		Vector2(650, 540),
		Vector2(642, 640),
		Vector2(600, 720),
		Vector2(560, 815),
		Vector2(500, 1010)
	])
]

var _economy: EconomyManager
var _background: TextureRect
var _background_transition: TextureRect
var _background_transition_tween: Tween
var _customer_layer: Node2D
var _customer_input_layer: Control
var _customers: Array[BakeryCustomerAgent] = []
var _customer_hit_targets: Dictionary = {}
var _bread_reservations: Dictionary = {}
var _wallet_label: Label
var _stage_label: Label
var _inventory_label: Label
var _production_button: Button
var _flour_button: Button
var _stage_upgrade_button: Button
var _production_progress: ProgressBar
var _upgrade_feedback_panel: PanelContainer
var _upgrade_feedback: Label
var _arrival_timer: float = 2.0
var _current_stage: int = 1
var _stage_info_initialized: bool = false
var _feedback_time_left: float = 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()

	_background = TextureRect.new()
	_background.texture = BAKERY_BACKGROUND_STAGE_01
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_SCALE
	_background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	move_child(_background, 0)

	_background_transition = TextureRect.new()
	_background_transition.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_transition.stretch_mode = TextureRect.STRETCH_SCALE
	_background_transition.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_background_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_transition.modulate.a = 0.0
	_background_transition.visible = false
	add_child(_background_transition)

	_customer_layer = Node2D.new()
	_customer_layer.name = "BakeryCustomerLayer"
	_customer_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_customer_layer)

	_customer_input_layer = Control.new()
	_customer_input_layer.name = "BakeryCustomerInputLayer"
	_customer_input_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_customer_input_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_customer_input_layer)

	_build_header()
	_build_production_controls()
	_build_stage_feedback()
	resized.connect(_layout_customers)
	call_deferred("_layout_customers")

func bind(economy: EconomyManager) -> void:
	_economy = economy
	if is_node_ready():
		refresh_from_economy(_economy, "₺%s" % _format_amount(_economy.cash))

func refresh_from_economy(economy: EconomyManager, wallet_text: String) -> void:
	_economy = economy
	if _economy == null or _stage_label == null:
		return

	var stage_definition: Dictionary = _economy.get_bakery_stage_definition()
	var stage: int = int(stage_definition["stage"])
	_transition_to_stage(stage)
	_arrival_timer = minf(_arrival_timer, float(stage_definition["arrival_interval"]))
	_stage_label.text = "%s  ·  AŞAMA %s" % [stage_definition["title"].to_upper(), stage]
	_wallet_label.text = wallet_text
	_inventory_label.text = "UN: %s  ·  HAZIR EKMEK: %s  ·  SATIŞ: ₺%s" % [
		_economy.bakery_flour_stock,
		_economy.bakery_bread_stock,
		_format_amount(_economy.get_bakery_bread_sale_price())
	]
	var next_stage: bool = not _economy.is_max_bakery_stage()
	_stage_upgrade_button.visible = next_stage
	_stage_upgrade_button.disabled = not _economy.can_upgrade_bakery_stage()
	if next_stage:
		_stage_upgrade_button.text = "FIRINI GELİŞTİR  ·  ₺%s" % _format_amount(_economy.get_bakery_stage_upgrade_cost())
	else:
		_stage_upgrade_button.text = "EN YÜKSEK AŞAMA"
	_production_button.disabled = not _economy.is_business_owned(EconomyManager.BAKERY_BUSINESS_ID)
	_flour_button.disabled = not _economy.is_business_owned(EconomyManager.BAKERY_BUSINESS_ID)
	_flour_button.text = "UN AL  ·  %s ÇUVAL  ₺%s" % [
		GameCatalog.BAKERY_FLOUR_PACK_SIZE,
		_format_amount(_economy.get_bakery_flour_pack_cost())
	]
	_update_customer_status()
	_update_production_controls()

func show_stage_upgrade_feedback(stage_definition: Dictionary) -> void:
	if _upgrade_feedback == null or _upgrade_feedback_panel == null:
		return
	_upgrade_feedback.text = "%s\nMÜŞTERİ: %s  ·  GELİŞ: %.0f SN" % [
		str(stage_definition["title"]).to_upper(),
		stage_definition["customer_capacity"],
		float(stage_definition["arrival_interval"])
	]
	_upgrade_feedback_panel.visible = true
	_feedback_time_left = 2.8
	_upgrade_feedback_panel.modulate.a = 0.0
	create_tween().tween_property(_upgrade_feedback_panel, "modulate:a", 1.0, 0.18)

func _build_header() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.045
	panel.anchor_right = 0.955
	panel.anchor_top = 0.025
	panel.anchor_bottom = 0.205
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#493323", 0.95), Color("#d0a45f")))
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	margin.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	var title := _make_label("KÖY FIRINI", 18, Color("#fff1c8"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_wallet_label = _make_label("₺0", 18, Color("#f0d48e"), true)
	_wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(_wallet_label)

	_stage_label = _make_label("KÖY FIRINI  ·  AŞAMA 1", 11, Color("#f2dfa6"), true)
	stack.add_child(_stage_label)
	_inventory_label = _make_label("UN: 0  ·  HAZIR EKMEK: 0", 10, Color("#e6d7b4"))
	stack.add_child(_inventory_label)

	_stage_upgrade_button = _make_button("FIRINI GELİŞTİR", 11)
	_stage_upgrade_button.custom_minimum_size = Vector2(0, 34)
	_stage_upgrade_button.pressed.connect(func(): stage_upgrade_requested.emit())
	stack.add_child(_stage_upgrade_button)

func _build_production_controls() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.035
	panel.anchor_right = 0.965
	panel.anchor_top = 0.855
	panel.anchor_bottom = 0.985
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#493323", 0.96), Color("#d0a45f")))
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	margin.add_child(stack)

	_production_progress = ProgressBar.new()
	_production_progress.min_value = 0.0
	_production_progress.max_value = 100.0
	_production_progress.show_percentage = false
	_production_progress.custom_minimum_size = Vector2(0, 8)
	_production_progress.add_theme_stylebox_override("background", _box_style(Color("#3a281c"), Color("#2c1e15")))
	_production_progress.add_theme_stylebox_override("fill", _box_style(Color("#e1a34b"), Color("#b77430")))
	stack.add_child(_production_progress)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	stack.add_child(actions)
	_production_button = _make_button("EKMEK ÜRET", 10)
	_production_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_production_button.custom_minimum_size = Vector2(0, 42)
	_production_button.pressed.connect(_start_production)
	actions.add_child(_production_button)

	_flour_button = _make_button("UN AL", 10)
	_flour_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flour_button.custom_minimum_size = Vector2(0, 42)
	_flour_button.pressed.connect(_purchase_flour)
	actions.add_child(_flour_button)

	var return_button := _make_button("KÖY", 10)
	return_button.custom_minimum_size = Vector2(62, 42)
	return_button.pressed.connect(func(): return_to_village.emit())
	actions.add_child(return_button)

func _build_stage_feedback() -> void:
	_upgrade_feedback_panel = PanelContainer.new()
	_upgrade_feedback_panel.anchor_left = 0.12
	_upgrade_feedback_panel.anchor_right = 0.88
	_upgrade_feedback_panel.anchor_top = 0.22
	_upgrade_feedback_panel.anchor_bottom = 0.29
	_upgrade_feedback_panel.add_theme_stylebox_override(
		"panel",
		_panel_style(Color("#493323", 0.95), Color("#e2b765"))
	)
	_upgrade_feedback_panel.visible = false
	add_child(_upgrade_feedback_panel)

	_upgrade_feedback = _make_label("", 12, Color("#fff1c8"), true)
	_upgrade_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrade_feedback_panel.add_child(_upgrade_feedback)

func _process(delta: float) -> void:
	if _feedback_time_left > 0.0:
		_feedback_time_left = maxf(0.0, _feedback_time_left - delta)
		if _feedback_time_left == 0.0:
			_upgrade_feedback_panel.visible = false
	if _economy != null:
		_update_production_controls()
	if not is_visible_in_tree() or _economy == null or not _economy.is_business_owned(EconomyManager.BAKERY_BUSINESS_ID):
		return

	for index in range(_customers.size() - 1, -1, -1):
		var customer: BakeryCustomerAgent = _customers[index]
		customer.advance(delta)
		_update_customer_hit_target(customer)
	if _customers.size() >= int(_economy.get_bakery_stage_definition()["customer_capacity"]):
		return
	_arrival_timer -= delta
	if _arrival_timer <= 0.0:
		_spawn_customer()
		_arrival_timer = float(_economy.get_bakery_stage_definition()["arrival_interval"])

func _spawn_customer() -> void:
	var capacity: int = int(_economy.get_bakery_stage_definition()["customer_capacity"])
	var route_index: int = -1
	for index in range(mini(capacity, CUSTOMER_ROUTES.size())):
		var is_occupied: bool = false
		for customer in _customers:
			if customer.route_index == index:
				is_occupied = true
				break
		if not is_occupied:
			route_index = index
			break
	if route_index < 0:
		return

	var has_bread: bool = _economy.bakery_bread_stock > _bread_reservations.size()
	var customer_def: Dictionary = GameCatalog.BAKERY_CUSTOMER_DEFS[
		_rng.randi_range(0, GameCatalog.BAKERY_CUSTOMER_DEFS.size() - 1)
	]
	var customer := BakeryCustomerAgent.new()
	if not customer.setup(customer_def, route_index, CUSTOMER_ROUTES[route_index], has_bread):
		return
	customer.left_bakery.connect(_on_customer_left.bind(customer))
	_customer_layer.add_child(customer)
	_customers.append(customer)
	if has_bread:
		_bread_reservations[customer] = true

	var hit_target := Button.new()
	hit_target.text = ""
	hit_target.focus_mode = Control.FOCUS_NONE
	hit_target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit_target.add_theme_stylebox_override("normal", _customer_hit_style())
	hit_target.add_theme_stylebox_override("hover", _customer_hit_style(true))
	hit_target.add_theme_stylebox_override("pressed", _customer_hit_style(true))
	hit_target.add_theme_stylebox_override("disabled", _customer_hit_style())
	hit_target.pressed.connect(_sell_to_customer.bind(customer))
	_customer_input_layer.add_child(hit_target)
	_customer_hit_targets[customer] = hit_target
	_update_customer_hit_target(customer)
	_update_customer_status()

func _sell_to_customer(customer: BakeryCustomerAgent) -> void:
	if (
		not _customers.has(customer)
		or not customer.is_waiting()
		or not customer.has_bread_reserved()
		or _economy.bakery_bread_stock <= 0
	):
		return
	if _economy.try_sell_bakery_bread() <= 0:
		return
	_bread_reservations.erase(customer)
	customer.serve_bread()
	_update_customer_status()
	_update_customer_hit_target(customer)

func _on_customer_left(customer: BakeryCustomerAgent) -> void:
	if not _customers.has(customer):
		return
	_customers.erase(customer)
	_bread_reservations.erase(customer)
	var hit_target: Button = _customer_hit_targets.get(customer) as Button
	_customer_hit_targets.erase(customer)
	if hit_target != null:
		hit_target.queue_free()
	customer.queue_free()
	_update_customer_status()

func _start_production() -> void:
	if _economy != null and _economy.start_bakery_production():
		_update_customer_status()
		_update_production_controls()

func _purchase_flour() -> void:
	if _economy != null:
		_economy.purchase_bakery_flour()

func _update_customer_status() -> void:
	if _economy == null or _inventory_label == null:
		return
	_inventory_label.text = "UN: %s  ·  HAZIR EKMEK: %s  ·  SİPARİŞ BEKLEYEN: %s  ·  SATIŞ: ₺%s" % [
		_economy.bakery_flour_stock,
		_economy.bakery_bread_stock,
		_bread_reservations.size(),
		_format_amount(_economy.get_bakery_bread_sale_price())
	]

func _update_production_controls() -> void:
	if _economy == null or _production_button == null:
		return
	var remaining: float = _economy.bakery_production_remaining
	var duration: float = _economy.bakery_production_duration
	if remaining > 0.0 and duration > 0.0:
		_production_progress.value = clampf((1.0 - remaining / duration) * 100.0, 0.0, 100.0)
		_production_button.text = "ODUN FIRININDA  ·  %s SN" % ceili(remaining)
		_production_button.disabled = true
	else:
		_production_progress.value = 0.0
		_production_button.text = "EKMEK ÜRET  ·  %s SN" % ceili(_economy.get_bakery_production_time())
		_production_button.disabled = (
			not _economy.is_business_owned(EconomyManager.BAKERY_BUSINESS_ID)
			or _economy.bakery_flour_stock <= 0
		)

func _update_customer_hit_target(customer: BakeryCustomerAgent) -> void:
	var target: Button = _customer_hit_targets.get(customer) as Button
	if target == null:
		return
	var scale: Vector2 = size / DESIGN_SIZE
	var hit_size := Vector2(84.0, 92.0) * scale
	target.size = hit_size
	target.position = customer.position * scale - hit_size * 0.5
	target.disabled = not (
		customer.is_waiting()
		and customer.has_bread_reserved()
		and _economy.bakery_bread_stock > 0
	)

func _layout_customers() -> void:
	if _customer_layer == null:
		return
	_customer_layer.position = Vector2.ZERO
	_customer_layer.scale = size / DESIGN_SIZE
	for customer in _customers:
		_update_customer_hit_target(customer)

func _transition_to_stage(stage: int) -> void:
	var next_stage: int = clampi(stage, 1, BAKERY_STAGE_BACKGROUNDS.size())
	if not _stage_info_initialized:
		_current_stage = next_stage
		_background.texture = BAKERY_STAGE_BACKGROUNDS[next_stage - 1]
		_stage_info_initialized = true
		return
	if next_stage == _current_stage:
		return

	_current_stage = next_stage
	if not is_visible_in_tree():
		_background.texture = BAKERY_STAGE_BACKGROUNDS[next_stage - 1]
		_background_transition.visible = false
		_background_transition.modulate.a = 0.0
		return
	if _background_transition_tween != null and _background_transition_tween.is_running():
		_background_transition_tween.kill()
	_background_transition.texture = BAKERY_STAGE_BACKGROUNDS[next_stage - 1]
	_background_transition.modulate.a = 0.0
	_background_transition.visible = true
	_background_transition_tween = create_tween()
	_background_transition_tween.tween_property(_background_transition, "modulate:a", 1.0, 0.4)
	_background_transition_tween.finished.connect(func():
		_background.texture = BAKERY_STAGE_BACKGROUNDS[next_stage - 1]
		_background_transition.visible = false
		_background_transition.modulate.a = 0.0
	)

func _make_label(text: String, font_size: int, color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_shadow_color", Color("#24180f", 0.9))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _make_button(text: String, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("#fff8e8"))
	button.add_theme_color_override("font_hover_color", Color("#fff8e8"))
	button.add_theme_stylebox_override("normal", _box_style(Color("#52734d"), Color("#d0a45f")))
	button.add_theme_stylebox_override("hover", _box_style(Color("#64875a"), Color("#f0d48e")))
	button.add_theme_stylebox_override("pressed", _box_style(Color("#405e3c"), Color("#d1a95f")))
	button.add_theme_stylebox_override("disabled", _box_style(Color("#625341"), Color("#806f56")))
	return button

func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

func _box_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	return style

func _customer_hit_style(highlight: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#ffdc8a", 0.13) if highlight else Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color("#ffdc8a", 0.8) if highlight else Color(0.0, 0.0, 0.0, 0.0)
	style.set_border_width_all(2 if highlight else 0)
	style.set_corner_radius_all(8)
	return style

func _format_amount(amount: int) -> String:
	var raw: String = str(maxi(0, amount))
	var formatted: String = ""
	var digits: int = 0
	for index in range(raw.length() - 1, -1, -1):
		formatted = raw.substr(index, 1) + formatted
		digits += 1
		if digits == 3 and index > 0:
			formatted = "." + formatted
			digits = 0
	return formatted
