class_name VillageMap
extends Control

signal business_selected(business_id: String)
signal business_purchase_requested(business_id: String)
signal business_income_collect_requested(business_id: String)

const MAP_SIZE := Vector2(720.0, 1280.0)
const BAKKAL_ART_RECT := Rect2(240, 500, 260, 280)
const CAFE_BUSINESS_ID: String = "koy_kahvesi"
const BAKERY_BUSINESS_ID: String = "koy_firini"
const CAFE_ART_RECT := Rect2(62, 320, 186, 212)
const CAFE_COLLECT_RECT := Rect2(108, 274, 128, 40)
const CAFE_OPEN_BADGE_RECT := Rect2(177, 353, 40, 30)
const CAFE_STAGE_BADGE_RECT := Rect2(178, 386, 64, 22)
const BAKERY_ART_RECT := Rect2(472, 292, 192, 212)
const BAKERY_COLLECT_RECT := Rect2(505, 244, 128, 40)
const BAKERY_STAGE_BADGE_RECT := Rect2(586, 374, 68, 22)
const CAFE_STAGE_01: Texture2D = preload("res://assets/sprites/village/cafe_stage_01.png")
const CAFE_STAGE_02: Texture2D = preload("res://assets/sprites/village/cafe_stage_02.png")
const CAFE_STAGE_03: Texture2D = preload("res://assets/sprites/village/cafe_stage_03.png")
const BAKERY_STAGE_01: Texture2D = preload("res://assets/sprites/village/bakery_stage_01.png")
const BAKERY_STAGE_02: Texture2D = preload("res://assets/sprites/village/bakery_stage_02.png")
const BAKERY_STAGE_03: Texture2D = preload("res://assets/sprites/village/bakery_stage_03.png")
const BAKKAL_STAGE_01: Texture2D = preload("res://assets/sprites/village/bakkal_stage_01.png")
const BAKKAL_STAGE_02: Texture2D = preload("res://assets/sprites/village/bakkal_stage_02.png")
const BAKKAL_STAGE_03: Texture2D = preload("res://assets/sprites/village/bakkal_stage_03.png")
const BAKKAL_STAGE_04: Texture2D = preload("res://assets/sprites/village/bakkal_stage_04.png")
const BAKKAL_STAGE_05: Texture2D = preload("res://assets/sprites/village/bakkal_stage_05.png")

var _map_artwork: TextureRect
var _bakkal_artwork: TextureRect
var _cafe_artwork: TextureRect
var _bakery_artwork: TextureRect
var _shop_stage: int = 0
var _shop_level: int = 1
var _cafe_owned: bool = false
var _cafe_stage: int = 1
var _bakery_owned: bool = false
var _bakery_stage: int = 1
var _cafe_collect_button: Button
var _bakery_collect_button: Button
var _cafe_open_badge: PanelContainer
var _cafe_stage_badge: PanelContainer
var _cafe_stage_badge_label: Label
var _bakery_stage_badge: PanelContainer
var _bakery_stage_badge_label: Label
var _title_panel: PanelContainer
var _cash_label: Label
var _footer_panel: PanelContainer
var _footer_title: Label
var _footer_hint: Label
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
	_build_bakkal_artwork()
	_build_cafe_artwork()
	_build_bakery_artwork()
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

func set_shop_level(shop_level: int) -> void:
	_shop_level = shop_level
	var next_stage: int = GameCatalog.get_shop_stage_index(shop_level)
	if next_stage == _shop_stage:
		return
	_shop_stage = next_stage
	if _bakkal_artwork != null:
		_bakkal_artwork.texture = _get_bakkal_stage_texture(_shop_stage)

func set_cafe_state(shop_level: int, is_owned: bool, banked_cash: int, cafe_stage: int) -> void:
	_shop_level = shop_level
	_cafe_owned = is_owned
	_cafe_stage = clampi(cafe_stage, 1, GameCatalog.CAFE_STAGES.size()) if _cafe_owned else 1
	if _cafe_artwork != null:
		_cafe_artwork.visible = _cafe_owned
		if _cafe_owned:
			_cafe_artwork.texture = _get_cafe_stage_texture(_cafe_stage)
	if _business_labels.size() > 1:
		var unlock_level: int = int(GameCatalog.BUSINESS_DEFS[CAFE_BUSINESS_ID]["unlock_shop_level"])
		if _cafe_owned:
			_business_labels[1].text = "KÖY KAHVESİ\nAÇIK"
		elif _shop_level >= unlock_level:
			_business_labels[1].text = "KÖY KAHVESİ\nSATIN AL"
		else:
			_business_labels[1].text = "KÖY KAHVESİ\nBAKKAL SV. %s GEREKLİ" % unlock_level
	if _footer_title != null:
		_footer_title.text = "YENİ DURAK: KÖY KAHVESİ" if _cafe_owned else "İLK DURAĞIN: BAKKAL"
	if _footer_hint != null:
		_footer_hint.text = (
			"Gelir balonuna dokunarak kahve kasasını topla."
			if _cafe_owned
			else "Köy Kahvesi Bakkal 20. seviyede açılır."
		)
	if _cafe_collect_button != null:
		_cafe_collect_button.visible = _cafe_owned and banked_cash > 0
		_cafe_collect_button.text = "₺%s" % _format_amount(banked_cash)
	if _cafe_open_badge != null:
		_cafe_open_badge.visible = _cafe_owned
	if _cafe_stage_badge != null:
		_cafe_stage_badge.visible = _cafe_owned
	if _cafe_stage_badge_label != null:
		_cafe_stage_badge_label.text = "AŞAMA %s" % _cafe_stage

func set_bakery_state(is_owned: bool, banked_cash: int, bakery_stage: int) -> void:
	_bakery_owned = is_owned
	_bakery_stage = clampi(bakery_stage, 1, GameCatalog.BAKERY_STAGES.size()) if _bakery_owned else 1
	if _bakery_artwork != null:
		_bakery_artwork.visible = _bakery_owned
		if _bakery_owned:
			_bakery_artwork.texture = _get_bakery_stage_texture(_bakery_stage)
	if _business_labels.size() > 2:
		if _bakery_owned:
			_business_labels[2].text = "KÖY FIRINI\nAÇIK"
		elif _cafe_owned:
			_business_labels[2].text = "KÖY FIRINI\nSATIN AL"
		else:
			_business_labels[2].text = "KÖY FIRINI\nÖNCE KÖY KAHVESİ"
	if _footer_title != null:
		_footer_title.text = "KÖY İŞLETMELERİN AÇIK" if _bakery_owned else (
			"YENİ DURAK: KÖY KAHVESİ" if _cafe_owned else "İLK DURAĞIN: BAKKAL"
		)
	if _footer_hint != null:
		_footer_hint.text = (
			"Fırın ve kahve gelirini haritadaki para balonlarından topla."
			if _bakery_owned
			else (
				"Gelir balonuna dokunarak kahve kasasını topla."
				if _cafe_owned
				else "Köy Kahvesi Bakkal 20. seviyede açılır."
			)
		)
	if _bakery_collect_button != null:
		_bakery_collect_button.visible = _bakery_owned and banked_cash > 0
		_bakery_collect_button.text = "₺%s" % _format_amount(banked_cash)
	if _bakery_stage_badge != null:
		_bakery_stage_badge.visible = _bakery_owned
	if _bakery_stage_badge_label != null:
		_bakery_stage_badge_label.text = "AŞAMA %s" % _bakery_stage

func _build_bakkal_artwork() -> void:
	_bakkal_artwork = TextureRect.new()
	_bakkal_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bakkal_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bakkal_artwork.stretch_mode = TextureRect.STRETCH_SCALE
	_bakkal_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bakkal_artwork)
	set_shop_level(1)

func _get_bakkal_stage_texture(stage: int) -> Texture2D:
	match stage:
		2:
			return BAKKAL_STAGE_02
		3:
			return BAKKAL_STAGE_03
		4:
			return BAKKAL_STAGE_04
		5:
			return BAKKAL_STAGE_05
	return BAKKAL_STAGE_01

func _build_cafe_artwork() -> void:
	_cafe_artwork = TextureRect.new()
	_cafe_artwork.texture = CAFE_STAGE_01
	_cafe_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cafe_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cafe_artwork.stretch_mode = TextureRect.STRETCH_SCALE
	_cafe_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cafe_artwork.visible = false
	add_child(_cafe_artwork)

func _get_cafe_stage_texture(stage: int) -> Texture2D:
	match stage:
		2:
			return CAFE_STAGE_02
		3:
			return CAFE_STAGE_03
	return CAFE_STAGE_01

func _build_bakery_artwork() -> void:
	_bakery_artwork = TextureRect.new()
	_bakery_artwork.texture = BAKERY_STAGE_01
	_bakery_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bakery_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bakery_artwork.stretch_mode = TextureRect.STRETCH_SCALE
	_bakery_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bakery_artwork.visible = false
	add_child(_bakery_artwork)

func _get_bakery_stage_texture(stage: int) -> Texture2D:
	match stage:
		2:
			return BAKERY_STAGE_02
		3:
			return BAKERY_STAGE_03
	return BAKERY_STAGE_01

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
		BAKERY_BUSINESS_ID,
		BAKERY_ART_RECT,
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
	_cafe_collect_button = Button.new()
	_cafe_collect_button.focus_mode = Control.FOCUS_NONE
	_cafe_collect_button.visible = false
	_cafe_collect_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cafe_collect_button.add_theme_font_size_override("font_size", 12)
	_cafe_collect_button.add_theme_color_override("font_color", Color("#4f331f"))
	_cafe_collect_button.add_theme_stylebox_override("normal", _panel_style())
	_cafe_collect_button.add_theme_stylebox_override("hover", _highlight_style())
	_cafe_collect_button.add_theme_stylebox_override("pressed", _highlight_style(true))
	_cafe_collect_button.pressed.connect(func():
		business_income_collect_requested.emit(CAFE_BUSINESS_ID)
	)
	add_child(_cafe_collect_button)
	_place_on_map(_cafe_collect_button, CAFE_COLLECT_RECT)

	_bakery_collect_button = Button.new()
	_bakery_collect_button.focus_mode = Control.FOCUS_NONE
	_bakery_collect_button.visible = false
	_bakery_collect_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bakery_collect_button.add_theme_font_size_override("font_size", 12)
	_bakery_collect_button.add_theme_color_override("font_color", Color("#4f331f"))
	_bakery_collect_button.add_theme_stylebox_override("normal", _panel_style())
	_bakery_collect_button.add_theme_stylebox_override("hover", _highlight_style())
	_bakery_collect_button.add_theme_stylebox_override("pressed", _highlight_style(true))
	_bakery_collect_button.pressed.connect(func():
		business_income_collect_requested.emit(BAKERY_BUSINESS_ID)
	)
	add_child(_bakery_collect_button)
	_place_on_map(_bakery_collect_button, BAKERY_COLLECT_RECT)

	_cafe_open_badge = _make_panel()
	_cafe_open_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cafe_open_badge.visible = false
	var open_label := _make_label("AÇIK", 9, Color("#f0d48e"), true)
	open_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	open_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cafe_open_badge.add_child(open_label)
	add_child(_cafe_open_badge)
	_place_on_map(_cafe_open_badge, CAFE_OPEN_BADGE_RECT)

	_cafe_stage_badge = _make_panel()
	_cafe_stage_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cafe_stage_badge.visible = false
	_cafe_stage_badge_label = _make_label("", 8, Color("#f0d48e"), true)
	_cafe_stage_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cafe_stage_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cafe_stage_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cafe_stage_badge.add_child(_cafe_stage_badge_label)
	add_child(_cafe_stage_badge)
	_place_on_map(_cafe_stage_badge, CAFE_STAGE_BADGE_RECT)

	_bakery_stage_badge = _make_panel()
	_bakery_stage_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bakery_stage_badge.visible = false
	_bakery_stage_badge_label = _make_label("", 8, Color("#f0d48e"), true)
	_bakery_stage_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bakery_stage_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bakery_stage_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bakery_stage_badge.add_child(_bakery_stage_badge_label)
	add_child(_bakery_stage_badge)
	_place_on_map(_bakery_stage_badge, BAKERY_STAGE_BADGE_RECT)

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
		if business_id == CAFE_BUSINESS_ID:
			if _cafe_owned:
				business_selected.emit(business_id)
			elif _shop_level >= int(GameCatalog.BUSINESS_DEFS[CAFE_BUSINESS_ID]["unlock_shop_level"]):
				business_purchase_requested.emit(business_id)
			else:
				_show_locked_notice("KÖY KAHVESİ — BAKKAL 20. SEVİYEDE AÇILIR")
		elif business_id == BAKERY_BUSINESS_ID:
			if _bakery_owned:
				business_selected.emit(business_id)
			elif _cafe_owned:
				business_purchase_requested.emit(business_id)
			else:
				_show_locked_notice("KÖY FIRINI — ÖNCE KÖY KAHVESİ SATIN ALINMALI")
		elif is_open:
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

	_footer_title = _make_label("İLK DURAĞIN: BAKKAL", 14, Color("#fff1c8"), true)
	_footer_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_footer_title)
	_footer_hint = _make_label("Köy Kahvesi Bakkal 20. seviyede açılır.", 11, Color("#e3c991"))
	_footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_footer_hint)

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
	_place_on_map(_bakkal_artwork, BAKKAL_ART_RECT)
	_place_on_map(_cafe_artwork, CAFE_ART_RECT)
	_place_on_map(_bakery_artwork, BAKERY_ART_RECT)

	for i in range(_business_buttons.size()):
		_place_on_map(_business_buttons[i], _business_rects[i])
		_place_on_map(_business_labels[i], _label_rects[i])
	_place_on_map(_cafe_collect_button, CAFE_COLLECT_RECT)
	_place_on_map(_bakery_collect_button, BAKERY_COLLECT_RECT)
	_place_on_map(_cafe_open_badge, CAFE_OPEN_BADGE_RECT)
	_place_on_map(_cafe_stage_badge, CAFE_STAGE_BADGE_RECT)
	_place_on_map(_bakery_stage_badge, BAKERY_STAGE_BADGE_RECT)

func _place_on_map(control: Control, design_rect: Rect2) -> void:
	if control == null:
		return
	control.position = _map_origin + design_rect.position * _map_scale
	control.size = design_rect.size * _map_scale

func _show_locked_notice(business_name: String) -> void:
	_notice_label.text = "%s — BU İŞLETME ŞİMDİLİK KİLİTLİ" % business_name
	_notice_panel.visible = true
	_notice_time_left = 2.6

func _format_amount(amount: int) -> String:
	var raw: String = str(maxi(0, amount))
	var formatted: String = ""
	var digits: int = 0
	for i in range(raw.length() - 1, -1, -1):
		formatted = raw.substr(i, 1) + formatted
		digits += 1
		if digits == 3 and i > 0:
			formatted = "." + formatted
			digits = 0
	return formatted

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
