class_name ShopScene
extends Control

const VIRTUAL_W: float = 660.0
const VIRTUAL_H: float = 440.0

var economy: EconomyManager
var sound_manager: SoundManager

var _customers: Array[CustomerAgent] = []
var _popups: Array[Dictionary] = []
var _textures: Dictionary = {}
var _time_elapsed: float = 0.0
var _bell_shake: float = 0.0
var _truck_x: float = -160.0
var _truck_active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	custom_minimum_size = Vector2(0, 440)
	_preload_textures()

func bind(econ: EconomyManager, snd: SoundManager) -> void:
	economy = econ
	sound_manager = snd
	economy.customer_spawn_requested.connect(_on_customer_spawn_requested)
	economy.sale_succeeded.connect(_on_sale_succeeded)
	economy.sale_missed.connect(_on_sale_missed)
	economy.truck_delivery_triggered.connect(_on_truck_delivery)

func _preload_textures() -> void:
	var paths: Array[String] = [
		"res://assets/sprites/characters/shopkeeper.png",
		"res://assets/sprites/characters/staff_apprentice.png"
	]
	for pdef in GameCatalog.PRODUCT_DEFS:
		paths.append(str(pdef["icon"]))
	for p in paths:
		if ResourceLoader.exists(p):
			_textures[p] = load(p)

func _on_truck_delivery() -> void:
	if not _truck_active:
		_truck_active = true
		_truck_x = -150.0

func _on_customer_spawn_requested(c_def: Dictionary, p_def: Dictionary) -> void:
	var station_id: String = str(p_def["station"])
	var station_info: Dictionary = GameCatalog.STATION_DEFS.get(station_id, {"x": 168.0})
	var jitter: float = _rng.randf_range(-12.0, 12.0)
	var agent := CustomerAgent.new()
	agent.setup(c_def, p_def, float(station_info["x"]), jitter)
	_customers.append(agent)
	_bell_shake = 1.0
	if sound_manager != null:
		sound_manager.play("doorbell")

func _on_sale_succeeded(_pid: String, prod_name: String, amount: int, _station_id: String, is_veresiye: bool) -> void:
	if sound_manager != null:
		sound_manager.play("cash")
	var label_txt: String = "Deftere +₺%s" % amount if is_veresiye else "+₺%s (%s)" % [amount, prod_name]
	var pop_col: Color = Color("#b5e8ff") if is_veresiye else Color("#fff3b0")
	_popups.append({
		"text": label_txt,
		"x": 524.0,
		"y": 212.0,
		"color": pop_col,
		"alpha": 1.0
	})

func _on_sale_missed(_pid: String, prod_name: String, station_id: String) -> void:
	var station_info: Dictionary = GameCatalog.STATION_DEFS.get(station_id, {"x": 168.0})
	_popups.append({
		"text": "%s bitti!" % prod_name,
		"x": float(station_info["x"]),
		"y": 172.0,
		"color": Color("#ff9e8a"),
		"alpha": 1.0
	})

func _process(delta: float) -> void:
	_time_elapsed += delta
	if _bell_shake > 0.0:
		_bell_shake = maxf(0.0, _bell_shake - delta * 2.5)

	if _truck_active:
		_truck_x += delta * 210.0
		if _truck_x > VIRTUAL_W + 160.0:
			_truck_active = false

	if economy != null:
		economy.tick(delta, _customers.size())

	var line_customers: Array[CustomerAgent] = []
	for c in _customers:
		if c.is_in_counter_line():
			line_customers.append(c)
	line_customers.sort_custom(func(a: CustomerAgent, b: CustomerAgent) -> bool:
		if a.state == CustomerAgent.State.PAYING and b.state != CustomerAgent.State.PAYING:
			return true
		if b.state == CustomerAgent.State.PAYING and a.state != CustomerAgent.State.PAYING:
			return false
		return a.x > b.x
	)
	for idx in range(line_customers.size()):
		line_customers[idx].queue_index = idx

	for i in range(_customers.size() - 1, -1, -1):
		var c: CustomerAgent = _customers[i]
		c.update(delta, economy)
		if c.finished:
			_customers.remove_at(i)

	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["y"] = float(_popups[i]["y"]) - delta * 30.0
		_popups[i]["alpha"] = float(_popups[i]["alpha"]) - delta * 0.65
		if float(_popups[i]["alpha"]) <= 0.0:
			_popups.remove_at(i)

	queue_redraw()

func _get_sky_color(dt: float) -> Color:
	if dt < 0.25:
		return Color("#a8d1a4")
	elif dt < 0.60:
		return Color("#96c9d6")
	elif dt < 0.80:
		return Color("#e0a672")
	return Color("#344463")

func _draw() -> void:
	var scale_f: float = minf(size.x / VIRTUAL_W, size.y / VIRTUAL_H)
	var ox: float = floor((size.x - VIRTUAL_W * scale_f) * 0.5)
	var oy: float = floor((size.y - VIRTUAL_H * scale_f) * 0.5)

	var dt: float = economy.day_time if economy != null else 0.18
	var sky_col: Color = _get_sky_color(dt)
	var is_night: bool = dt >= 0.78

	draw_rect(Rect2(0, 0, size.x, size.y), sky_col.darkened(0.06))
	draw_set_transform(Vector2(ox, oy), 0.0, Vector2(scale_f, scale_f))

	var shop_lvl: int = economy.shop_level if economy != null else 1
	var font: Font = ThemeDB.fallback_font

	draw_rect(Rect2(0, 0, VIRTUAL_W, 336), sky_col)
	if is_night:
		draw_rect(Rect2(580, 24, 14, 14), Color("#fff5c0"))
		for sx in [70, 145, 230, 410, 495, 540]:
			draw_rect(Rect2(sx, 20 + (sx % 24), 3, 3), Color("#fffbe0"))
	else:
		var c1x: float = fmod(_time_elapsed * 6.0 + 40.0, 620.0)
		var c2x: float = fmod(_time_elapsed * 4.0 + 380.0, 620.0)
		_draw_cloud(c1x, 26.0)
		_draw_cloud(c2x, 44.0)

	var hill_tint: Color = Color("#4a6659") if is_night else Color("#84b082")
	draw_colored_polygon(PackedVector2Array([Vector2(0, 240), Vector2(120, 145), Vector2(260, 240)]), hill_tint)
	draw_colored_polygon(PackedVector2Array([Vector2(410, 240), Vector2(540, 138), Vector2(660, 240)]), hill_tint.lightened(0.05))

	draw_rect(Rect2(0, 336, VIRTUAL_W, 104), Color("#9c835e") if is_night else Color("#c6a97b"))
	draw_rect(Rect2(0, 336, VIRTUAL_W, 10), Color("#735e43"))
	draw_rect(Rect2(20, 346, 620, 14), Color("#948066") if is_night else Color("#b59d7e"))

	_draw_tree(20.0, 250.0, is_night)
	_draw_tree(638.0, 255.0, is_night)

	_draw_shop_building(shop_lvl, font, is_night)

	_draw_wooden_shelf(134.0, 134.0)
	_draw_grocery_rack(252.0, 134.0, shop_lvl >= 10)

	_draw_bread_crate(72.0, 272.0)
	_draw_glass_cooler(206.0, 198.0, shop_lvl >= 2)
	_draw_produce_stand(272.0, 268.0, shop_lvl >= 3)
	_draw_deli_counter(332.0, 254.0, shop_lvl >= 4)
	_draw_nuts_corner(386.0, 268.0, shop_lvl >= 7)
	_draw_hardware_corner(434.0, 260.0, shop_lvl >= 15)
	_draw_main_counter_and_shopkeeper(486.0, 246.0)

	if economy != null and int(economy.staff_levels.get("apprentice", 0)) > 0:
		var app_tex: Texture2D = _textures.get("res://assets/sprites/characters/staff_apprentice.png")
		if app_tex != null:
			var app_x: float = 176.0 + sin(_time_elapsed * 1.4) * 38.0
			var app_bob: float = absf(cos(_time_elapsed * 4.5)) * 2.0
			draw_texture_rect(app_tex, Rect2(app_x, 268.0 - app_bob, 32, 48), false)

	draw_rect(Rect2(578, 168, 32, 156), Color("#5c3822"))
	draw_rect(Rect2(582, 174, 24, 150), Color("#b9824f"))
	draw_rect(Rect2(586, 182, 16, 54), Color("#ffe999") if is_night else Color("#a8d6db"))
	draw_rect(Rect2(568, 324, 48, 8), Color("#6e3b28"))
	draw_rect(Rect2(572, 326, 40, 4), Color("#9c583c"))
	var bell_dx: float = sin(_time_elapsed * 32.0) * 3.0 * _bell_shake
	draw_rect(Rect2(590 + bell_dx, 156, 8, 9), Color("#e3b64c"))

	for c in _customers:
		_draw_customer_agent(c, font)

	if _truck_active:
		_draw_wholesaler_truck(_truck_x, 342.0)

	for pop in _popups:
		var alpha: float = clampf(float(pop["alpha"]), 0.0, 1.0)
		var col: Color = pop["color"]
		col.a = alpha
		var txt: String = str(pop["text"])
		var tsize: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		var tx: float = float(pop["x"]) - tsize.x * 0.5
		var ty: float = float(pop["y"])
		draw_string(font, Vector2(tx + 1.0, ty + 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.15, 0.1, 0.06, alpha))
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)

	if economy != null and not economy.active_event.is_empty():
		var ev_title: String = "%s (%ds)" % [economy.active_event["title"], int(ceil(economy.event_time_left))]
		var esz: Vector2 = font.get_string_size(ev_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var ebw: float = esz.x + 28.0
		var ebx: float = (VIRTUAL_W - ebw) * 0.5
		draw_rect(Rect2(ebx - 2, 6, ebw + 4, 24), Color("#5c3822"))
		draw_rect(Rect2(ebx, 8, ebw, 20), Color("#c94a38"))
		draw_string(font, Vector2(ebx + 14.0, 22.0), ev_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fff8e6"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_wholesaler_truck(tx: float, ty: float) -> void:
	draw_rect(Rect2(tx, ty + 6, 76, 36), Color("#3b6e9c"))
	draw_rect(Rect2(tx + 4, ty + 10, 68, 12), Color("#f2e6c9"))
	draw_rect(Rect2(tx + 76, ty + 16, 30, 26), Color("#4a82b5"))
	draw_rect(Rect2(tx + 86, ty + 20, 16, 12), Color("#bfe8ec"))
	draw_rect(Rect2(tx + 14, ty + 38, 14, 14), Color("#2b2623"))
	draw_rect(Rect2(tx + 82, ty + 38, 14, 14), Color("#2b2623"))

func _draw_shop_building(shop_lvl: int, font: Font, is_night: bool) -> void:
	var outer_col: Color = Color("#6e462c")
	var wall_col: Color = Color("#f0dfb9")
	var wainscot_col: Color = Color("#c9945b")
	var roof_col: Color = Color("#9e4b36")

	if shop_lvl >= 15:
		outer_col = Color("#5d646b")
		wall_col = Color("#f5ebd4")
		wainscot_col = Color("#8f969c")
		roof_col = Color("#7d3829")
	elif shop_lvl >= 10:
		outer_col = Color("#7c4332")
		wall_col = Color("#f4e6c6")
		wainscot_col = Color("#b57645")
		roof_col = Color("#8f3f2c")
	elif shop_lvl >= 5:
		outer_col = Color("#874832")
		wall_col = Color("#f2e2be")
		wainscot_col = Color("#bd824c")

	draw_rect(Rect2(44, 92, 572, 244), outer_col)
	draw_rect(Rect2(52, 100, 556, 228), wall_col)
	draw_rect(Rect2(52, 242, 556, 86), wainscot_col)
	draw_rect(Rect2(52, 240, 556, 6), Color("#7a4d2e"))
	draw_rect(Rect2(52, 324, 556, 12), Color("#6e4427"))

	if shop_lvl >= 15:
		for px in [56.0, 322.0, 594.0]:
			draw_rect(Rect2(px, 104, 12, 220), Color("#7b828a"))
			draw_rect(Rect2(px - 2, 104, 16, 10), Color("#9ea5ad"))

	draw_colored_polygon(PackedVector2Array([Vector2(26, 102), Vector2(330, 14), Vector2(634, 102)]), roof_col)
	draw_rect(Rect2(26, 96, 608, 12), Color("#693022"))
	for r in range(4):
		var ry: float = 40.0 + float(r) * 14.0
		var span: float = 70.0 + float(r) * 68.0
		draw_line(Vector2(330.0 - span, ry), Vector2(330.0 + span, ry), Color("#6b2f21"), 2.0)

	var sign_title: String = GameCatalog.get_shop_era_title(shop_lvl)
	var sign_size: Vector2 = font.get_string_size(sign_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	var sign_w: float = maxf(220.0, sign_size.x + 36.0)
	var sign_x: float = 330.0 - sign_w * 0.5
	draw_rect(Rect2(sign_x - 4.0, 68, sign_w + 8.0, 44), Color("#5c3822"))
	draw_rect(Rect2(sign_x, 73, sign_w, 34), Color("#ebd089"))
	var text_x: float = 330.0 - sign_size.x * 0.5
	draw_string(font, Vector2(text_x, 96), sign_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#472e1c"))

	if shop_lvl >= 5:
		for s in range(12):
			var col: Color = Color("#b84b39") if s % 2 == 0 else Color("#f7ebd2")
			draw_rect(Rect2(58 + s * 14, 114, 14, 13), col)

	var win_w: float = 74.0 if shop_lvl >= 10 else 56.0
	draw_rect(Rect2(62, 134, win_w, 76), Color("#6e462c"))
	draw_rect(Rect2(66, 138, win_w - 8.0, 68), Color("#ffe999") if is_night else Color("#9ed0d6"))
	if not is_night:
		_draw_village_houses(68.0, 186.0, win_w - 12.0)
	draw_line(Vector2(66.0 + (win_w - 8.0) * 0.5, 138), Vector2(66.0 + (win_w - 8.0) * 0.5, 206), Color("#f0dfb9"), 3.0)
	draw_line(Vector2(66, 172), Vector2(66.0 + win_w - 8.0, 172), Color("#f0dfb9"), 3.0)

	draw_line(Vector2(380, 108), Vector2(380, 126), Color("#472e1c"), 2.0)
	draw_rect(Rect2(372, 126, 16, 7), Color("#e3b64c") if is_night else Color("#8c5832"))

func _draw_village_houses(hx: float, hy: float, max_w: float) -> void:
	draw_rect(Rect2(hx + 4, hy, 18, 16), Color("#e3cfa8"))
	draw_colored_polygon(PackedVector2Array([Vector2(hx + 2, hy), Vector2(hx + 13, hy - 9), Vector2(hx + 24, hy)]), Color("#a8523c"))
	if max_w > 48.0:
		draw_rect(Rect2(hx + 28, hy + 2, 16, 14), Color("#d9c298"))
		draw_colored_polygon(PackedVector2Array([Vector2(hx + 26, hy + 2), Vector2(hx + 36, hy - 6), Vector2(hx + 46, hy + 2)]), Color("#8f4634"))

func _draw_cloud(x: float, y: float) -> void:
	draw_rect(Rect2(x, y + 6, 54, 12), Color("#f2f6e4"))
	draw_rect(Rect2(x + 12, y, 28, 10), Color("#f2f6e4"))

func _draw_tree(cx: float, top_y: float, is_night: bool) -> void:
	draw_rect(Rect2(cx - 6, top_y + 44, 12, 42), Color("#5c3b24") if is_night else Color("#754c2e"))
	draw_rect(Rect2(cx - 20, top_y + 18, 40, 30), Color("#3b5c3c") if is_night else Color("#5d8a54"))
	draw_rect(Rect2(cx - 14, top_y, 28, 22), Color("#496e49") if is_night else Color("#73a368"))

func _draw_price_tag(x: float, y: float) -> void:
	draw_rect(Rect2(x, y, 12, 6), Color("#fff8e6"))
	draw_rect(Rect2(x + 2, y + 2, 8, 2), Color("#8a5834"))

func _draw_bread_crate(x: float, y: float) -> void:
	draw_rect(Rect2(x, y, 54, 52), Color("#6e4427"))
	draw_rect(Rect2(x + 3, y + 3, 48, 46), Color("#b57b45"))
	draw_line(Vector2(x + 3, y + 18), Vector2(x + 51, y + 18), Color("#6e4427"), 2.0)
	draw_line(Vector2(x + 3, y + 34), Vector2(x + 51, y + 34), Color("#6e4427"), 2.0)
	_draw_price_tag(x + 21, y + 6)

	var ratio: float = economy.get_station_stock_ratio("bread_crate") if economy != null else 1.0
	var count: int = int(ceil(ratio * 3.0))
	var icons: Array[String] = [
		"res://assets/sprites/products/bread.png",
		"res://assets/sprites/products/simit.png",
		"res://assets/sprites/products/lavash.png"
	]
	for i in range(count):
		var tex: Texture2D = _textures.get(icons[i % icons.size()])
		if tex != null:
			draw_texture_rect(tex, Rect2(x + 3.0 + float(i) * 16.0, y - 10.0, 18, 18), false)

func _draw_wooden_shelf(x: float, y: float) -> void:
	draw_rect(Rect2(x, y, 92, 102), Color("#6e4427"))
	draw_rect(Rect2(x + 4, y + 4, 84, 94), Color("#9c6638"))
	for row in range(3):
		var sy: float = y + 30.0 + float(row) * 31.0
		draw_rect(Rect2(x + 3, sy, 86, 5), Color("#d9a86c"))
		_draw_price_tag(x + 38, sy + 1)

	if economy == null:
		return
	_draw_product_row_on_shelf("milk", x + 8.0, y + 8.0, 3)
	_draw_product_row_on_shelf("eggs", x + 8.0, y + 39.0, 3)
	var tarhana: Dictionary = economy.get_product_by_id("tarhana")
	if not tarhana.is_empty() and economy.is_product_unlocked(tarhana):
		_draw_product_row_on_shelf("tarhana", x + 8.0, y + 70.0, 3)

func _draw_grocery_rack(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x, y, 92, 102), Color("#5c3822"))
	draw_rect(Rect2(x + 4, y + 4, 84, 94), Color("#855530") if unlocked else Color("#6e533c"))
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		var lbl: String = "Erzak Sv.10"
		var sz: Vector2 = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		draw_string(font, Vector2(x + 46.0 - sz.x * 0.5, y + 54.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#e6d2b5"))
		return

	for row in range(3):
		var sy: float = y + 30.0 + float(row) * 31.0
		draw_rect(Rect2(x + 3, sy, 86, 5), Color("#d9a86c"))
		_draw_price_tag(x + 38, sy + 1)

	_draw_product_row_on_shelf("tea", x + 8.0, y + 8.0, 3)
	var coffee: Dictionary = economy.get_product_by_id("coffee")
	if not coffee.is_empty() and economy.is_product_unlocked(coffee):
		_draw_product_row_on_shelf("coffee", x + 8.0, y + 39.0, 3)
	var honey: Dictionary = economy.get_product_by_id("honey")
	if not honey.is_empty() and economy.is_product_unlocked(honey):
		_draw_product_row_on_shelf("honey", x + 8.0, y + 70.0, 3)

func _draw_product_row_on_shelf(pid: String, start_x: float, top_y: float, max_icons: int) -> void:
	var prod: Dictionary = economy.get_product_by_id(pid)
	if prod.is_empty():
		return
	var cap: float = maxf(1.0, float(GameCatalog.get_product_capacity(prod)))
	var ratio: float = clampf(float(prod["stock"]) / cap, 0.0, 1.0)
	var count: int = int(ceil(ratio * float(max_icons)))
	var tex: Texture2D = _textures.get(str(prod["icon"]))
	if tex == null:
		return
	for i in range(count):
		draw_texture_rect(tex, Rect2(start_x + float(i) * 26.0, top_y, 20, 20), false)

func _draw_glass_cooler(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x, y, 60, 126), Color("#46595e"))
	draw_rect(Rect2(x + 4, y + 5, 52, 15), Color("#c94a38") if unlocked else Color("#6e7a7d"))
	if not unlocked:
		draw_rect(Rect2(x + 6, y + 24, 48, 92), Color("#7d8b8e"))
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 14, y + 74), "Sv.2", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e8ecec"))
		return

	draw_rect(Rect2(x + 6, y + 24, 48, 92), Color("#bfe8ec"))
	draw_line(Vector2(x + 12, y + 30), Vector2(x + 22, y + 108), Color(1, 1, 1, 0.45), 3.0)
	draw_rect(Rect2(x + 7, y + 54, 46, 3), Color("#637d82"))
	draw_rect(Rect2(x + 7, y + 84, 46, 3), Color("#637d82"))

	var ratio: float = economy.get_station_stock_ratio("glass_cooler") if economy != null else 1.0
	var count: int = int(ceil(ratio * 4.0))
	var icons: Array[String] = [
		"res://assets/sprites/products/soda.png",
		"res://assets/sprites/products/ayran.png",
		"res://assets/sprites/products/salgam.png",
		"res://assets/sprites/products/soda.png"
	]
	for i in range(count):
		var tex: Texture2D = _textures.get(icons[i])
		if tex != null:
			var gx: float = x + 9.0 + float(i % 2) * 21.0
			var gy: float = y + 31.0 + float(int(i / 2)) * 29.0
			draw_texture_rect(tex, Rect2(gx, gy, 19, 19), false)

func _draw_produce_stand(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x, y, 54, 56), Color("#6e4427"))
	draw_rect(Rect2(x + 3, y + 3, 48, 50), Color("#a66e3d"))
	_draw_price_tag(x + 21, y + 6)
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 12, y + 36), "Sv.3", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#edd8b4"))
		return
	var ratio: float = economy.get_station_stock_ratio("produce_stand") if economy != null else 1.0
	var count: int = int(ceil(ratio * 3.0))
	var icons: Array[String] = [
		"res://assets/sprites/products/tomato.png",
		"res://assets/sprites/products/apple.png",
		"res://assets/sprites/products/watermelon.png"
	]
	for i in range(count):
		var tex: Texture2D = _textures.get(icons[i])
		if tex != null:
			draw_texture_rect(tex, Rect2(x + 3.0 + float(i) * 16.0, y - 10.0, 18, 18), false)

func _draw_deli_counter(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x, y + 18, 50, 52), Color("#6e4427"))
	draw_rect(Rect2(x - 2, y + 13, 54, 7), Color("#d9a86c"))
	_draw_price_tag(x + 19, y + 24)
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 10, y + 48), "Sv.4", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#edd8b4"))
		return
	var ratio: float = economy.get_station_stock_ratio("deli_counter") if economy != null else 1.0
	var count: int = int(ceil(ratio * 2.0))
	var icons: Array[String] = [
		"res://assets/sprites/products/cheese.png",
		"res://assets/sprites/products/olives.png"
	]
	for i in range(count):
		var tex: Texture2D = _textures.get(icons[i])
		if tex != null:
			draw_texture_rect(tex, Rect2(x + 5.0 + float(i) * 21.0, y - 5.0, 18, 18), false)

func _draw_nuts_corner(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x, y, 44, 56), Color("#6e4427"))
	draw_rect(Rect2(x + 3, y + 3, 38, 50), Color("#b57b45"))
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 7, y + 36), "Sv.7", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#edd8b4"))
		return
	var ratio: float = economy.get_station_stock_ratio("nuts_corner") if economy != null else 1.0
	var count: int = int(ceil(ratio * 2.0))
	var icons: Array[String] = [
		"res://assets/sprites/products/sunflower.png",
		"res://assets/sprites/products/lokum.png"
	]
	for i in range(count):
		var tex: Texture2D = _textures.get(icons[i])
		if tex != null:
			draw_texture_rect(tex, Rect2(x + 3.0 + float(i) * 19.0, y - 10.0, 18, 18), false)

func _draw_hardware_corner(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x, y + 8, 46, 56), Color("#5c3822"))
	draw_rect(Rect2(x + 3, y + 11, 40, 50), Color("#8c5832"))
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 5, y + 42), "Sv.15", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#edd8b4"))
		return
	var ratio: float = economy.get_station_stock_ratio("hardware_corner") if economy != null else 1.0
	var count: int = int(ceil(ratio * 2.0))
	var icons: Array[String] = [
		"res://assets/sprites/products/teapot.png",
		"res://assets/sprites/products/lamp.png"
	]
	for i in range(count):
		var tex: Texture2D = _textures.get(icons[i])
		if tex != null:
			draw_texture_rect(tex, Rect2(x + 4.0 + float(i) * 19.0, y - 6.0, 18, 18), false)

func _draw_main_counter_and_shopkeeper(x: float, y: float) -> void:
	var keeper_tex: Texture2D = _textures.get("res://assets/sprites/characters/shopkeeper.png")
	var bob: float = sin(_time_elapsed * 3.2) * 1.5
	if keeper_tex != null:
		draw_texture_rect(keeper_tex, Rect2(x + 28.0, y - 42.0 + bob, 36, 54), false)

	draw_rect(Rect2(x, y + 10, 86, 68), Color("#6e4427"))
	draw_rect(Rect2(x + 5, y + 16, 76, 56), Color("#a86e3e"))
	draw_rect(Rect2(x - 4, y + 4, 94, 10), Color("#e0b277"))

	draw_rect(Rect2(x + 10, y - 20, 32, 24), Color("#46594c"))
	draw_rect(Rect2(x + 14, y - 16, 24, 11), Color("#a9c7b0"))
	draw_rect(Rect2(x + 8, y - 2, 36, 6), Color("#d4b46a"))

	var tilt: float = sin(_time_elapsed * 2.4) * 1.5
	draw_rect(Rect2(x + 54, y - 14, 4, 18), Color("#d9a94e"))
	draw_line(Vector2(x + 46, y - 13 + tilt), Vector2(x + 66, y - 13 - tilt), Color("#d9a94e"), 2.0)
	draw_rect(Rect2(x + 44, y - 9 + tilt, 7, 3), Color("#f2cf7e"))
	draw_rect(Rect2(x + 61, y - 9 - tilt, 7, 3), Color("#f2cf7e"))

	draw_rect(Rect2(x + 68, y - 1, 14, 5), Color("#8c382b"))
	draw_rect(Rect2(x + 69, y - 2, 12, 2), Color("#fff5db"))

func _draw_customer_agent(c: CustomerAgent, font: Font) -> void:
	var bob: float = absf(sin(c.walk_phase)) * 3.0
	var draw_rect_area := Rect2(c.x - 18.0, c.y - 48.0 - bob, 36.0, 54.0)
	if c.texture != null:
		if c.facing_left:
			draw_texture_rect(c.texture, Rect2(c.x + 18.0, c.y - 48.0 - bob, -36.0, 54.0), false)
		else:
			draw_texture_rect(c.texture, draw_rect_area, false)

	if c.got_item and c.product_icon != null:
		var hold_x: float = c.x - 16.0 if c.facing_left else c.x + 2.0
		draw_texture_rect(c.product_icon, Rect2(hold_x, c.y - 22.0 - bob, 16, 16), false)

	if c.bubble_text != "":
		var font_size: int = 12
		var text_size: Vector2 = font.get_string_size(c.bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var has_icon: bool = (c.product_icon != null)
		var icon_w: float = 16.0 if has_icon else 0.0
		var gap: float = 4.0 if has_icon else 0.0
		var pad_x: float = 8.0
		var content_w: float = icon_w + gap + text_size.x
		var bw: float = content_w + pad_x * 2.0
		var bh: float = 22.0
		var bx: float = clampf(c.x - bw * 0.5, 6.0, VIRTUAL_W - bw - 6.0)
		var by: float = c.y - 78.0 - bob

		var border_col: Color = Color("#9c2b23") if c.bubble_is_error else Color("#5c3822")
		var bg_col: Color = Color("#7d2e26") if c.bubble_is_error else Color("#fff8e6")
		var fg_col: Color = Color("#ffe5de") if c.bubble_is_error else Color("#472e1c")

		draw_rect(Rect2(bx - 2.0, by - 2.0, bw + 4.0, bh + 4.0), border_col)
		draw_rect(Rect2(bx, by, bw, bh), bg_col)

		var cur_x: float = bx + pad_x
		if has_icon:
			draw_texture_rect(c.product_icon, Rect2(cur_x, by + 3.0, 16.0, 16.0), false)
			cur_x += icon_w + gap
		var text_y: float = by + (bh + text_size.y * 0.62) * 0.5
		draw_string(font, Vector2(cur_x, text_y), c.bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fg_col)
