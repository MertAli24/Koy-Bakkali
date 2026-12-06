extends Control

const VILLAGE_MAP_SCENE: PackedScene = preload("res://scenes/village_map.tscn")

var economy: EconomyManager
var sound_manager: SoundManager
var village_map: VillageMap
var save_clock: float = 0.0
var active_tab: int = 0
var active_category: String = "all"
var reset_confirm_step: bool = false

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

var tab_buttons: Array[Button] = []
var tab_scrolls: Array[ScrollContainer] = []
var stock_list_box: VBoxContainer
var upgrade_list_box: VBoxContainer
var staff_list_box: VBoxContainer
var village_list_box: VBoxContainer

var offline_overlay: ColorRect
var offline_body_label: Label

var settings_overlay: ColorRect
var settings_sfx_btn: Button
var settings_music_btn: Button
var settings_reset_btn: Button
var settings_stats_label: Label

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
	economy.state_changed.connect(_refresh_ui)
	economy.status_updated.connect(_on_status_updated)
	economy.shop_upgraded.connect(_on_shop_upgraded)
	economy.event_started.connect(func(_ev: Dictionary): sound_manager.play("event"))

	var offline_summary: Dictionary = economy.process_offline_progress(last_seen, now)
	_refresh_ui()

	if int(offline_summary["earnings"]) > 0:
		_show_offline_modal(offline_summary)
		economy.save_game()

func _process(delta: float) -> void:
	save_clock += delta
	if save_clock >= 15.0:
		save_clock = 0.0
		economy.save_game()

func _notification(what: int) -> void:
	if economy == null:
		return
	if what in [
		NOTIFICATION_WM_CLOSE_REQUEST,
		NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_APPLICATION_FOCUS_OUT
	]:
		economy.save_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		economy.save_game()
		get_tree().quit()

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
	main_vbox.add_theme_constant_override("separation", 8)
	root_margin.add_child(main_vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	main_vbox.add_child(header)

	var title := _make_label("KÖY BAKKALI", 26, Color("#f6e5c1"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	map_return_button = _make_button("KÖY HARİTASI", 11, Color("#52734d"), Color("#b79255"), Color("#fff1c8"))
	map_return_button.custom_minimum_size = Vector2(108, 36)
	map_return_button.pressed.connect(_show_village_map)
	header.add_child(map_return_button)

	settings_button = _make_button("AYARLAR", 13, Color("#68472d"), Color("#c59b58"), Color("#fff1cc"))
	settings_button.custom_minimum_size = Vector2(104, 36)
	settings_button.pressed.connect(_open_settings_modal)
	header.add_child(settings_button)

	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", _box_style(Color("#3d573e"), Color("#b79255"), 14))
	main_vbox.add_child(summary_panel)

	var sum_margin := _margin(12, 8, 12, 8)
	summary_panel.add_child(sum_margin)

	var sum_vbox := VBoxContainer.new()
	sum_vbox.add_theme_constant_override("separation", 5)
	sum_margin.add_child(sum_vbox)

	var sum_row := HBoxContainer.new()
	sum_vbox.add_child(sum_row)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum_row.add_child(left_col)
	left_col.add_child(_make_label("KASADAKİ PARA", 11, Color("#d4e3cb")))
	money_label = _make_label("₺360", 26, Color("#fff2c6"), true)
	left_col.add_child(money_label)

	var right_col := VBoxContainer.new()
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sum_row.add_child(right_col)
	level_label = _make_label("DÜKKÂN SV. 1 / 20", 14, Color("#fff2c6"), true)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_col.add_child(level_label)
	next_unlock_label = _make_label("Sv.2 Kilidi: Simit, Gazoz", 11, Color("#f2dfa6"))
	next_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_col.add_child(next_unlock_label)
	stats_label = _make_label("Satış: 0", 11, Color("#d4e3cb"))
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_col.add_child(stats_label)

	shop_progress_bar = ProgressBar.new()
	shop_progress_bar.min_value = 0.0
	shop_progress_bar.max_value = 100.0
	shop_progress_bar.value = 0.0
	shop_progress_bar.show_percentage = false
	shop_progress_bar.custom_minimum_size = Vector2(0, 8)
	shop_progress_bar.add_theme_stylebox_override("background", _box_style(Color("#364d33"), Color("#2c3f2a"), 4))
	shop_progress_bar.add_theme_stylebox_override("fill", _box_style(Color("#ebd089"), Color("#d4b464"), 4))
	sum_vbox.add_child(shop_progress_bar)

	var scene_frame := PanelContainer.new()
	scene_frame.add_theme_stylebox_override("panel", _box_style(Color("#52351f"), Color("#d0a45f"), 14))
	scene_frame.custom_minimum_size = Vector2(0, 500)
	main_vbox.add_child(scene_frame)

	shop_scene = ShopScene.new()
	shop_scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_scene.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene_frame.add_child(shop_scene)

	status_label = _make_label("Bakkal açıldı! İlk müşteriler yolda...", 13, Color("#f0d7a8"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(status_label)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	main_vbox.add_child(tab_bar)

	var tab_titles: Array[String] = ["TOPTANCI", "REYONLAR", "EKİP & DEFTER", "KÖY & GÖREV"]
	for i in range(tab_titles.size()):
		var btn := _make_button(tab_titles[i], 12, Color("#68472d"), Color("#b79255"), Color("#f6e5c1"))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_select_tab.bind(i))
		tab_bar.add_child(btn)
		tab_buttons.append(btn)

	var content_panel := PanelContainer.new()
	content_panel.add_theme_stylebox_override("panel", _box_style(Color("#f0e2c5"), Color("#b18a50"), 14))
	content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(content_panel)

	var content_margin := _margin(10, 10, 10, 10)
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

	village_map = VILLAGE_MAP_SCENE.instantiate() as VillageMap
	village_map.business_selected.connect(_on_village_business_selected)
	add_child(village_map)
	root_margin.visible = false
	map_return_button.visible = false

	_build_offline_modal()
	_build_settings_modal()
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

func _open_settings_modal() -> void:
	reset_confirm_step = false
	_update_settings_labels()
	settings_overlay.visible = true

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
	offline_body_label.text = "Yokluğunda (%s) dükkânın açık kaldı.

Köylülere toplam %s ürün satıldı ve kasaya ₺%s girdi!" % [
		time_str,
		summary["sales"],
		_fmt(int(summary["earnings"]))
	]
	offline_overlay.visible = true

func _select_tab(idx: int) -> void:
	active_tab = idx
	for i in range(tab_scrolls.size()):
		tab_scrolls[i].visible = (i == idx)
		var is_sel: bool = (i == idx)
		var bg: Color = Color("#54734a") if is_sel else Color("#68472d")
		var fg: Color = Color("#fff8e8") if is_sel else Color("#f2dfb6")
		tab_buttons[i].add_theme_stylebox_override("normal", _box_style(bg, Color("#b79255"), 10))
		tab_buttons[i].add_theme_color_override("font_color", fg)
	_refresh_ui()

func _refresh_ui() -> void:
	if money_label == null:
		return
	money_label.text = "₺%s" % _fmt(economy.cash)
	if village_map != null:
		village_map.set_cash_text(money_label.text)
	var star_suffix: String = "  ★%s" % economy.prestige_stars if economy.prestige_stars > 0 else ""
	level_label.text = "DÜKKÂN SV. %s / %s%s" % [economy.shop_level, EconomyManager.MAX_SHOP_LEVEL, star_suffix]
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

	tab_buttons[0].text = "TOPTANCI (!)" if economy.has_any_empty_unlocked_shelf() else "TOPTANCI"
	tab_buttons[2].text = "EKİP & DEFTER (!)" if economy.has_ready_veresiye() else "EKİP & DEFTER"
	var quest_done: bool = (not economy.active_quest.is_empty() and int(economy.active_quest["progress"]) >= int(economy.active_quest["target"]))
	tab_buttons[3].text = "KÖY & GÖREV (!)" if quest_done else "KÖY & GÖREV"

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
		var cap: int = GameCatalog.get_product_capacity(prod)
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
	sinfo.add_child(_make_label("DÜKKÂNI BÜYÜT (Sv. %s / %s)" % [economy.shop_level, EconomyManager.MAX_SHOP_LEVEL], 15, Color("#4f331f"), true))
	sinfo.add_child(_make_label("Yeni reyon/ürün açar, bina mimarisini ve müşteri sıklığını artırır.", 11, Color("#6e5840")))

	var shop_btn := _make_button("", 12, Color("#a35f39"), Color("#7c4425"), Color("#fff8e8"))
	shop_btn.custom_minimum_size = Vector2(126, 48)
	if economy.is_max_shop_level():
		shop_btn.text = "MAKSİMUM"
		shop_btn.disabled = true
	else:
		var scost: int = economy.get_shop_upgrade_cost()
		shop_btn.text = "Büyüt
₺%s" % _fmt(scost)
		shop_btn.disabled = economy.cash < scost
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
			GameCatalog.get_product_capacity(prod),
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

func _on_village_business_selected(business_id: String) -> void:
	if business_id == "bakkal":
		_show_shop_screen()

func _show_village_map() -> void:
	root_margin.visible = false
	map_return_button.visible = false
	village_map.visible = true

func _show_shop_screen() -> void:
	village_map.visible = false
	root_margin.visible = true
	map_return_button.visible = true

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
