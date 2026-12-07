extends Control

const VILLAGE_MAP_SCENE: PackedScene = preload("res://scenes/village_map.tscn")
const CAFE_SCENE: PackedScene = preload("res://scenes/cafe_interior.tscn")
const BAKERY_SCENE: PackedScene = preload("res://scenes/bakery_interior.tscn")
const CAFE_BUSINESS_ID: String = "koy_kahvesi"
const BAKERY_BUSINESS_ID: String = "koy_firini"

var economy: EconomyManager
var sound_manager: SoundManager
var village_map: VillageMap
var save_clock: float = 0.0
var business_ui_clock: float = 0.0
var _application_in_background: bool = false
var _background_started_at: int = 0
var _tree_was_paused_before_background: bool = false
var active_tab: int = 0
var active_category: String = "all"
var reset_confirm_step: bool = false
var stage_overlay: ColorRect
var stage_title_label: Label
var stage_body_label: Label
var business_purchase_overlay: ColorRect
var business_purchase_title_label: Label
var business_purchase_body_label: Label
var business_purchase_button: Button
var pending_business_purchase_id: String = ""

var root_margin: MarginContainer
var money_label: Label
var level_label: Label
var next_unlock_label: Label
var stats_label: Label
var shop_progress_bar: ProgressBar
var status_label: Label
var map_return_button: Button
var settings_button: Button
var shop_scene: ShopScene
var cafe_scene: CafeScene
var bakery_scene: BakeryScene

var tab_buttons: Array[Button] = []
var tab_scrolls: Array[ScrollContainer] = []
var stock_list_box: VBoxContainer
var upgrade_list_box: VBoxContainer
var staff_list_box: VBoxContainer
var village_list_box: VBoxContainer
var panel_tab_buttons: Array[Button] = []

var offline_overlay: ColorRect
var offline_body_label: Label

var settings_overlay: ColorRect
var settings_sfx_btn: Button
var settings_music_btn: Button
var settings_reset_btn: Button
var settings_stats_label: Label
var management_overlay: ColorRect
var management_panel: PanelContainer

func _ready() -> void:
	economy = EconomyManager.new()
	var last_seen: int = economy.load_game()
	var now: int = int(Time.get_unix_time_from_system())

	sound_manager = SoundManager.new()
	sound_manager.muted = economy.muted
	sound_manager.music_muted = economy.music_muted
	add_child(sound_manager)

	_build_ui()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

	shop_scene.bind(economy, sound_manager)
	bakery_scene.bind(economy)
	economy.state_changed.connect(_refresh_ui)
	economy.status_updated.connect(_on_status_updated)
	economy.shop_upgraded.connect(_on_shop_upgraded)
	economy.shop_stage_changed.connect(_on_shop_stage_changed)
	economy.event_started.connect(func(_ev: Dictionary): sound_manager.play("event"))

	var offline_summary: Dictionary = economy.process_offline_progress(last_seen, now)
	_refresh_ui()

	if int(offline_summary["earnings"]) > 0 or int(offline_summary["business_income"]) > 0:
		_show_offline_modal(offline_summary)
		economy.save_game()

func _process(delta: float) -> void:
	if economy != null:
		economy.tick_business_income(delta)
		economy.advance_bakery_production(delta)
	save_clock += delta
	if save_clock >= 15.0:
		save_clock = 0.0
		economy.save_game()
	business_ui_clock += delta
	if business_ui_clock >= 1.0:
		business_ui_clock = 0.0
		if village_map != null and village_map.visible:
			_refresh_business_map_state()

func _notification(what: int) -> void:
	if economy == null:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		economy.save_game()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_handle_application_backgrounded()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_handle_application_resumed()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		economy.save_game()
		if stage_overlay != null and stage_overlay.visible:
			stage_overlay.visible = false
		elif management_overlay != null and management_overlay.visible:
			management_overlay.visible = false
		elif settings_overlay != null and settings_overlay.visible:
			settings_overlay.visible = false
		elif offline_overlay != null and offline_overlay.visible:
			offline_overlay.visible = false
		elif business_purchase_overlay != null and business_purchase_overlay.visible:
			business_purchase_overlay.visible = false
		elif bakery_scene != null and bakery_scene.visible:
			_show_village_map()
		elif cafe_scene != null and cafe_scene.visible:
			_show_village_map()
		else:
			get_tree().quit()

func _handle_application_backgrounded() -> void:
	if not _application_in_background:
		_application_in_background = true
		_background_started_at = int(Time.get_unix_time_from_system())
		_tree_was_paused_before_background = get_tree().paused
		get_tree().paused = true
	economy.save_game()

func _handle_application_resumed() -> void:
	if not _application_in_background:
		return

	var now: int = int(Time.get_unix_time_from_system())
	var offline_summary: Dictionary = economy.process_offline_progress(_background_started_at, now)
	economy.save_game()

	_application_in_background = false
	_background_started_at = 0
	get_tree().paused = _tree_was_paused_before_background
	_refresh_ui()
	if int(offline_summary["earnings"]) > 0 or int(offline_summary["business_income"]) > 0:
		_show_offline_modal(offline_summary)

func _apply_safe_area() -> void:
	if root_margin == null:
		return
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var vp: Vector2 = get_viewport_rect().size
	var top_pad: int = 18
	var bottom_pad: int = 18
	if screen.y > 0 and vp.y > 0.0:
		var sy: float = vp.y / float(screen.y)
		top_pad = maxi(18, int(round(float(safe.position.y) * sy)) + 8)
		var raw_b: int = screen.y - (safe.position.y + safe.size.y)
		bottom_pad = maxi(18, int(round(float(raw_b) * sy)) + 8)
	root_margin.add_theme_constant_override("margin_left", 16)
	root_margin.add_theme_constant_override("margin_right", 16)
	root_margin.add_theme_constant_override("margin_top", top_pad)
	root_margin.add_theme_constant_override("margin_bottom", bottom_pad)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#33271e")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	root_margin = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(main_vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	main_vbox.add_child(header)

	var title := _make_label("BAKKAL", 19, Color("#f6e5c1"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	money_label = _make_label("₺360", 20, Color("#fff2c6"), true)
	money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(money_label)

	map_return_button = _make_button("KÖY", 12, Color("#52734d"), Color("#b79255"), Color("#fff1c8"))
	map_return_button.custom_minimum_size = Vector2(66, 42)
	map_return_button.pressed.connect(_show_village_map)
	header.add_child(map_return_button)

	settings_button = _make_button("AYAR", 12, Color("#68472d"), Color("#c59b58"), Color("#fff1cc"))
	settings_button.custom_minimum_size = Vector2(66, 42)
	settings_button.pressed.connect(_open_settings_modal)
	header.add_child(settings_button)

	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", _box_style(Color("#3d573e"), Color("#b79255"), 10))
	main_vbox.add_child(summary_panel)

	var sum_margin := _margin(10, 5, 10, 5)
	summary_panel.add_child(sum_margin)

	var sum_vbox := VBoxContainer.new()
	sum_vbox.add_theme_constant_override("separation", 2)
	sum_margin.add_child(sum_vbox)

	var sum_row := HBoxContainer.new()
	sum_vbox.add_child(sum_row)
	stats_label = _make_label("Satış: 0", 11, Color("#d4e3cb"))
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label = _make_label("DÜKKÂN SV. 1 / 20", 14, Color("#fff2c6"), true)
	sum_row.add_child(level_label)
	sum_row.add_child(stats_label)

	shop_progress_bar = ProgressBar.new()
	shop_progress_bar.min_value = 0.0
	shop_progress_bar.max_value = 100.0
	shop_progress_bar.value = 0.0
	shop_progress_bar.show_percentage = false
	shop_progress_bar.custom_minimum_size = Vector2(0, 6)
	shop_progress_bar.add_theme_stylebox_override("background", _box_style(Color("#364d33"), Color("#2c3f2a"), 4))
	shop_progress_bar.add_theme_stylebox_override("fill", _box_style(Color("#ebd089"), Color("#d4b464"), 4))
	sum_vbox.add_child(shop_progress_bar)

	next_unlock_label = _make_label("Sonraki: Simit · Gazoz", 10, Color("#f2dfa6"))
	sum_vbox.add_child(next_unlock_label)

	var scene_frame := PanelContainer.new()
	scene_frame.add_theme_stylebox_override("panel", _box_style(Color("#52351f"), Color("#d0a45f"), 8))
	scene_frame.custom_minimum_size = Vector2(0, 760)
	scene_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(scene_frame)

	shop_scene = ShopScene.new()
	shop_scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_scene.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene_frame.add_child(shop_scene)

	status_label = _make_label("Bakkal açıldı! İlk müşteriler yolda...", 13, Color("#f0d7a8"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.custom_minimum_size = Vector2(0, 24)
	main_vbox.add_child(status_label)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 7)
	main_vbox.add_child(tab_bar)

	var tab_titles: Array[String] = ["STOK", "GELİŞTİR", "EKİP", "KÖY"]
	for i in range(tab_titles.size()):
		var btn := _make_button(tab_titles[i], 12, Color("#68472d"), Color("#b79255"), Color("#f6e5c1"))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 54)
		btn.pressed.connect(_open_management_tab.bind(i))
		tab_bar.add_child(btn)
		tab_buttons.append(btn)

	village_map = VILLAGE_MAP_SCENE.instantiate() as VillageMap
	village_map.business_selected.connect(_on_village_business_selected)
	village_map.business_purchase_requested.connect(_on_village_business_purchase_requested)
	village_map.business_income_collect_requested.connect(_on_village_business_income_collect_requested)
	add_child(village_map)

	cafe_scene = CAFE_SCENE.instantiate() as CafeScene
	cafe_scene.return_to_village.connect(_show_village_map)
	cafe_scene.stage_upgrade_requested.connect(_on_cafe_stage_upgrade_requested)
	cafe_scene.visible = false
	add_child(cafe_scene)
	bakery_scene = BAKERY_SCENE.instantiate() as BakeryScene
	bakery_scene.return_to_village.connect(_show_village_map)
	bakery_scene.stage_upgrade_requested.connect(_on_bakery_stage_upgrade_requested)
	bakery_scene.visible = false
	add_child(bakery_scene)
	root_margin.visible = false
	map_return_button.visible = false

	_build_offline_modal()
	_build_settings_modal()
	_build_management_panel()
	_build_stage_modal()
	_build_business_purchase_modal()
	_select_tab(0)

func _build_offline_modal() -> void:
	offline_overlay = ColorRect.new()
	offline_overlay.color = Color(0.12, 0.08, 0.05, 0.65)
	offline_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offline_overlay.visible = false
	add_child(offline_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offline_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 290)
	card.add_theme_stylebox_override("panel", _box_style(Color("#fbf3e1"), Color("#7c5032"), 18))
	center.add_child(card)

	var m := _margin(22, 20, 22, 20)
	card.add_child(m)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	m.add_child(vbox)

	var head := _make_label("KASA DEFTERİ — HOŞ GELDİN", 21, Color("#4f331f"), true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(head)

	offline_body_label = _make_label("", 15, Color("#5e4631"))
	offline_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	offline_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offline_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(offline_body_label)

	var ok_btn := _make_button("KAZANCI TOPLA", 16, Color("#52734d"), Color("#3b5737"), Color("#fff8e8"))
	ok_btn.custom_minimum_size = Vector2(0, 52)
	ok_btn.pressed.connect(func(): offline_overlay.visible = false)
	vbox.add_child(ok_btn)

func _build_settings_modal() -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.color = Color(0.12, 0.08, 0.05, 0.65)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.visible = false
	add_child(settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 420)
	card.add_theme_stylebox_override("panel", _box_style(Color("#fbf3e1"), Color("#7c5032"), 18))
	center.add_child(card)

	var m := _margin(22, 20, 22, 20)
	card.add_child(m)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	m.add_child(vbox)

	var head := _make_label("AYARLAR & İŞLETME DEFTERİ", 20, Color("#4f331f"), true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(head)

	settings_stats_label = _make_label("", 14, Color("#5e4631"))
	settings_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(settings_stats_label)

	settings_sfx_btn = _make_button("SES EFEKTLERİ: AÇIK", 14, Color("#e4cfa3"), Color("#b89c6b"), Color("#4f331f"))
	settings_sfx_btn.custom_minimum_size = Vector2(0, 44)
	settings_sfx_btn.pressed.connect(func():
		economy.muted = sound_manager.toggle_mute()
		economy.save_game()
		_update_settings_labels()
	)
	vbox.add_child(settings_sfx_btn)

	settings_music_btn = _make_button("KÖY MÜZİĞİ: AÇIK", 14, Color("#e4cfa3"), Color("#b89c6b"), Color("#4f331f"))
	settings_music_btn.custom_minimum_size = Vector2(0, 44)
	settings_music_btn.pressed.connect(func():
		economy.music_muted = sound_manager.toggle_music()
		economy.save_game()
		_update_settings_labels()
	)
	vbox.add_child(settings_music_btn)

	settings_reset_btn = _make_button("İLERLEMEYİ SIFIRLA", 14, Color("#d98b7c"), Color("#9c3e2e"), Color("#fff8e8"))
	settings_reset_btn.custom_minimum_size = Vector2(0, 44)
	settings_reset_btn.pressed.connect(func():
		if not reset_confirm_step:
			reset_confirm_step = true
			settings_reset_btn.text = "EMİN MİSİN? TEKRAR DOKUN (SIFIRLANIR)"
		else:
			reset_confirm_step = false
			economy.reset_all_progress()
			settings_overlay.visible = false
	)
	vbox.add_child(settings_reset_btn)

	var close_btn := _make_button("KAPAT", 15, Color("#52734d"), Color("#3b5737"), Color("#fff8e8"))
	close_btn.custom_minimum_size = Vector2(0, 46)
	close_btn.pressed.connect(func():
		reset_confirm_step = false
		settings_overlay.visible = false
	)
	vbox.add_child(close_btn)

func _build_management_panel() -> void:
	management_overlay = ColorRect.new()
	management_overlay.color = Color(0.10, 0.07, 0.04, 0.64)
	management_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	management_overlay.visible = false
	add_child(management_overlay)

	management_panel = PanelContainer.new()
	management_panel.anchor_left = 0.025
	management_panel.anchor_right = 0.975
	management_panel.anchor_top = 0.385
	management_panel.anchor_bottom = 0.95
	management_panel.add_theme_stylebox_override(
		"panel",
		_box_style(Color("#f0e2c5"), Color("#c59b58"), 12)
	)
	management_overlay.add_child(management_panel)

	var panel_margin := _margin(12, 10, 12, 12)
	management_panel.add_child(panel_margin)
	var panel_vbox := VBoxContainer.new()
	panel_vbox.add_theme_constant_override("separation", 8)
	panel_margin.add_child(panel_vbox)

	var panel_header := HBoxContainer.new()
	panel_vbox.add_child(panel_header)
	var panel_title := _make_label("DÜKKÂN YÖNETİMİ", 17, Color("#4f331f"), true)
	panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_header.add_child(panel_title)

	var close_btn := _make_button("KAPAT", 11, Color("#68472d"), Color("#b79255"), Color("#fff1c8"))
	close_btn.custom_minimum_size = Vector2(76, 42)
	close_btn.pressed.connect(func(): management_overlay.visible = false)
	panel_header.add_child(close_btn)

	var panel_tabs := HBoxContainer.new()
	panel_tabs.add_theme_constant_override("separation", 5)
	panel_vbox.add_child(panel_tabs)
	var panel_tab_titles: Array[String] = ["STOK", "GELİŞTİR", "EKİP", "KÖY"]
	for i in range(panel_tab_titles.size()):
		var btn := _make_button(panel_tab_titles[i], 11, Color("#68472d"), Color("#b79255"), Color("#f6e5c1"))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 44)
		btn.pressed.connect(_select_tab.bind(i))
		panel_tabs.add_child(btn)
		panel_tab_buttons.append(btn)

	var content_panel := PanelContainer.new()
	content_panel.add_theme_stylebox_override("panel", _box_style(Color("#fffaf0"), Color("#d0b98e"), 8))
	content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_vbox.add_child(content_panel)

	var content_margin := _margin(8, 8, 8, 8)
	content_panel.add_child(content_margin)
	var content_holder := Control.new()
	content_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.add_child(content_holder)

	for i in range(4):
		var sc := ScrollContainer.new()
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.visible = (i == 0)
		content_holder.add_child(sc)
		tab_scrolls.append(sc)

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", 8)
		sc.add_child(vbox)

		if i == 0:
			stock_list_box = vbox
		elif i == 1:
			upgrade_list_box = vbox
		elif i == 2:
			staff_list_box = vbox
		else:
			village_list_box = vbox

func _build_stage_modal() -> void:
	stage_overlay = ColorRect.new()
	stage_overlay.color = Color(0.10, 0.07, 0.04, 0.78)
	stage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_overlay.visible = false
	add_child(stage_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 400)
	card.add_theme_stylebox_override("panel", _box_style(Color("#fbf3e1"), Color("#d0a45f"), 18))
	center.add_child(card)

	var m := _margin(22, 20, 22, 20)
	card.add_child(m)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	m.add_child(vbox)

	var eyebrow := _make_label("YENİ BİR DÖNEM BAŞLIYOR", 12, Color("#98703b"), true)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(eyebrow)

	stage_title_label = _make_label("", 23, Color("#4f331f"), true)
	stage_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(stage_title_label)

	stage_body_label = _make_label("", 14, Color("#5e4631"))
	stage_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(stage_body_label)

	var continue_btn := _make_button("DÜKKÂNA DÖN", 15, Color("#52734d"), Color("#3b5737"), Color("#fff8e8"))
	continue_btn.custom_minimum_size = Vector2(0, 50)
	continue_btn.pressed.connect(func(): stage_overlay.visible = false)
	vbox.add_child(continue_btn)

func _build_business_purchase_modal() -> void:
	business_purchase_overlay = ColorRect.new()
	business_purchase_overlay.color = Color(0.10, 0.07, 0.04, 0.78)
	business_purchase_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	business_purchase_overlay.visible = false
	add_child(business_purchase_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	business_purchase_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 340)
	card.add_theme_stylebox_override("panel", _box_style(Color("#fbf3e1"), Color("#d0a45f"), 18))
	center.add_child(card)

	var margin := _margin(22, 20, 22, 20)
	card.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := _make_label("KÖY KAHVESİ", 23, Color("#4f331f"), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	business_purchase_title_label = title

	business_purchase_body_label = _make_label("", 15, Color("#5e4631"))
	business_purchase_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	business_purchase_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	business_purchase_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	business_purchase_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(business_purchase_body_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	vbox.add_child(actions)

	var cancel_button := _make_button("VAZGEÇ", 14, Color("#e6d6b5"), Color("#b89c6b"), Color("#4f331f"))
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_button.custom_minimum_size = Vector2(0, 50)
	cancel_button.pressed.connect(func(): business_purchase_overlay.visible = false)
	actions.add_child(cancel_button)

	business_purchase_button = _make_button("SATIN AL", 14, Color("#52734d"), Color("#3b5737"), Color("#fff8e8"))
	business_purchase_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	business_purchase_button.custom_minimum_size = Vector2(0, 50)
	business_purchase_button.pressed.connect(_purchase_village_business)
	actions.add_child(business_purchase_button)

func _open_settings_modal() -> void:
	reset_confirm_step = false
	_update_settings_labels()
	settings_overlay.visible = true

func _open_management_tab(idx: int) -> void:
	management_overlay.visible = true
	_select_tab(idx)

func _update_settings_labels() -> void:
	if settings_sfx_btn == null:
		return
	settings_sfx_btn.text = "SES EFEKTLERİ: KAPALI" if economy.muted else "SES EFEKTLERİ: AÇIK"
	settings_music_btn.text = "KÖY MÜZİĞİ: KAPALI" if economy.music_muted else "KÖY MÜZİĞİ: AÇIK"
	settings_reset_btn.text = "İLERLEMEYİ SIFIRLA"
	settings_stats_label.text = "Toplam Ciro: ₺%s  ·  Toplam Satış: %s
Tahsil Edilen Veresiye: %s  ·  Tamamlanan Görev: %s
Kooperatif Yıldızı: %s (Gelir Çarpanı: %.2fx)  ·  Sürüm 1.0" % [
		_fmt(economy.lifetime_earnings),
		economy.total_sales,
		economy.veresiye_collected,
		economy.quests_completed,
		economy.prestige_stars,
		economy.get_prestige_multiplier()
	]

func _show_offline_modal(summary: Dictionary) -> void:
	var secs: int = int(summary["away_seconds"])
	var mins: int = int(secs / 60)
	var hrs: int = int(mins / 60)
	var rem_m: int = mins % 60
	var time_str: String = "%s saat %s dk" % [hrs, rem_m] if hrs > 0 else "%s dakika" % mins
	var business_lines: PackedStringArray = []
	var business_income_by_id: Dictionary = summary.get("business_income_by_id", {})
	for business_id_variant in business_income_by_id:
		var business_id: String = str(business_id_variant)
		var business_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(business_id, {})
		if business_def.is_empty():
			continue
		business_lines.append("\n%s kasasında ₺%s birikti; haritadan toplayabilirsin." % [
			business_def["name"],
			_fmt(int(business_income_by_id[business_id]))
		])
	var business_income_text: String = "".join(business_lines)
	if business_income_text.is_empty() and int(summary.get("business_income", 0)) > 0:
		business_income_text = "\nİşletme kasalarında ayrıca gelir birikti; haritadan toplayabilirsin."
	offline_body_label.text = "Yokluğunda (%s) işletmelerin çalışmaya devam etti.

Bakkal %s ürün sattı ve ₺%s kazandı.%s" % [
		time_str,
		summary["sales"],
		_fmt(int(summary["earnings"])),
		business_income_text
	]
	offline_overlay.visible = true

func _select_tab(idx: int) -> void:
	active_tab = idx
	for i in range(tab_scrolls.size()):
		tab_scrolls[i].visible = (i == idx)
		var is_sel: bool = (i == idx)
		var bg: Color = Color("#54734a") if is_sel else Color("#68472d")
		var fg: Color = Color("#fff8e8") if is_sel else Color("#f2dfb6")
		panel_tab_buttons[i].add_theme_stylebox_override("normal", _box_style(bg, Color("#b79255"), 8))
		panel_tab_buttons[i].add_theme_color_override("font_color", fg)
	_refresh_ui()

func _refresh_ui() -> void:
	if money_label == null:
		return
	money_label.text = "₺%s" % _fmt(economy.cash)
	if village_map != null:
		village_map.set_cash_text(money_label.text)
		village_map.set_shop_level(economy.shop_level)
		_refresh_business_map_state()
	if cafe_scene != null:
		cafe_scene.set_wallet_text(money_label.text)
		cafe_scene.set_stage_info(
			economy.get_cafe_stage_definition(),
			"₺%s" % _fmt(economy.get_cafe_stage_upgrade_cost()),
			economy.can_upgrade_cafe_stage()
		)
	if bakery_scene != null:
		bakery_scene.refresh_from_economy(economy, money_label.text)
	var star_suffix: String = "  ★%s" % economy.prestige_stars if economy.prestige_stars > 0 else ""
	var stage_index: int = GameCatalog.get_shop_stage_index(economy.shop_level)
	level_label.text = "AŞAMA %s  ·  SV. %s/%s%s" % [
		stage_index,
		economy.shop_level,
		EconomyManager.MAX_SHOP_LEVEL,
		star_suffix
	]
	next_unlock_label.text = GameCatalog.get_next_unlock_summary(economy.shop_level)
	stats_label.text = "Satış: %s  ·  Hız: %.1fs  ·  Çarpan: %.2fx" % [
		economy.total_sales,
		economy.get_customer_spawn_interval(),
		economy.get_prestige_multiplier()
	]

	if economy.is_max_shop_level():
		shop_progress_bar.value = 100.0
	else:
		var next_cost: float = maxf(1.0, float(economy.get_shop_upgrade_cost()))
		shop_progress_bar.value = clampf((float(economy.cash) / next_cost) * 100.0, 0.0, 100.0)

	tab_buttons[0].text = "STOK !" if economy.has_any_empty_unlocked_shelf() else "STOK"
	tab_buttons[1].text = "GELİŞTİR"
	tab_buttons[2].text = "EKİP !" if economy.has_ready_veresiye() else "EKİP"
	var quest_done: bool = (not economy.active_quest.is_empty() and int(economy.active_quest["progress"]) >= int(economy.active_quest["target"]))
	tab_buttons[3].text = "KÖY !" if quest_done else "KÖY"

	if active_tab == 0:
		_rebuild_stock_tab()
	elif active_tab == 1:
		_rebuild_upgrade_tab()
	elif active_tab == 2:
		_rebuild_staff_and_veresiye_tab()
	else:
		_rebuild_village_tab()

func _rebuild_stock_tab() -> void:
	var prev_scroll: int = tab_scrolls[0].scroll_vertical
	_clear_children(stock_list_box)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 5)
	stock_list_box.add_child(filter_row)

	var cats: Array[Dictionary] = [
		{"id": "all", "label": "Tümü"},
		{"id": "gida", "label": "Fırın/Raf"},
		{"id": "soguk", "label": "Dolap/Manav"},
		{"id": "sarkuteri", "label": "Şarküteri"},
		{"id": "erzak", "label": "Erzak/Diğer"}
	]
	for cat in cats:
		var cid: String = str(cat["id"])
		var is_active: bool = (active_category == cid)
		var fbtn := _make_button(
			str(cat["label"]),
			11,
			Color("#6e8c64") if is_active else Color("#e6d6b5"),
			Color("#4c6848"),
			Color("#fff8e8") if is_active else Color("#4f331f")
		)
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fbtn.custom_minimum_size = Vector2(0, 32)
		fbtn.pressed.connect(func():
			active_category = cid
			tab_scrolls[0].scroll_vertical = 0
			_rebuild_stock_tab()
		)
		filter_row.add_child(fbtn)

	var disc_pct: int = int(round(economy.get_restock_discount_ratio() * 100.0))
	var bulk_label: String = "TÜM EKSİK RAFLARI DOLDUR" if disc_pct == 0 else "TÜM EKSİK RAFLARI DOLDUR (-%%%s İNDİRİMLİ)" % disc_pct
	var bulk_btn := _make_button(bulk_label, 12, Color("#56784f"), Color("#3e5938"), Color("#fff8e8"))
	bulk_btn.custom_minimum_size = Vector2(0, 38)
	bulk_btn.pressed.connect(func():
		if economy.restock_all_affordable() > 0:
			sound_manager.play("restock")
			economy.save_game()
	)
	stock_list_box.add_child(bulk_btn)

	for i in range(economy.products.size()):
		var prod: Dictionary = economy.products[i]
		if active_category != "all" and str(prod.get("category", "")) != active_category:
			continue

		var unlocked: bool = economy.is_product_unlocked(prod)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box_style(
			Color("#fffdf7") if unlocked else Color("#ebe2cf"),
			Color("#d8c6a3"),
			10
		))
		stock_list_box.add_child(card)

		var m := _margin(10, 7, 10, 7)
		card.add_child(m)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		m.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(34, 34)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_path: String = str(prod["icon"])
		if ResourceLoader.exists(icon_path):
			icon_rect.texture = load(icon_path)
		row.add_child(icon_rect)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		if not unlocked:
			info.add_child(_make_label("%s (Kilitli)" % prod["name"], 14, Color("#8c7b65"), true))
			info.add_child(_make_label("Dükkân Sv. %s olduğunda açılır" % prod["unlock_shop_level"], 11, Color("#9e8d75")))
			continue

		var stock: int = int(prod["stock"])
		var cap: int = GameCatalog.get_product_capacity(prod, economy.shop_level)
		var price: int = GameCatalog.get_product_price(prod)
		var title_col: Color = Color("#b8392b") if stock == 0 else Color("#4f331f")
		var stock_suffix: String = " [BİTTİ!]" if stock == 0 else ""
		info.add_child(_make_label("%s (₺%s)%s" % [prod["name"], price, stock_suffix], 14, title_col, true))

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = float(cap)
		bar.value = float(stock)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.add_theme_stylebox_override("background", _box_style(Color("#e6dbc3"), Color("#d2c2a3"), 5))
		bar.add_theme_stylebox_override("fill", _box_style(
			Color("#c94a38") if stock == 0 else Color("#6b945e"),
			Color("#527547"),
			5
		))
		info.add_child(bar)
		info.add_child(_make_label("Stok: %s / %s" % [stock, cap], 11, Color("#6e5840")))

		var cost: int = economy.get_discounted_restock_cost(prod)
		var buy_btn := _make_button("Al ×%s
₺%s" % [prod["pack_size"], cost], 11, Color("#e8d3a3"), Color("#bfa574"), Color("#4a301c"))
		buy_btn.custom_minimum_size = Vector2(90, 44)
		buy_btn.disabled = (economy.cash < cost or stock >= cap)
		buy_btn.pressed.connect(func():
			if economy.restock_product(i):
				sound_manager.play("restock")
				economy.save_game()
		)
		row.add_child(buy_btn)

		var full_btn := _make_button("Full
Doldur", 11, Color("#d4e2c8"), Color("#8ca67c"), Color("#2f4729"))
		full_btn.custom_minimum_size = Vector2(72, 44)
		full_btn.disabled = (economy.cash < cost or stock >= cap)
		full_btn.pressed.connect(func():
			if economy.restock_product_full(i) > 0:
				sound_manager.play("restock")
				economy.save_game()
		)
		row.add_child(full_btn)

	tab_scrolls[0].set_deferred("scroll_vertical", prev_scroll)

func _rebuild_upgrade_tab() -> void:
	var prev_scroll: int = tab_scrolls[1].scroll_vertical
	_clear_children(upgrade_list_box)

	var shop_card := PanelContainer.new()
	shop_card.add_theme_stylebox_override("panel", _box_style(Color("#f4e6c8"), Color("#b8955c"), 12))
	upgrade_list_box.add_child(shop_card)
	var sm := _margin(12, 10, 12, 10)
	shop_card.add_child(sm)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	sm.add_child(srow)

	var sinfo := VBoxContainer.new()
	sinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(sinfo)
	var stage_def: Dictionary = GameCatalog.get_shop_stage_definition(economy.shop_level)
	var stage_index: int = int(stage_def["stage"])
	var stage_start: int = int(stage_def["min_level"])
	var stage_end: int = int(stage_def["max_level"])
	var stage_level: int = economy.shop_level - stage_start + 1
	var stage_levels: int = stage_end - stage_start + 1
	sinfo.add_child(_make_label("AŞAMA %s/5 · %s" % [stage_index, str(stage_def["title"]).to_upper()], 14, Color("#4f331f"), true))
	sinfo.add_child(_make_label("Seviye %s–%s · Bu aşamada %s/%s" % [
		stage_start,
		stage_end,
		stage_level,
		stage_levels
	], 11, Color("#6e5840")))

	var stage_progress := ProgressBar.new()
	stage_progress.min_value = 0.0
	stage_progress.max_value = 100.0
	stage_progress.value = float(stage_level) / float(stage_levels) * 100.0
	stage_progress.show_percentage = false
	stage_progress.custom_minimum_size = Vector2(0, 7)
	stage_progress.add_theme_stylebox_override("background", _box_style(Color("#e6dbc3"), Color("#d2c2a3"), 5))
	stage_progress.add_theme_stylebox_override("fill", _box_style(Color("#6b945e"), Color("#527547"), 5))
	sinfo.add_child(stage_progress)
	sinfo.add_child(_make_label(str(stage_def["description"]), 10, Color("#6e5840")))

	var shop_btn := _make_button("", 12, Color("#a35f39"), Color("#7c4425"), Color("#fff8e8"))
	shop_btn.custom_minimum_size = Vector2(126, 48)
	if economy.is_max_shop_level():
		shop_btn.text = "MAKSİMUM"
		shop_btn.disabled = true
		sinfo.add_child(_make_label("Tüm seviyeler tamamlandı.", 11, Color("#6e5840")))
	else:
		var scost: int = economy.get_shop_upgrade_cost()
		shop_btn.text = "YÜKSELT
₺%s" % _fmt(scost)
		shop_btn.disabled = economy.cash < scost
		sinfo.add_child(_make_label("Sonraki seviye için gereken: ₺%s" % _fmt(scost), 11, Color("#6e5840")))
	shop_btn.pressed.connect(func():
		if economy.upgrade_shop():
			sound_manager.play("upgrade")
			economy.save_game()
	)
	srow.add_child(shop_btn)

	for i in range(economy.products.size()):
		var prod: Dictionary = economy.products[i]
		if not economy.is_product_unlocked(prod):
			continue
		var lvl: int = int(prod.get("level", 1))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box_style(Color("#fffdf7"), Color("#d8c6a3"), 10))
		upgrade_list_box.add_child(card)
		var m := _margin(10, 8, 10, 8)
		card.add_child(m)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		m.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(30, 30)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_path: String = str(prod["icon"])
		if ResourceLoader.exists(icon_path):
			icon_rect.texture = load(icon_path)
		row.add_child(icon_rect)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(_make_label("%s · Sv.%s/%s" % [prod["name"], lvl, EconomyManager.MAX_PRODUCT_LEVEL], 14, Color("#4f331f"), true))
		info.add_child(_make_label("Fiyat: ₺%s (+₺%s)  ·  Kapasite: %s (+%s)" % [
			GameCatalog.get_product_price(prod),
			prod["price_step"],
			GameCatalog.get_product_capacity(prod, economy.shop_level),
			prod["capacity_step"]
		], 11, Color("#6e5840")))

		var up_btn := _make_button("", 11, Color("#e8d3a3"), Color("#bfa574"), Color("#4a301c"))
		up_btn.custom_minimum_size = Vector2(114, 44)
		if lvl >= EconomyManager.MAX_PRODUCT_LEVEL:
			up_btn.text = "SON SEVİYE"
			up_btn.disabled = true
		else:
			var ucost: int = GameCatalog.get_product_upgrade_cost(prod)
			up_btn.text = "Geliştir
₺%s" % _fmt(ucost)
			up_btn.disabled = economy.cash < ucost
		up_btn.pressed.connect(func():
			if economy.upgrade_product_shelf(i):
				sound_manager.play("upgrade")
				economy.save_game()
		)
		row.add_child(up_btn)

	tab_scrolls[1].set_deferred("scroll_vertical", prev_scroll)

func _rebuild_staff_and_veresiye_tab() -> void:
	var prev_scroll: int = tab_scrolls[2].scroll_vertical
	_clear_children(staff_list_box)

	staff_list_box.add_child(_make_label("DÜKKÂN ÇALIŞAN EKİBİ", 14, Color("#4f331f"), true))
	for sdef in GameCatalog.STAFF_DEFS:
		var sid: String = str(sdef["id"])
		var unlocked: bool = economy.shop_level >= int(sdef["unlock_shop_level"])
		var cur_lvl: int = int(economy.staff_levels.get(sid, 0))
		var max_lvl: int = int(sdef["max_level"])

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box_style(
			Color("#fffdf7") if unlocked else Color("#ebe2cf"),
			Color("#d8c6a3"),
			10
		))
		staff_list_box.add_child(card)
		var m := _margin(10, 8, 10, 8)
		card.add_child(m)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		m.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if not unlocked:
			info.add_child(_make_label("%s (Kilitli)" % sdef["name"], 14, Color("#8c7b65"), true))
			info.add_child(_make_label("Dükkân Sv. %s olduğunda işe alınabilir." % sdef["unlock_shop_level"], 11, Color("#9e8d75")))
			continue

		var status_tag: String = "İşe Alınmadı" if cur_lvl == 0 else "Sv.%s / %s" % [cur_lvl, max_lvl]
		info.add_child(_make_label("%s (%s)" % [sdef["name"], status_tag], 14, Color("#4f331f"), true))
		info.add_child(_make_label(str(sdef["desc"]), 11, Color("#6e5840")))

		var sbtn := _make_button("", 11, Color("#56784f"), Color("#3e5938"), Color("#fff8e8"))
		sbtn.custom_minimum_size = Vector2(114, 44)
		if cur_lvl >= max_lvl:
			sbtn.text = "USTA"
			sbtn.disabled = true
		else:
			var scost: int = GameCatalog.get_staff_upgrade_cost(sdef, cur_lvl)
			sbtn.text = ("İşe Al
₺%s" if cur_lvl == 0 else "Eğit
₺%s") % _fmt(scost)
			sbtn.disabled = economy.cash < scost
		sbtn.pressed.connect(func():
			if economy.upgrade_staff(sid):
				sound_manager.play("upgrade")
				economy.save_game()
		)
		row.add_child(sbtn)

	var ver_header := HBoxContainer.new()
	staff_list_box.add_child(ver_header)
	var vtitle := _make_label("VERESİYE DEFTERİ (+%30 KÂR PAYI)", 14, Color("#4f331f"), true)
	vtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver_header.add_child(vtitle)

	if economy.has_ready_veresiye():
		var call_btn := _make_button("TÜMÜNÜ TAHSİL ET", 11, Color("#56784f"), Color("#3e5938"), Color("#fff8e8"))
		call_btn.custom_minimum_size = Vector2(142, 32)
		call_btn.pressed.connect(func():
			if economy.collect_all_ready_veresiye() > 0:
				sound_manager.play("cash")
				economy.save_game()
		)
		ver_header.add_child(call_btn)

	if economy.veresiye_entries.is_empty():
		staff_list_box.add_child(_make_label("Defterde bekleyen veresiye borcu yok. Müşteriler alışveriş yaptıkça yazdırır.", 12, Color("#7a6349")))
	else:
		for idx in range(economy.veresiye_entries.size()):
			var entry: Dictionary = economy.veresiye_entries[idx]
			var rem: float = float(entry["remaining"])
			var ready: bool = rem <= 0.0
			var vcard := PanelContainer.new()
			vcard.add_theme_stylebox_override("panel", _box_style(
				Color("#eaf5e6") if ready else Color("#fffdf7"),
				Color("#6b945e") if ready else Color("#d8c6a3"),
				10
			))
			staff_list_box.add_child(vcard)
			var vm := _margin(10, 8, 10, 8)
			vcard.add_child(vm)
			var vrow := HBoxContainer.new()
			vm.add_child(vrow)

			var vinfo := VBoxContainer.new()
			vinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vrow.add_child(vinfo)
			vinfo.add_child(_make_label("%s — %s" % [entry["customer"], entry["product"]], 13, Color("#4f331f"), true))
			vinfo.add_child(_make_label("Alacak: ₺%s  ·  %s" % [
				entry["amount"],
				"Vadesi geldi!" if ready else "Ödemeye %ds kaldı" % int(ceil(rem))
			], 11, Color("#3e5938") if ready else Color("#6e5840")))

			var cbtn := _make_button("Tahsil Et
₺%s" % entry["amount"], 11, Color("#56784f"), Color("#3e5938"), Color("#fff8e8"))
			cbtn.custom_minimum_size = Vector2(104, 42)
			cbtn.disabled = not ready
			cbtn.pressed.connect(func():
				if economy.collect_veresiye(idx):
					sound_manager.play("cash")
					economy.save_game()
			)
			vrow.add_child(cbtn)

	tab_scrolls[2].set_deferred("scroll_vertical", prev_scroll)

func _rebuild_village_tab() -> void:
	var prev_scroll: int = tab_scrolls[3].scroll_vertical
	_clear_children(village_list_box)

	if not economy.active_quest.is_empty():
		var q: Dictionary = economy.active_quest
		var prog: int = int(q["progress"])
		var targ: int = int(q["target"])
		var done: bool = prog >= targ
		var qcard := PanelContainer.new()
		qcard.add_theme_stylebox_override("panel", _box_style(Color("#f4e6c8"), Color("#b8955c"), 12))
		village_list_box.add_child(qcard)
		var qm := _margin(10, 8, 10, 8)
		qcard.add_child(qm)
		var qrow := HBoxContainer.new()
		qm.add_child(qrow)

		var qinfo := VBoxContainer.new()
		qinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qrow.add_child(qinfo)
		qinfo.add_child(_make_label("KÖY SİPARİŞ GÖREVİ", 11, Color("#8c5832"), true))
		qinfo.add_child(_make_label("%s (%s / %s)" % [q["title"], prog, targ], 14, Color("#4f331f"), true))
		qinfo.add_child(_make_label("Ödül: +₺%s" % _fmt(int(q["reward"])), 12, Color("#3e5938")))

		var qbtn := _make_button("Ödülü Al
₺%s" % _fmt(int(q["reward"])), 11, Color("#56784f"), Color("#3e5938"), Color("#fff8e8"))
		qbtn.custom_minimum_size = Vector2(106, 44)
		qbtn.disabled = not done
		qbtn.pressed.connect(func():
			if economy.claim_quest_reward():
				sound_manager.play("upgrade")
				economy.save_game()
		)
		qrow.add_child(qbtn)

	var pcard := PanelContainer.new()
	pcard.add_theme_stylebox_override("panel", _box_style(Color("#e8eef4"), Color("#6b8299"), 12))
	village_list_box.add_child(pcard)
	var pm := _margin(10, 8, 10, 8)
	pcard.add_child(pm)
	var prow := HBoxContainer.new()
	pm.add_child(prow)

	var pinfo := VBoxContainer.new()
	pinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pinfo)
	pinfo.add_child(_make_label("KOOPERATİF ŞUBESİ (PRESTİJ · ★%s)" % economy.prestige_stars, 13, Color("#2f455c"), true))
	if economy.can_prestige():
		pinfo.add_child(_make_label("Yeni köyde şube açarak +%s Yıldız kazan (Her yıldız kalıcı +%%15 gelir!)." % economy.get_pending_prestige_stars(), 11, Color("#425a73")))
	else:
		pinfo.add_child(_make_label("Dükkân Sv.%s olduğunda yeni köyde şube açabilirsin." % EconomyManager.PRESTIGE_MIN_SHOP_LEVEL, 11, Color("#425a73")))

	var pbtn := _make_button("Şube Aç
+%s ★" % economy.get_pending_prestige_stars(), 11, Color("#466e96"), Color("#2f4e6e"), Color("#fff8e8"))
	pbtn.custom_minimum_size = Vector2(106, 44)
	pbtn.disabled = not economy.can_prestige()
	pbtn.pressed.connect(func():
		if economy.perform_prestige():
			sound_manager.play("upgrade")
	)
	prow.add_child(pbtn)

	village_list_box.add_child(_make_label("BAŞARIMLAR (%s / %s)" % [economy.unlocked_achievements.size(), GameCatalog.ACHIEVEMENT_DEFS.size()], 14, Color("#4f331f"), true))
	for ach in GameCatalog.ACHIEVEMENT_DEFS:
		var aid: String = str(ach["id"])
		var is_done: bool = economy.unlocked_achievements.has(aid)
		var acard := PanelContainer.new()
		acard.add_theme_stylebox_override("panel", _box_style(
			Color("#eaf5e6") if is_done else Color("#fffdf7"),
			Color("#6b945e") if is_done else Color("#d8c6a3"),
			9
		))
		village_list_box.add_child(acard)
		var am := _margin(10, 6, 10, 6)
		acard.add_child(am)
		var arow := HBoxContainer.new()
		am.add_child(arow)

		var ainfo := VBoxContainer.new()
		ainfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		arow.add_child(ainfo)
		ainfo.add_child(_make_label("%s%s" % ["[TAMAM] " if is_done else "", ach["name"]], 13, Color("#2f4729") if is_done else Color("#4f331f"), true))
		ainfo.add_child(_make_label(str(ach["desc"]), 11, Color("#6e5840")))

		var rlbl := _make_label("+₺%s" % _fmt(int(ach["reward"])), 12, Color("#3e5938"), true)
		arow.add_child(rlbl)

	village_list_box.add_child(_make_label("KÖY MÜŞTERİLERİ (10 KARAKTER)", 14, Color("#4f331f"), true))
	for cdef in GameCatalog.CUSTOMER_TYPES:
		var unlocked: bool = economy.shop_level >= int(cdef["unlock_shop_level"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box_style(
			Color("#fffdf7") if unlocked else Color("#ebe2cf"),
			Color("#d8c6a3"),
			10
		))
		village_list_box.add_child(card)
		var m := _margin(10, 7, 10, 7)
		card.add_child(m)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		m.add_child(row)

		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(34, 46)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var sp: String = str(cdef["sprite"])
		if ResourceLoader.exists(sp):
			tex_rect.texture = load(sp)
		row.add_child(tex_rect)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if unlocked:
			info.add_child(_make_label(str(cdef["name"]), 14, Color("#4f331f"), true))
			info.add_child(_make_label(str(cdef["desc"]), 11, Color("#6e5840")))
		else:
			info.add_child(_make_label("%s (Kilitli)" % cdef["name"], 14, Color("#8c7b65"), true))
			info.add_child(_make_label("Dükkân Sv. %s olduğunda köyden gelmeye başlar." % cdef["unlock_shop_level"], 11, Color("#9e8d75")))

	tab_scrolls[3].set_deferred("scroll_vertical", prev_scroll)

func _on_status_updated(msg: String) -> void:
	if status_label != null:
		status_label.text = msg

func _on_shop_upgraded(_new_lvl: int) -> void:
	_refresh_ui()

func _on_shop_stage_changed(stage_index: int, new_level: int) -> void:
	var stage_def: Dictionary = GameCatalog.get_shop_stage_definition(new_level)
	var stage_start: int = int(stage_def["min_level"])
	var stage_end: int = int(stage_def["max_level"])
	var products_unlocked: Array[String] = []
	for product_def in GameCatalog.PRODUCT_DEFS:
		var unlock_level: int = int(product_def["unlock_shop_level"])
		if unlock_level >= stage_start and unlock_level <= stage_end:
			products_unlocked.append(str(product_def["name"]))

	var capacity_bonus: int = int(round((float(stage_def["capacity_multiplier"]) - 1.0) * 100.0))
	stage_title_label.text = "AŞAMA %s AÇILDI\n%s" % [stage_index, str(stage_def["title"]).to_upper()]
	stage_body_label.text = "%s\n\nBu aşamaya kadarki raf kapasitesi +%%%s.\nMüşteri kapasitesi: %s\nYeni ürünler: %s" % [
		str(stage_def["description"]),
		capacity_bonus,
		economy.get_max_concurrent_customers(),
		", ".join(products_unlocked) if not products_unlocked.is_empty() else "Yeni reyonlar ve ürünler"
	]
	stage_overlay.modulate.a = 0.0
	stage_overlay.visible = true
	create_tween().tween_property(stage_overlay, "modulate:a", 1.0, 0.22)

func _on_village_business_selected(business_id: String) -> void:
	if business_id == "bakkal":
		_show_shop_screen()
	elif business_id == CAFE_BUSINESS_ID and economy.is_business_owned(business_id):
		_show_cafe_screen()
	elif business_id == BAKERY_BUSINESS_ID and economy.is_business_owned(business_id):
		_show_bakery_screen()

func _show_village_map() -> void:
	root_margin.visible = false
	map_return_button.visible = false
	cafe_scene.visible = false
	bakery_scene.visible = false
	village_map.set_shop_level(economy.shop_level)
	_refresh_business_map_state()
	village_map.visible = true

func _show_shop_screen() -> void:
	village_map.visible = false
	cafe_scene.visible = false
	bakery_scene.visible = false
	root_margin.visible = true
	map_return_button.visible = true

func _show_cafe_screen() -> void:
	village_map.visible = false
	root_margin.visible = false
	map_return_button.visible = false
	bakery_scene.visible = false
	cafe_scene.set_wallet_text("₺%s" % _fmt(economy.cash))
	cafe_scene.visible = true

func _show_bakery_screen() -> void:
	village_map.visible = false
	root_margin.visible = false
	map_return_button.visible = false
	cafe_scene.visible = false
	bakery_scene.refresh_from_economy(economy, "₺%s" % _fmt(economy.cash))
	bakery_scene.visible = true

func _on_cafe_stage_upgrade_requested() -> void:
	if not economy.upgrade_cafe_stage():
		return
	cafe_scene.show_stage_upgrade_feedback(economy.get_cafe_stage_definition())
	sound_manager.play("upgrade")
	economy.save_game()

func _on_bakery_stage_upgrade_requested() -> void:
	if not economy.upgrade_bakery_stage():
		return
	bakery_scene.show_stage_upgrade_feedback(economy.get_bakery_stage_definition())
	sound_manager.play("upgrade")
	economy.save_game()

func _refresh_business_map_state() -> void:
	if village_map == null or economy == null:
		return
	village_map.set_cafe_state(
		economy.shop_level,
		economy.is_business_owned(CAFE_BUSINESS_ID),
		economy.get_business_banked_cash(CAFE_BUSINESS_ID),
		economy.cafe_stage
	)
	village_map.set_bakery_state(
		economy.is_business_owned(BAKERY_BUSINESS_ID),
		economy.get_business_banked_cash(BAKERY_BUSINESS_ID),
		economy.bakery_stage
	)

func _on_village_business_purchase_requested(business_id: String) -> void:
	var business_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(business_id, {})
	if business_def.is_empty():
		return
	pending_business_purchase_id = business_id
	business_purchase_title_label.text = str(business_def["name"]).to_upper()
	var cost: int = economy.get_business_purchase_cost(business_id)
	var income_per_hour: int = int(business_def["income_per_hour"])
	var bank_cap: int = income_per_hour * int(business_def["bank_cap_hours"])
	var can_afford: bool = economy.cash >= cost
	var affordability_text: String = (
		"Bu satın alma için paran yeterli."
		if can_afford
		else "Cüzdanında ₺%s daha gerekiyor." % _fmt(cost - economy.cash)
	)
	var purchase_description: String = (
		"Satın alındığında kahvehane geliri haritada birikir."
		if business_id == CAFE_BUSINESS_ID
		else "Satın alındığında ekmek üretip satabilir, ayrıca fırın kasasında gelir biriktirebilirsin."
	)
	business_purchase_body_label.text = "%s\n\nSatın alma bedeli: ₺%s\nSaatlik birikim: ₺%s\nKasa sınırı: ₺%s (8 saat)\n\n%s" % [
		purchase_description,
		_fmt(cost),
		_fmt(income_per_hour),
		_fmt(bank_cap),
		affordability_text
	]
	business_purchase_button.disabled = not economy.can_purchase_business(business_id)
	business_purchase_overlay.visible = true

func _purchase_village_business() -> void:
	if pending_business_purchase_id.is_empty() or not economy.purchase_business(pending_business_purchase_id):
		_refresh_ui()
		return
	sound_manager.play("upgrade")
	economy.save_game()
	business_purchase_overlay.visible = false
	pending_business_purchase_id = ""
	_refresh_ui()

func _on_village_business_income_collect_requested(business_id: String) -> void:
	var amount: int = economy.collect_business_income(business_id)
	if amount <= 0:
		return
	sound_manager.play("cash")
	economy.save_game()
	_refresh_ui()

func _clear_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()

func _make_label(txt: String, size_px: int, col: Color, shadow: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.14))
	return l

func _make_button(txt: String, size_px: int, bg: Color, border: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size_px)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_disabled_color", Color("#9c8f7d"))
	b.add_theme_stylebox_override("normal", _box_style(bg, border, 10))
	b.add_theme_stylebox_override("hover", _box_style(bg.lightened(0.06), border, 10))
	b.add_theme_stylebox_override("pressed", _box_style(bg.darkened(0.08), border, 10))
	b.add_theme_stylebox_override("disabled", _box_style(Color("#e6decb"), Color("#cfc3ab"), 10))
	return b

func _box_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(mini(radius, 4))
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _margin(l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	return m

func _fmt(val: int) -> String:
	var raw: String = str(val)
	var out: String = ""
	var c: int = 0
	for i in range(raw.length() - 1, -1, -1):
		out = raw.substr(i, 1) + out
		c += 1
		if c == 3 and i > 0:
			out = "." + out
			c = 0
	return out
