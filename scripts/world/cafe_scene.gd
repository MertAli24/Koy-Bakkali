class_name CafeScene
extends Control

signal return_to_village

const CAFE_BACKGROUND: Texture2D = preload("res://assets/sprites/business/cafe_interior.png")

var _wallet_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var background := TextureRect.new()
	background.texture = CAFE_BACKGROUND
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	move_child(background, 0)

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

	_wallet_label = _make_label("₺0", 18, Color("#f0d48e"), true)
	_wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wallet_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_wallet_label)

	var return_button := Button.new()
	return_button.text = "KÖY HARİTASINA DÖN"
	return_button.anchor_left = 0.10
	return_button.anchor_right = 0.90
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

func set_wallet_text(text: String) -> void:
	if _wallet_label != null:
		_wallet_label.text = text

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
