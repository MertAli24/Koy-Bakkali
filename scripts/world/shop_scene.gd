class_name ShopScene
extends Control

const VIRTUAL_W: float = 660.0
const VIRTUAL_H: float = 900.0
const DRAW_Y_OFFSET: float = 170.0

const STAGE_ONE_BACKGROUND: Texture2D = preload("res://assets/sprites/shop/interior_stage_01.png")
const STAGE_TWO_BACKGROUND: Texture2D = preload("res://assets/sprites/shop/interior_stage_02.png")
const STAGE_THREE_BACKGROUND: Texture2D = preload("res://assets/sprites/shop/interior_stage_03.png")
const STAGE_FOUR_BACKGROUND: Texture2D = preload("res://assets/sprites/shop/interior_stage_04.png")
const STAGE_FIVE_BACKGROUND: Texture2D = preload("res://assets/sprites/shop/interior_stage_05.png")
const BREAD_ICONS: Array[String] = [
	"res://assets/sprites/products/bread.png",
	"res://assets/sprites/products/simit.png",
	"res://assets/sprites/products/lavash.png"
]
const COOLER_ICONS: Array[String] = [
	"res://assets/sprites/products/soda.png",
	"res://assets/sprites/products/ayran.png",
	"res://assets/sprites/products/salgam.png",
	"res://assets/sprites/products/soda.png"
]
const PRODUCE_ICONS: Array[String] = [
	"res://assets/sprites/products/tomato.png",
	"res://assets/sprites/products/apple.png",
	"res://assets/sprites/products/watermelon.png"
]
const DELI_ICONS: Array[String] = [
	"res://assets/sprites/products/cheese.png",
	"res://assets/sprites/products/olives.png"
]
const NUTS_ICONS: Array[String] = [
	"res://assets/sprites/products/sunflower.png",
	"res://assets/sprites/products/lokum.png"
]
const HARDWARE_ICONS: Array[String] = [
	"res://assets/sprites/products/teapot.png",
	"res://assets/sprites/products/lamp.png"
]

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
	custom_minimum_size = Vector2(0, 780)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		"y": 258.0,
		"color": pop_col,
		"alpha": 1.0
	})

func _on_sale_missed(_pid: String, prod_name: String, station_id: String) -> void:
	var station_info: Dictionary = GameCatalog.STATION_DEFS.get(station_id, {"x": 168.0})
	_popups.append({
		"text": "%s bitti!" % prod_name,
		"x": float(station_info["x"]),
		"y": 222.0,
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

func _draw() -> void:
	var scale_f: float = minf(size.x / VIRTUAL_W, size.y / VIRTUAL_H)
	var ox: float = floor((size.x - VIRTUAL_W * scale_f) * 0.5)
	var oy: float = floor((size.y - VIRTUAL_H * scale_f) * 0.5)

	var dt: float = economy.day_time if economy != null else 0.18
	var is_night: bool = dt >= 0.78

	var shop_lvl: int = economy.shop_level if economy != null else 1
	var stage_index: int = GameCatalog.get_shop_stage_index(shop_lvl)
	var font: Font = ThemeDB.fallback_font
	var background: Texture2D = STAGE_ONE_BACKGROUND
	match stage_index:
		2:
			background = STAGE_TWO_BACKGROUND
		3:
			background = STAGE_THREE_BACKGROUND
		4:
			background = STAGE_FOUR_BACKGROUND
		5:
			background = STAGE_FIVE_BACKGROUND
	var room_rect := Rect2(ox, oy, VIRTUAL_W * scale_f, VIRTUAL_H * scale_f)

	draw_rect(Rect2(0, 0, size.x, size.y), Color("#241a14"))
	if background != null:
		draw_texture_rect(background, room_rect, false)
	if is_night:
		draw_rect(room_rect, Color(0.10, 0.13, 0.20, 0.16))

	draw_set_transform(
		Vector2(ox, oy + DRAW_Y_OFFSET * scale_f),
		0.0,
		Vector2(scale_f, scale_f)
	)
	_draw_live_inventory(shop_lvl, font)
	_draw_counter_keeper()
	_draw_ambient_lamps()

	if economy != null and int(economy.staff_levels.get("apprentice", 0)) > 0:
		var app_tex: Texture2D = _textures.get("res://assets/sprites/characters/staff_apprentice.png")
		if app_tex != null:
			var app_x: float = 176.0 + sin(_time_elapsed * 1.4) * 38.0
			var app_bob: float = absf(cos(_time_elapsed * 4.5)) * 2.0
			draw_texture_rect(app_tex, Rect2(app_x, 330.0 - app_bob, 32, 48), false)

	var bell_dx: float = sin(_time_elapsed * 32.0) * 3.0 * _bell_shake
	draw_rect(Rect2(590 + bell_dx, 184, 8, 9), Color("#e3b64c"))
	draw_rect(Rect2(592 + bell_dx, 185, 3, 3), Color("#fff1b2"))

	for c in _customers:
		_draw_customer_agent(c, font)

	if _truck_active:
		_draw_wholesaler_truck(_truck_x, 418.0)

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
		draw_set_transform(Vector2(ox, oy), 0.0, Vector2(scale_f, scale_f))
		draw_rect(Rect2(ebx - 2, 6, ebw + 4, 24), Color("#5c3822"))
		draw_rect(Rect2(ebx, 8, ebw, 20), Color("#c94a38"))
		draw_string(font, Vector2(ebx + 14.0, 22.0), ev_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fff8e6"))
		draw_set_transform(
			Vector2(ox, oy + DRAW_Y_OFFSET * scale_f),
			0.0,
			Vector2(scale_f, scale_f)
		)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_live_inventory(shop_lvl: int, font: Font) -> void:
	if economy == null:
		return

	_draw_product_row_on_shelf("milk", 151.0, 137.0, 2)
	_draw_product_row_on_shelf("eggs", 151.0, 167.0, 2)
	var tarhana: Dictionary = economy.get_product_by_id("tarhana")
	if not tarhana.is_empty() and economy.is_product_unlocked(tarhana):
		_draw_product_row_on_shelf("tarhana", 151.0, 197.0, 2)

	if shop_lvl >= 10:
		_draw_product_row_on_shelf("tea", 269.0, 137.0, 2)
		var coffee: Dictionary = economy.get_product_by_id("coffee")
		if not coffee.is_empty() and economy.is_product_unlocked(coffee):
			_draw_product_row_on_shelf("coffee", 269.0, 167.0, 2)
		var honey: Dictionary = economy.get_product_by_id("honey")
		if not honey.is_empty() and economy.is_product_unlocked(honey):
			_draw_product_row_on_shelf("honey", 269.0, 197.0, 2)
	else:
		_draw_locked_tag(257.0, 174.0, "ERZAK · SV.10", font)

	_draw_station_stock("bread_crate", BREAD_ICONS, 76.0, 296.0, 3, 3)

	if shop_lvl >= 2:
		_draw_station_stock("glass_cooler", COOLER_ICONS, 215.0, 215.0, 4, 2)
	else:
		_draw_locked_tag(211.0, 245.0, "SV.2", font)

	if shop_lvl >= 3:
		_draw_station_stock("produce_stand", PRODUCE_ICONS, 274.0, 303.0, 3, 3)
	else:
		_draw_locked_tag(280.0, 333.0, "SV.3", font)

	if shop_lvl >= 4:
		_draw_station_stock("deli_counter", DELI_ICONS, 337.0, 319.0, 2, 2)
	else:
		_draw_locked_tag(342.0, 349.0, "SV.4", font)

	if shop_lvl >= 7:
		_draw_station_stock("nuts_corner", NUTS_ICONS, 390.0, 322.0, 2, 2)
	else:
		_draw_locked_tag(393.0, 337.0, "SV.7", font)

	if shop_lvl >= 15:
		_draw_station_stock("hardware_corner", HARDWARE_ICONS, 439.0, 316.0, 2, 2)
	else:
		_draw_locked_tag(438.0, 335.0, "SV.15", font)

func _draw_station_stock(
	station_id: String,
	icon_paths: Array[String],
	start_x: float,
	start_y: float,
	max_icons: int,
	columns: int
) -> void:
	var count: int = int(ceil(economy.get_station_stock_ratio(station_id) * float(max_icons)))
	for i in range(count):
		var texture: Texture2D = _textures.get(icon_paths[i % icon_paths.size()])
		if texture == null:
			continue
		var col: int = i % columns
		var row: int = int(i / columns)
		var icon_pos := Vector2(start_x + float(col) * 21.0, start_y + float(row) * 28.0)
		draw_texture_rect(texture, Rect2(icon_pos, Vector2(20, 20)), false)

func _draw_locked_tag(x: float, y: float, text: String, font: Font) -> void:
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var width: float = text_size.x + 10.0
	draw_rect(Rect2(x - 3.0, y - 10.0, width + 6.0, 17.0), Color("#493322"))
	draw_rect(Rect2(x - 1.0, y - 8.0, width + 2.0, 13.0), Color("#dbc79f"))
	draw_string(font, Vector2(x + 2.0, y + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#60462e"))

func _draw_counter_keeper() -> void:
	var keeper_tex: Texture2D = _textures.get("res://assets/sprites/characters/shopkeeper.png")
	if keeper_tex == null:
		return
	var bob: float = sin(_time_elapsed * 3.2) * 1.5
	draw_texture_rect(keeper_tex, Rect2(515.0, 250.0 + bob, 36.0, 54.0), false)
	var blink: float = 0.55 + absf(sin(_time_elapsed * 1.8)) * 0.45
	draw_rect(Rect2(554, 301, 3, 3), Color(1.0, 0.84, 0.47, blink))

func _draw_ambient_lamps() -> void:
	var pulse: float = 0.7 + sin(_time_elapsed * 2.1) * 0.06
	for lamp_x in [142.0, 326.0, 510.0]:
		draw_rect(Rect2(lamp_x - 17.0, 8.0, 34.0, 5.0), Color(0.97, 0.72, 0.31, 0.07 * pulse))
		draw_rect(Rect2(lamp_x - 11.0, 2.0, 22.0, 5.0), Color(0.99, 0.78, 0.38, 0.12 * pulse))

func _draw_wholesaler_truck(tx: float, ty: float) -> void:
	draw_rect(Rect2(tx + 2, ty + 10, 104, 34), Color("#392a20"))
	draw_rect(Rect2(tx, ty + 4, 74, 34), Color("#496b70"))
	draw_rect(Rect2(tx + 4, ty + 8, 66, 24), Color("#698b83"))
	draw_rect(Rect2(tx + 10, ty + 14, 54, 2), Color("#d6bf86"))
	draw_rect(Rect2(tx + 72, ty + 16, 30, 22), Color("#9b5838"))
	draw_rect(Rect2(tx + 80, ty + 19, 16, 9), Color("#b8d5c7"))
	draw_rect(Rect2(tx + 10, ty + 36, 16, 12), Color("#33241c"))
	draw_rect(Rect2(tx + 82, ty + 36, 16, 12), Color("#33241c"))
	draw_rect(Rect2(tx + 14, ty + 39, 8, 6), Color("#c59b58"))
	draw_rect(Rect2(tx + 86, ty + 39, 8, 6), Color("#c59b58"))

func _draw_interior_walls(shop_lvl: int, font: Font, is_night: bool) -> void:
	var wood_col: Color = Color("#53351f")
	var plaster_col: Color = Color("#dfc99e")
	var wainscot_col: Color = Color("#9a623b")
	if shop_lvl >= 15:
		plaster_col = Color("#e8ddc1")
		wainscot_col = Color("#7a817d")
	elif shop_lvl >= 10:
		plaster_col = Color("#ead5ae")
		wainscot_col = Color("#a9573e")
	elif shop_lvl >= 5:
		plaster_col = Color("#e4d1aa")
		wainscot_col = Color("#aa7146")

	draw_rect(Rect2(10, 12, 640, 366), Color("#241913"))
	draw_rect(Rect2(16, 16, 628, 354), wood_col)
	draw_rect(Rect2(24, 24, 612, 334), plaster_col)
	draw_rect(Rect2(24, 242, 612, 116), wainscot_col)
	draw_rect(Rect2(24, 238, 612, 8), Color("#684127"))
	draw_rect(Rect2(24, 350, 612, 10), Color("#59361f"))
	draw_rect(Rect2(28, 30, 604, 4), Color("#f2dfb6"))

	for beam_x in [30.0, 124.0, 216.0, 406.0, 516.0, 624.0]:
		draw_rect(Rect2(beam_x, 24, 7, 334), _color_with_alpha(Color("#754b2d"), 0.38))
		draw_rect(Rect2(beam_x + 2, 24, 2, 334), _color_with_alpha(Color("#edcf99"), 0.22))
	for row in range(9):
		var scratch_y: float = 40.0 + float(row) * 21.0
		for col in range(13):
			var scratch_x: float = 36.0 + float(col) * 45.0 + float((row % 2) * 9)
			if scratch_x < 570.0 and (row + col) % 3 == 0:
				draw_rect(Rect2(scratch_x, scratch_y, 3, 2), _color_with_alpha(Color("#80613d"), 0.18))

	draw_rect(Rect2(42, 112, 62, 94), Color("#52351f"))
	draw_rect(Rect2(48, 118, 50, 82), Color("#91b7ae"))
	draw_rect(Rect2(51, 122, 44, 34), Color("#b9d1be"))
	draw_rect(Rect2(51, 164, 44, 33), Color("#759893"))
	draw_rect(Rect2(69, 118, 5, 82), Color("#ead5aa"))
	draw_rect(Rect2(48, 156, 50, 5), Color("#ead5aa"))
	draw_rect(Rect2(40, 208, 66, 5), Color("#50331e"))
	draw_rect(Rect2(48, 126, 12, 3), _color_with_alpha(Color("#f4e7c7"), 0.65))

	var title: String = GameCatalog.get_shop_era_title(shop_lvl)
	draw_rect(Rect2(224, 52, 216, 50), Color("#392519"))
	draw_rect(Rect2(230, 48, 204, 46), Color("#b98c4e"))
	draw_rect(Rect2(235, 53, 194, 36), Color("#ead6a9"))
	draw_rect(Rect2(239, 57, 186, 2), _color_with_alpha(Color("#fff1c9"), 0.72))
	var title_size: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_string(font, Vector2(330.0 - title_size.x * 0.5, 76), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#56351f"))
	draw_string(font, Vector2(330.0 - 20.0, 87), "✦  ✦  ✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#a15d37"))

	draw_rect(Rect2(548, 66, 48, 48), Color("#684127"))
	draw_rect(Rect2(552, 70, 40, 40), Color("#ebd6a5"))
	draw_circle(Vector2(572, 90), 14.0, Color("#f8edcf"))
	draw_circle(Vector2(572, 90), 12.0, Color("#8c5937"))
	draw_circle(Vector2(572, 90), 10.0, Color("#f7e8c5"))
	draw_line(Vector2(572, 90), Vector2(572, 82), Color("#57381f"), 2.0)
	draw_line(Vector2(572, 90), Vector2(578, 93), Color("#57381f"), 2.0)

	draw_rect(Rect2(432, 112, 86, 45), Color("#66442a"))
	draw_rect(Rect2(437, 117, 76, 35), Color("#e4c995"))
	draw_string(font, Vector2(446, 130), "BUGÜN TAZE", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#62432a"))
	draw_rect(Rect2(445, 136, 8, 9), Color("#bd4d37"))
	draw_rect(Rect2(457, 136, 8, 9), Color("#86a458"))
	draw_rect(Rect2(469, 136, 8, 9), Color("#e0ad4a"))
	draw_rect(Rect2(481, 136, 8, 9), Color("#7f9b9d"))
	draw_rect(Rect2(493, 136, 8, 9), Color("#a75a48"))
	draw_rect(Rect2(430, 158, 90, 4), Color("#59391f"))

	draw_rect(Rect2(110, 108, 8, 128), Color("#644126"))
	draw_rect(Rect2(112, 110, 4, 124), _color_with_alpha(Color("#e1be7e"), 0.35))
	draw_rect(Rect2(514, 108, 8, 128), Color("#644126"))
	draw_rect(Rect2(516, 110, 4, 124), _color_with_alpha(Color("#e1be7e"), 0.35))

	var notice: String = "GÜN IŞIĞI" if not is_night else "AKŞAM"
	draw_rect(Rect2(34, 218, 74, 14), Color("#6d4730"))
	draw_string(font, Vector2(41, 229), notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f0d7a8"))

func _draw_interior_floor() -> void:
	draw_rect(Rect2(18, 360, 624, 128), Color("#52371f"))
	draw_rect(Rect2(24, 360, 612, 128), Color("#a77a4b"))
	for row in range(6):
		var plank_y: float = 362.0 + float(row) * 21.0
		var plank_col: Color = Color("#b68a58") if row % 2 == 0 else Color("#a77a4b")
		draw_rect(Rect2(25, plank_y, 610, 19), plank_col)
		draw_rect(Rect2(25, plank_y, 610, 2), _color_with_alpha(Color("#68462b"), 0.72))
		var offset: float = 38.0 if row % 2 == 0 else 0.0
		for seam in range(8):
			var seam_x: float = 35.0 + float(seam) * 82.0 + offset
			if seam_x < 634.0:
				draw_rect(Rect2(seam_x, plank_y + 3, 2, 16), _color_with_alpha(Color("#76502f"), 0.68))
		draw_rect(Rect2(50.0 + float(row % 3) * 18.0, plank_y + 6.0, 16, 2), _color_with_alpha(Color("#d2a873"), 0.48))
		draw_rect(Rect2(418.0 + float(row % 2) * 24.0, plank_y + 12.0, 22, 2), _color_with_alpha(Color("#704a2d"), 0.42))

	draw_rect(Rect2(544, 374, 78, 70), Color("#67432a"))
	draw_rect(Rect2(550, 380, 66, 58), Color("#b64f3c"))
	for stripe in range(5):
		var stripe_x: float = 554.0 + float(stripe) * 13.0
		var stripe_col: Color = Color("#ead4a6") if stripe % 2 == 0 else Color("#a74837")
		draw_rect(Rect2(stripe_x, 382, 7, 54), stripe_col)
	draw_rect(Rect2(550, 380, 66, 4), Color("#e7cd99"))
	draw_rect(Rect2(550, 434, 66, 4), Color("#e7cd99"))

func _draw_shop_lighting() -> void:
	for lamp_x in [142.0, 326.0, 510.0]:
		draw_rect(Rect2(lamp_x - 2.0, 24, 4, 36), Color("#5a3922"))
		draw_rect(Rect2(lamp_x - 12.0, 58, 24, 5), Color("#694326"))
		draw_rect(Rect2(lamp_x - 9.0, 54, 18, 7), Color("#c48d43"))
		draw_rect(Rect2(lamp_x - 5.0, 51, 10, 3), Color("#f1cf75"))
		draw_rect(Rect2(lamp_x - 18.0, 66, 36, 2), _color_with_alpha(Color("#f5d686"), 0.16))
		draw_rect(Rect2(lamp_x - 26.0, 70, 52, 2), _color_with_alpha(Color("#f5d686"), 0.09))
		draw_rect(Rect2(lamp_x - 34.0, 74, 68, 2), _color_with_alpha(Color("#f5d686"), 0.05))

func _draw_entrance(is_night: bool) -> void:
	draw_rect(Rect2(572, 194, 54, 174), Color("#4b301e"))
	draw_rect(Rect2(578, 200, 42, 162), Color("#7a4c2b"))
	draw_rect(Rect2(584, 206, 30, 78), Color("#8db1ad") if not is_night else Color("#ddbd78"))
	draw_rect(Rect2(588, 210, 22, 68), Color("#b6d0bc") if not is_night else Color("#f0d993"))
	draw_rect(Rect2(595, 206, 4, 78), Color("#684228"))
	draw_rect(Rect2(584, 284, 30, 72), Color("#9c6337"))
	draw_rect(Rect2(590, 290, 18, 60), Color("#b77c48"))
	draw_rect(Rect2(582, 282, 34, 5), Color("#50321f"))
	draw_rect(Rect2(606, 311, 3, 8), Color("#e6bc61"))
	draw_rect(Rect2(576, 358, 48, 8), Color("#51321f"))
	draw_rect(Rect2(580, 360, 40, 4), Color("#d4a563"))

func _draw_price_tag(x: float, y: float) -> void:
	draw_rect(Rect2(x - 1, y - 1, 16, 10), Color("#654228"))
	draw_rect(Rect2(x, y, 14, 8), Color("#f1dfb8"))
	draw_rect(Rect2(x + 3, y + 2, 8, 2), Color("#8a5834"))

func _color_with_alpha(color: Color, alpha: float) -> Color:
	color.a = alpha
	return color

func _draw_bread_crate(x: float, y: float) -> void:
	draw_rect(Rect2(x + 3, y + 6, 62, 46), _color_with_alpha(Color("#47301e"), 0.48))
	draw_rect(Rect2(x, y, 62, 48), Color("#59391f"))
	draw_rect(Rect2(x + 4, y + 4, 54, 40), Color("#ba864e"))
	draw_rect(Rect2(x + 4, y + 4, 54, 5), Color("#d9a968"))
	draw_rect(Rect2(x + 4, y + 16, 54, 4), Color("#704727"))
	draw_rect(Rect2(x + 4, y + 29, 54, 4), Color("#704727"))
	draw_rect(Rect2(x + 4, y + 41, 54, 4), Color("#704727"))
	for slat_x in [x + 8.0, x + 24.0, x + 40.0, x + 54.0]:
		draw_rect(Rect2(slat_x, y + 4, 3, 40), Color("#d09a5a"))
	_draw_price_tag(x + 39, y + 6)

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
			draw_texture_rect(tex, Rect2(x + 4.0 + float(i) * 18.0, y - 14.0, 20, 20), false)

func _draw_wooden_shelf(x: float, y: float) -> void:
	draw_rect(Rect2(x + 4, y + 8, 72, 104), _color_with_alpha(Color("#3d291b"), 0.48))
	draw_rect(Rect2(x, y, 72, 106), Color("#50331e"))
	draw_rect(Rect2(x + 5, y + 5, 62, 96), Color("#a56d3c"))
	draw_rect(Rect2(x + 7, y + 7, 58, 5), Color("#d7a464"))
	draw_rect(Rect2(x + 8, y + 14, 56, 84), Color("#704728"))
	draw_rect(Rect2(x + 10, y + 14, 4, 82), Color("#cf9959"))
	draw_rect(Rect2(x + 58, y + 14, 4, 82), Color("#cf9959"))
	for row in range(3):
		var sy: float = y + 32.0 + float(row) * 30.0
		draw_rect(Rect2(x + 8, sy, 56, 6), Color("#59391f"))
		draw_rect(Rect2(x + 8, sy, 56, 3), Color("#d9a86c"))
		_draw_price_tag(x + 47, sy + 2)

	if economy == null:
		return
	_draw_product_row_on_shelf("milk", x + 17.0, y + 11.0, 2)
	_draw_product_row_on_shelf("eggs", x + 17.0, y + 41.0, 2)
	var tarhana: Dictionary = economy.get_product_by_id("tarhana")
	if not tarhana.is_empty() and economy.is_product_unlocked(tarhana):
		_draw_product_row_on_shelf("tarhana", x + 17.0, y + 71.0, 2)

func _draw_grocery_rack(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x + 4, y + 8, 96, 104), _color_with_alpha(Color("#3d291b"), 0.48))
	draw_rect(Rect2(x, y, 96, 106), Color("#4b301d"))
	draw_rect(Rect2(x + 5, y + 5, 86, 96), Color("#93633b") if unlocked else Color("#6e533c"))
	draw_rect(Rect2(x + 8, y + 8, 80, 4), Color("#d1a063"))
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		var lbl: String = "ERZAK · SV.10"
		var sz: Vector2 = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		draw_string(font, Vector2(x + 48.0 - sz.x * 0.5, y + 56.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#f0d7a8"))
		return

	for row in range(3):
		var sy: float = y + 32.0 + float(row) * 30.0
		draw_rect(Rect2(x + 8, sy, 80, 6), Color("#59391f"))
		draw_rect(Rect2(x + 8, sy, 80, 3), Color("#d9a86c"))
		_draw_price_tag(x + 69, sy + 2)

	_draw_product_row_on_shelf("tea", x + 17.0, y + 11.0, 2)
	var coffee: Dictionary = economy.get_product_by_id("coffee")
	if not coffee.is_empty() and economy.is_product_unlocked(coffee):
		_draw_product_row_on_shelf("coffee", x + 17.0, y + 41.0, 2)
	var honey: Dictionary = economy.get_product_by_id("honey")
	if not honey.is_empty() and economy.is_product_unlocked(honey):
		_draw_product_row_on_shelf("honey", x + 17.0, y + 71.0, 2)

func _draw_product_row_on_shelf(pid: String, start_x: float, top_y: float, max_icons: int) -> void:
	var prod: Dictionary = economy.get_product_by_id(pid)
	if prod.is_empty():
		return
	var cap: float = maxf(1.0, float(GameCatalog.get_product_capacity(prod, economy.shop_level)))
	var ratio: float = clampf(float(prod["stock"]) / cap, 0.0, 1.0)
	var count: int = int(ceil(ratio * float(max_icons)))
	var tex: Texture2D = _textures.get(str(prod["icon"]))
	if tex == null:
		return
	for i in range(count):
		draw_texture_rect(tex, Rect2(start_x + float(i) * 26.0, top_y, 20, 20), false)

func _draw_glass_cooler(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x + 4, y + 7, 62, 128), _color_with_alpha(Color("#3f2d20"), 0.52))
	draw_rect(Rect2(x, y, 60, 126), Color("#39494a"))
	draw_rect(Rect2(x + 3, y + 3, 54, 120), Color("#a5a18a"))
	draw_rect(Rect2(x + 6, y + 6, 48, 15), Color("#a83e31") if unlocked else Color("#6e7a7d"))
	draw_rect(Rect2(x + 8, y + 8, 44, 3), Color("#df7860"))
	draw_rect(Rect2(x + 8, y + 17, 44, 2), Color("#553529"))
	if not unlocked:
		draw_rect(Rect2(x + 6, y + 24, 48, 92), Color("#7d8b8e"))
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 14, y + 74), "SV.2", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f1dfb8"))
		return

	draw_rect(Rect2(x + 6, y + 24, 48, 92), Color("#9bc4c1"))
	draw_rect(Rect2(x + 9, y + 27, 4, 84), _color_with_alpha(Color("#d5e1c8"), 0.62))
	draw_rect(Rect2(x + 7, y + 54, 46, 4), Color("#506a6a"))
	draw_rect(Rect2(x + 7, y + 84, 46, 4), Color("#506a6a"))
	draw_rect(Rect2(x + 48, y + 30, 2, 80), _color_with_alpha(Color("#e8e3c9"), 0.7))
	draw_rect(Rect2(x + 46, y + 64, 3, 12), Color("#d4b568"))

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
	draw_rect(Rect2(x + 3, y + 7, 62, 56), _color_with_alpha(Color("#47301e"), 0.45))
	draw_rect(Rect2(x, y + 8, 58, 48), Color("#57391f"))
	draw_rect(Rect2(x + 3, y + 11, 52, 40), Color("#ba864e"))
	draw_rect(Rect2(x + 3, y + 11, 52, 5), Color("#d4a367"))
	draw_rect(Rect2(x + 3, y + 38, 52, 4), Color("#704727"))
	draw_rect(Rect2(x + 7, y + 45, 3, 10), Color("#d3a465"))
	draw_rect(Rect2(x + 48, y + 45, 3, 10), Color("#d3a465"))
	_draw_price_tag(x + 35, y + 4)
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 13, y + 35), "SV.3", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f0d7a8"))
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
			draw_texture_rect(tex, Rect2(x + 2.0 + float(i) * 18.0, y - 1.0, 20, 20), false)

func _draw_deli_counter(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x + 2, y + 24, 52, 52), _color_with_alpha(Color("#49301e"), 0.46))
	draw_rect(Rect2(x, y + 18, 52, 52), Color("#59391f"))
	draw_rect(Rect2(x + 4, y + 23, 44, 42), Color("#a46d3b"))
	draw_rect(Rect2(x - 3, y + 13, 58, 10), Color("#50351f"))
	draw_rect(Rect2(x, y + 13, 52, 6), Color("#e0bd7d"))
	draw_rect(Rect2(x + 4, y + 15, 44, 2), _color_with_alpha(Color("#fff0c8"), 0.72))
	draw_rect(Rect2(x + 7, y + 25, 38, 21), Color("#a8c4b7"))
	draw_rect(Rect2(x + 10, y + 28, 32, 15), Color("#d2ded0"))
	_draw_price_tag(x + 20, y + 48)
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 10, y + 58), "SV.4", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f0d7a8"))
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
			draw_texture_rect(tex, Rect2(x + 5.0 + float(i) * 22.0, y + 27.0, 19, 19), false)

func _draw_nuts_corner(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x + 3, y + 6, 48, 58), _color_with_alpha(Color("#49301e"), 0.42))
	draw_rect(Rect2(x, y + 3, 48, 56), Color("#57391f"))
	draw_rect(Rect2(x + 3, y + 6, 42, 48), Color("#b57b45"))
	draw_rect(Rect2(x + 5, y + 8, 38, 5), Color("#d4a367"))
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 7, y + 36), "SV.7", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f0d7a8"))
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
			draw_texture_rect(tex, Rect2(x + 4.0 + float(i) * 22.0, y + 18.0, 20, 20), false)

func _draw_hardware_corner(x: float, y: float, unlocked: bool) -> void:
	draw_rect(Rect2(x + 3, y + 12, 46, 58), _color_with_alpha(Color("#49301e"), 0.42))
	draw_rect(Rect2(x, y + 8, 46, 56), Color("#50331e"))
	draw_rect(Rect2(x + 3, y + 11, 40, 48), Color("#8c5832"))
	draw_rect(Rect2(x + 6, y + 14, 34, 3), Color("#d0a063"))
	if not unlocked:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(x + 5, y + 42), "SV.15", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#f0d7a8"))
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
			draw_texture_rect(tex, Rect2(x + 5.0 + float(i) * 20.0, y + 20.0, 18, 20), false)

func _draw_main_counter_and_shopkeeper(x: float, y: float) -> void:
	var keeper_tex: Texture2D = _textures.get("res://assets/sprites/characters/shopkeeper.png")
	var bob: float = sin(_time_elapsed * 3.2) * 1.5
	if keeper_tex != null:
		draw_texture_rect(keeper_tex, Rect2(x + 29.0, y - 48.0 + bob, 36, 54), false)

	draw_rect(Rect2(x + 2, y + 12, 84, 66), _color_with_alpha(Color("#49301e"), 0.5))
	draw_rect(Rect2(x, y + 4, 82, 68), Color("#54361f"))
	draw_rect(Rect2(x + 5, y + 10, 72, 56), Color("#a3683b"))
	draw_rect(Rect2(x + 8, y + 14, 66, 4), Color("#cf9655"))
	draw_rect(Rect2(x + 8, y + 58, 66, 5), Color("#694124"))
	draw_rect(Rect2(x - 3, y, 88, 12), Color("#684326"))
	draw_rect(Rect2(x - 2, y + 1, 86, 6), Color("#e0b277"))
	draw_rect(Rect2(x + 5, y + 7, 72, 3), Color("#f0d29a"))

	draw_rect(Rect2(x + 11, y - 18, 32, 20), Color("#3d493e"))
	draw_rect(Rect2(x + 14, y - 15, 26, 13), Color("#b9d1c2"))
	draw_rect(Rect2(x + 17, y - 12, 4, 7), Color("#e8f0db"))
	draw_rect(Rect2(x + 9, y + 1, 36, 4), Color("#d4b46a"))

	var tilt: float = sin(_time_elapsed * 2.4) * 1.5
	draw_rect(Rect2(x + 57, y - 15, 3, 20), Color("#d9a94e"))
	draw_line(Vector2(x + 47, y - 14 + tilt), Vector2(x + 70, y - 14 - tilt), Color("#d9a94e"), 3.0)
	draw_rect(Rect2(x + 44, y - 11 + tilt, 8, 4), Color("#f2cf7e"))
	draw_rect(Rect2(x + 66, y - 11 - tilt, 8, 4), Color("#f2cf7e"))

	draw_rect(Rect2(x + 62, y - 3, 15, 6), Color("#8c382b"))
	draw_rect(Rect2(x + 63, y - 4, 13, 2), Color("#fff5db"))

func _draw_customer_agent(c: CustomerAgent, font: Font) -> void:
	var bob: float = absf(sin(c.walk_phase)) * 2.5
	var sway: float = sin(c.walk_phase * 0.5) * 1.2 if c.walk_phase > 0.0 else 0.0
	var body_x: float = c.x + sway
	var draw_rect_area := Rect2(body_x - 18.0, c.y - 48.0 - bob, 36.0, 54.0)
	draw_rect(Rect2(body_x - 12.0, c.y + 1.0, 24.0, 3.0), _color_with_alpha(Color("#30241b"), 0.48))
	draw_rect(Rect2(body_x - 8.0, c.y + 4.0, 16.0, 2.0), _color_with_alpha(Color("#30241b"), 0.24))
	if c.texture != null:
		if c.facing_left:
			draw_texture_rect(c.texture, Rect2(body_x + 18.0, c.y - 48.0 - bob, -36.0, 54.0), false)
		else:
			draw_texture_rect(c.texture, draw_rect_area, false)

	if c.got_item and c.product_icon != null:
		var hold_x: float = body_x - 16.0 if c.facing_left else body_x + 2.0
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
		var bx: float = clampf(body_x - bw * 0.5, 6.0, VIRTUAL_W - bw - 6.0)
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
