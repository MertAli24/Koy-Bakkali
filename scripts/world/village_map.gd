class_name VillageMap
extends Control

signal business_selected(business_id: String)

const MAP_SIZE := Vector2(720.0, 1280.0)

var _map_artwork: TextureRect
var _title_panel: PanelContainer
var _cash_label: Label
var _footer_panel: PanelContainer
var _notice_panel: PanelContainer
var _notice_label: Label
var _business_buttons: Array[Control] = []
var _business_labels: Array[Control] = []
var _business_rects: Array[Rect2] = []
var _label_rects: Array[Rect2] = []
var _notice_time_left: float = 0.0
var _map_scale: float = 1.0
var _map_origin: Vector2 = Vector2.ZERO

func _ready() -> void:
	_map_artwork = get_node("MapArtwork") as TextureRect
	_map_artwork.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_map_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_backdrop()
	_build_header()
	_build_business_markers()
	_build_footer()
	_build_notice()
	resized.connect(_layout_map)
	call_deferred("_layout_map")

func _process(delta: float) -> void:
	if _notice_time_left <= 0.0:
		return
	_notice_time_left = maxf(0.0, _notice_time_left - delta)
	if _notice_time_left == 0.0:
		_notice_panel.visible = false

func _build_backdrop() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#355b3b")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	move_child(backdrop, 0)
	move_child(_map_artwork, 1)

func _build_header() -> void:
	_title_panel = _make_panel()
	add_child(_title_panel)

	var margin := _make_margin(16, 10, 16, 10)
	_title_panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 1)
	margin.add_child(stack)

	var heading := HBoxContainer.new()
	stack.add_child(heading)
	var title := _make_label("KÖYÜMÜZ", 25, Color("#fff1c8"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_cash_label = _make_label("₺0", 20, Color("#f0d48e"), true)
	_cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(_cash_label)
	var subtitle := _make_label("İŞLETMENİ SEÇ  ·  YENİ BİR GÜN BAŞLIYOR", 12, Color("#e3c991"))
	stack.add_child(subtitle)

func set_cash_text(text: String) -> void:
	if _cash_label != null:
		_cash_label.text = text

func _build_business_markers() -> void:
	_add_business_marker(
		"bakkal",
		Rect2(250, 510, 238, 268),
		Rect2(286, 746, 148, 34),
		"BAKKAL  ·  AÇIK",
		true
	)
	_add_business_marker(
		"koy_kahvesi",
		Rect2(62, 320, 186, 212),
		Rect2(57, 508, 194, 42),
		"KÖY KAHVESİ\nKİLİTLİ",
		false
	)
	_add_business_marker(
		"firin",
		Rect2(472, 292, 192, 212),
		Rect2(468, 486, 196, 42),
		"FIRIN\nKİLİTLİ",
		false
	)
	_add_business_marker(
		"manav",
		Rect2(470, 770, 194, 232),
		Rect2(470, 960, 194, 42),
		"MANAV\nKİLİTLİ",
		false
	)

func _add_business_marker(
	business_id: String,
	hit_rect: Rect2,
	label_rect: Rect2,
	label_text: String,
	is_open: bool
) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _transparent_style())
	button.add_theme_stylebox_override("hover", _highlight_style())
	button.add_theme_stylebox_override("pressed", _highlight_style(true))
	button.add_theme_stylebox_override("focus", _transparent_style())
	button.tooltip_text = label_text.replace("\n", " · ")
	button.pressed.connect(func():
		if is_open:
			business_selected.emit(business_id)
		else:
			_show_locked_notice(label_text.get_slice("\n", 0))
	)
	add_child(button)
	_business_buttons.append(button)
	_business_rects.append(hit_rect)

	var label := Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12 if is_open else 11)
	label.add_theme_color_override("font_color", Color("#fff1c8") if is_open else Color("#e6d7b4"))
	label.add_theme_color_override("font_shadow_color", Color(0.12, 0.08, 0.04, 0.9))
	label.add_theme_color_override("font_outline_color", Color("#35271d"))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	_business_labels.append(label)
	_label_rects.append(label_rect)
	_place_on_map(button, hit_rect)
	_place_on_map(label, label_rect)

func _build_footer() -> void:
	_footer_panel = _make_panel()
	add_child(_footer_panel)

	var margin := _make_margin(16, 8, 16, 8)
	_footer_panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	margin.add_child(stack)

	var first := _make_label("İLK DURAĞIN: BAKKAL", 14, Color("#fff1c8"), true)
	first.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(first)
	var second := _make_label("Köy Kahvesi, Fırın ve Manav şimdilik kilitli.", 11, Color("#e3c991"))
	second.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(second)

func _build_notice() -> void:
	_notice_panel = _make_panel()
	_notice_panel.visible = false
	add_child(_notice_panel)

	var margin := _make_margin(14, 8, 14, 8)
	_notice_panel.add_child(margin)
	_notice_label = _make_label("", 14, Color("#fff1c8"), true)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	margin.add_child(_notice_label)

func _layout_map() -> void:
	if _map_artwork == null:
		return
	_map_scale = minf(size.x / MAP_SIZE.x, size.y / MAP_SIZE.y)
	_map_origin = (size - MAP_SIZE * _map_scale) * 0.5
	_map_artwork.position = _map_origin
	_map_artwork.size = MAP_SIZE * _map_scale

	_place_on_map(_title_panel, Rect2(20, 28, 680, 92))
	_place_on_map(_footer_panel, Rect2(22, 1150, 676, 92))
	_place_on_map(_notice_panel, Rect2(70, 1060, 580, 64))

	for i in range(_business_buttons.size()):
		_place_on_map(_business_buttons[i], _business_rects[i])
		_place_on_map(_business_labels[i], _label_rects[i])

func _place_on_map(control: Control, design_rect: Rect2) -> void:
	if control == null:
		return
	control.position = _map_origin + design_rect.position * _map_scale
	control.size = design_rect.size * _map_scale

func _show_locked_notice(business_name: String) -> void:
	_notice_label.text = "%s — BU İŞLETME ŞİMDİLİK KİLİTLİ" % business_name
	_notice_panel.visible = true
	_notice_time_left = 2.6

func _make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#443323", 0.91)
	style.border_color = Color("#c59b58")
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

func _transparent_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

func _highlight_style(pressed: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.77, 0.36, 0.22 if pressed else 0.12)
	style.border_color = Color("#f0d48e", 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	return style

func _make_margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin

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
