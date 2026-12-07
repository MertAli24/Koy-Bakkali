class_name EconomyManager
extends RefCounted

signal state_changed
signal customer_spawn_requested(customer_def: Dictionary, product_def: Dictionary)
signal sale_succeeded(product_id: String, product_name: String, amount: int, station_id: String, is_veresiye: bool)
signal sale_missed(product_id: String, product_name: String, station_id: String)
signal shop_upgraded(new_level: int)
signal shop_stage_changed(stage_index: int, new_level: int)
signal truck_delivery_triggered
signal event_started(event_def: Dictionary)
signal event_ended
signal status_updated(message: String)

const SAVE_PATH: String = "user://koy_bakkali_save.cfg"
const CAFE_BUSINESS_ID: String = "koy_kahvesi"
const BAKERY_BUSINESS_ID: String = "koy_firini"
const OFFLINE_CAP_SECONDS: int = 8 * 60 * 60
const MAX_SHOP_LEVEL: int = 20
const MAX_PRODUCT_LEVEL: int = 15
const BASE_SHOP_UPGRADE_COST: int = 250
const PRESTIGE_MIN_SHOP_LEVEL: int = 15

var cash: int = 360
var lifetime_earnings: int = 360
var shop_level: int = 1
var total_sales: int = 0
var missed_sales: int = 0
var veresiye_collected: int = 0
var quests_completed: int = 0
var prestige_stars: int = 0
var muted: bool = false
var music_muted: bool = false

var products: Array[Dictionary] = []
var staff_levels: Dictionary = {
	"apprentice": 0,
	"cashier": 0,
	"driver": 0
}
var veresiye_entries: Array[Dictionary] = []
var unlocked_achievements: Dictionary = {}
var active_quest: Dictionary = {}
var business_ownership: Dictionary = {}
var business_banked_cash: Dictionary = {}
var business_purchased_at: Dictionary = {}
var cafe_stage: int = 1
var bakery_stage: int = 1
var bakery_flour_stock: int = 0
var bakery_bread_stock: int = 0
var bakery_production_remaining: float = 0.0
var bakery_production_duration: float = 0.0
var _business_income_fractional: Dictionary = {}

var active_event: Dictionary = {}
var event_time_left: float = 0.0
var _event_cooldown: float = 32.0

var day_time: float = 0.18
var _spawn_clock: float = 1.2
var _apprentice_clock: float = 2.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	products = GameCatalog.create_initial_products()
	for business_id in GameCatalog.BUSINESS_DEFS:
		business_ownership[business_id] = false
		business_banked_cash[business_id] = 0
		business_purchased_at[business_id] = 0
		_business_income_fractional[business_id] = 0.0
	_generate_new_quest()

func tick(delta: float, active_customer_count: int) -> void:
	day_time = fmod(day_time + delta / 180.0, 1.0)

	if not active_event.is_empty():
		event_time_left -= delta
		if event_time_left <= 0.0:
			active_event = {}
			event_time_left = 0.0
			_event_cooldown = _rng.randf_range(42.0, 68.0)
			event_ended.emit()
			status_updated.emit("Köy etkinliği sona erdi, dükkan normal temposuna döndü.")
			state_changed.emit()
	else:
		_event_cooldown -= delta
		if _event_cooldown <= 0.0 and shop_level >= 2:
			_trigger_random_event()

	var any_veresiye_changed: bool = false
	for entry in veresiye_entries:
		if float(entry["remaining"]) > 0.0:
			entry["remaining"] = maxf(0.0, float(entry["remaining"]) - delta)
			if float(entry["remaining"]) <= 0.0:
				any_veresiye_changed = true
	if any_veresiye_changed:
		state_changed.emit()

	var app_lvl: int = int(staff_levels.get("apprentice", 0))
	if app_lvl > 0:
		var check_interval: float = maxf(1.2, 4.5 - float(app_lvl) * 0.3)
		_apprentice_clock += delta
		if _apprentice_clock >= check_interval:
			_apprentice_clock = 0.0
			_run_apprentice_auto_restock()

	var interval: float = get_customer_spawn_interval()
	_spawn_clock += delta
	if _spawn_clock >= interval:
		_spawn_clock -= interval
		if active_customer_count < get_max_concurrent_customers():
			_dispatch_next_customer()

func tick_business_income(delta: float) -> void:
	_accrue_business_income(delta)

func _trigger_random_event() -> void:
	var ev: Dictionary = GameCatalog.EVENT_DEFS[_rng.randi_range(0, GameCatalog.EVENT_DEFS.size() - 1)]
	active_event = ev.duplicate(true)
	event_time_left = float(ev["duration"])
	event_started.emit(active_event)
	status_updated.emit("%s — %s" % [ev["title"], ev["desc"]])
	state_changed.emit()

func _run_apprentice_auto_restock() -> void:
	for i in range(products.size()):
		var prod: Dictionary = products[i]
		if not is_product_unlocked(prod):
			continue
		var cap: int = GameCatalog.get_product_capacity(prod, shop_level)
		var stock: int = int(prod["stock"])
		if float(stock) <= float(cap) * 0.25:
			var cost: int = get_discounted_restock_cost(prod)
			if cash >= cost:
				cash -= cost
				var added: int = mini(int(prod["pack_size"]), cap - stock)
				prod["stock"] = stock + added
				status_updated.emit("Çırak Ali azalan %s rafını otomatik doldurdu!" % prod["name"])
				state_changed.emit()
				break

func get_customer_spawn_interval() -> float:
	var stage: Dictionary = GameCatalog.get_shop_stage_definition(shop_level)
	var base_iv: float = maxf(
		float(stage["min_spawn_interval"]),
		5.8 * pow(0.91, float(shop_level - 1))
	)
	if not active_event.is_empty():
		base_iv *= float(active_event.get("spawn_mult", 1.0))
	return maxf(1.0, base_iv)

func get_max_concurrent_customers() -> int:
	var stage: Dictionary = GameCatalog.get_shop_stage_definition(shop_level)
	var base_max: int = mini(6, 2 + int(shop_level / 3))
	base_max = mini(8, base_max + int(stage["customer_capacity_bonus"]))
	if not active_event.is_empty() and str(active_event.get("id", "")) == "friday_market":
		base_max += 2
	return base_max

func get_cashier_pay_duration() -> float:
	var c_lvl: int = int(staff_levels.get("cashier", 0))
	return maxf(0.16, 0.48 - float(c_lvl) * 0.03)

func get_restock_discount_ratio() -> float:
	var d_lvl: int = int(staff_levels.get("driver", 0))
	var ratio: float = float(d_lvl) * 0.03
	if not active_event.is_empty():
		var ev_mult: float = float(active_event.get("cost_mult", 1.0))
		if ev_mult < 1.0:
			ratio += (1.0 - ev_mult)
	return clampf(ratio, 0.0, 0.50)

func get_discounted_restock_cost(product: Dictionary) -> int:
	var base_cost: int = GameCatalog.get_base_restock_cost(product)
	var disc: float = get_restock_discount_ratio()
	return maxi(1, int(round(float(base_cost) * (1.0 - disc))))

func get_prestige_multiplier() -> float:
	return 1.0 + float(prestige_stars) * 0.15

func get_shop_upgrade_cost() -> int:
	return _get_shop_upgrade_cost_at_level(shop_level)

func _get_shop_upgrade_cost_at_level(level: int) -> int:
	return int(round(float(BASE_SHOP_UPGRADE_COST) * pow(1.78, float(level - 1))))

func is_business_owned(business_id: String) -> bool:
	return bool(business_ownership.get(business_id, false))

func get_business_banked_cash(business_id: String) -> int:
	return maxi(0, int(business_banked_cash.get(business_id, 0)))

func get_cafe_stage_definition() -> Dictionary:
	return GameCatalog.get_cafe_stage_definition(cafe_stage)

func is_max_cafe_stage() -> bool:
	return cafe_stage >= GameCatalog.CAFE_STAGES.size()

func get_cafe_stage_upgrade_cost() -> int:
	if not is_business_owned(CAFE_BUSINESS_ID) or is_max_cafe_stage():
		return 0
	return int(GameCatalog.get_cafe_stage_definition(cafe_stage + 1)["upgrade_cost"])

func can_upgrade_cafe_stage() -> bool:
	return (
		is_business_owned(CAFE_BUSINESS_ID)
		and not is_max_cafe_stage()
		and cash >= get_cafe_stage_upgrade_cost()
	)

func upgrade_cafe_stage() -> bool:
	if not is_business_owned(CAFE_BUSINESS_ID):
		status_updated.emit("Önce Köy Kahvesi'ni satın almalısın.")
		return false
	if is_max_cafe_stage():
		status_updated.emit("Köy Kahvesi en yüksek aşamada.")
		return false

	var cost: int = get_cafe_stage_upgrade_cost()
	if cash < cost:
		status_updated.emit("Kahvehane geliştirmesi için ₺%s gerekiyor." % cost)
		return false

	cash -= cost
	cafe_stage += 1
	var stage_definition: Dictionary = get_cafe_stage_definition()
	status_updated.emit("%s açıldı!" % stage_definition["title"])
	state_changed.emit()
	return true

func get_bakery_stage_definition() -> Dictionary:
	var stage_index: int = clampi(bakery_stage, 1, GameCatalog.BAKERY_STAGES.size())
	return GameCatalog.BAKERY_STAGES[stage_index - 1]

func is_max_bakery_stage() -> bool:
	return bakery_stage >= GameCatalog.BAKERY_STAGES.size()

func get_bakery_stage_upgrade_cost() -> int:
	if not is_business_owned(BAKERY_BUSINESS_ID) or is_max_bakery_stage():
		return 0
	return int(GameCatalog.BAKERY_STAGES[bakery_stage]["upgrade_cost"])

func can_upgrade_bakery_stage() -> bool:
	return (
		is_business_owned(BAKERY_BUSINESS_ID)
		and not is_max_bakery_stage()
		and cash >= get_bakery_stage_upgrade_cost()
	)

func upgrade_bakery_stage() -> bool:
	if not is_business_owned(BAKERY_BUSINESS_ID):
		status_updated.emit("Önce Köy Fırını'nı satın almalısın.")
		return false
	if is_max_bakery_stage():
		status_updated.emit("Köy Fırını en yüksek aşamada.")
		return false

	var cost: int = get_bakery_stage_upgrade_cost()
	if cash < cost:
		status_updated.emit("Fırın geliştirmesi için ₺%s gerekiyor." % cost)
		return false

	cash -= cost
	bakery_stage += 1
	status_updated.emit("%s açıldı!" % get_bakery_stage_definition()["title"])
	state_changed.emit()
	return true

func get_bakery_production_time() -> float:
	return float(get_bakery_stage_definition()["production_time"])

func get_bakery_flour_pack_cost() -> int:
	return GameCatalog.BAKERY_FLOUR_PACK_COST

func get_bakery_bread_sale_price() -> int:
	return maxi(1, int(round(float(GameCatalog.BAKERY_BREAD_PRICE) * get_prestige_multiplier())))

func purchase_bakery_flour() -> bool:
	if not is_business_owned(BAKERY_BUSINESS_ID):
		status_updated.emit("Önce Köy Fırını'nı satın almalısın.")
		return false
	var cost: int = get_bakery_flour_pack_cost()
	if cash < cost:
		status_updated.emit("Un çuvalı için ₺%s gerekiyor." % cost)
		return false

	cash -= cost
	bakery_flour_stock += GameCatalog.BAKERY_FLOUR_PACK_SIZE
	_advance_quest("restock", 1)
	status_updated.emit("Fırına %s çuval un geldi." % GameCatalog.BAKERY_FLOUR_PACK_SIZE)
	state_changed.emit()
	return true

func start_bakery_production() -> bool:
	if not is_business_owned(BAKERY_BUSINESS_ID):
		return false
	if bakery_production_remaining > 0.0:
		return false
	if bakery_flour_stock <= 0:
		status_updated.emit("Ekmek üretmek için un kalmadı.")
		return false

	bakery_flour_stock -= 1
	bakery_production_duration = get_bakery_production_time()
	bakery_production_remaining = bakery_production_duration
	status_updated.emit("Odun fırınına ekmek verildi.")
	state_changed.emit()
	return true

func advance_bakery_production(delta: float) -> void:
	if not is_business_owned(BAKERY_BUSINESS_ID) or bakery_production_remaining <= 0.0:
		return

	bakery_production_remaining = maxf(0.0, bakery_production_remaining - delta)
	if bakery_production_remaining > 0.0:
		return

	bakery_production_duration = 0.0
	bakery_bread_stock += 1
	status_updated.emit("Taze ekmek hazır; müşteriye dokunarak satabilirsin.")
	state_changed.emit()

func try_sell_bakery_bread() -> int:
	if not is_business_owned(BAKERY_BUSINESS_ID) or bakery_bread_stock <= 0:
		return 0

	bakery_bread_stock -= 1
	var amount: int = get_bakery_bread_sale_price()
	cash += amount
	lifetime_earnings += amount
	total_sales += 1
	_advance_quest("sales", 1)
	_advance_quest("earn", amount)
	_check_achievements()
	status_updated.emit("Taze ekmek ₺%s karşılığında satıldı." % amount)
	state_changed.emit()
	return amount

func get_business_purchase_cost(business_id: String) -> int:
	var business_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(business_id, {})
	if business_def.is_empty():
		return 0
	if business_id == BAKERY_BUSINESS_ID:
		return int(GameCatalog.BAKERY_STAGES[0]["purchase_cost"])
	if business_def.has("purchase_cost"):
		return int(business_def["purchase_cost"])
	return _get_shop_upgrade_cost_at_level(int(business_def["price_basis_shop_level"]))

func _business_prerequisites_met(business_def: Dictionary) -> bool:
	for required_id_variant in business_def.get("required_businesses", []):
		if not is_business_owned(str(required_id_variant)):
			return false
	return true

func can_purchase_business(business_id: String) -> bool:
	var business_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(business_id, {})
	if business_def.is_empty() or is_business_owned(business_id):
		return false
	return (
		shop_level >= int(business_def["unlock_shop_level"])
		and _business_prerequisites_met(business_def)
		and cash >= get_business_purchase_cost(business_id)
	)

func purchase_business(business_id: String) -> bool:
	var business_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(business_id, {})
	if business_def.is_empty():
		status_updated.emit("Bu işletme bulunamadı.")
		return false
	if is_business_owned(business_id):
		status_updated.emit("%s zaten sana ait." % business_def["name"])
		return false
	if shop_level < int(business_def["unlock_shop_level"]):
		status_updated.emit("%s için Bakkalın %s. seviyeye ulaşmalı." % [
			business_def["name"],
			business_def["unlock_shop_level"]
		])
		return false
	if not _business_prerequisites_met(business_def):
		for required_id_variant in business_def.get("required_businesses", []):
			var required_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(str(required_id_variant), {})
			if not required_def.is_empty() and not is_business_owned(str(required_id_variant)):
				status_updated.emit("%s için önce %s'ni satın almalısın." % [
					business_def["name"],
					required_def["name"]
				])
				return false
		return false

	var cost: int = get_business_purchase_cost(business_id)
	if cash < cost:
		status_updated.emit("%s için ₺%s gerekiyor." % [business_def["name"], cost])
		return false

	cash -= cost
	business_ownership[business_id] = true
	business_banked_cash[business_id] = 0
	business_purchased_at[business_id] = int(Time.get_unix_time_from_system())
	if business_id == CAFE_BUSINESS_ID:
		cafe_stage = 1
	elif business_id == BAKERY_BUSINESS_ID:
		bakery_stage = 1
		bakery_flour_stock = GameCatalog.BAKERY_STARTING_FLOUR
		bakery_bread_stock = 0
		bakery_production_remaining = 0.0
		bakery_production_duration = 0.0
	_business_income_fractional[business_id] = 0.0
	status_updated.emit("%s satın alındı! Geliri haritadan toplayabilirsin." % business_def["name"])
	state_changed.emit()
	return true

func collect_business_income(business_id: String) -> int:
	if not is_business_owned(business_id):
		return 0
	var amount: int = get_business_banked_cash(business_id)
	if amount <= 0:
		return 0

	business_banked_cash[business_id] = 0
	cash += amount
	lifetime_earnings += amount
	_advance_quest("earn", amount)
	status_updated.emit("%s kasasından ₺%s topladın." % [
		GameCatalog.BUSINESS_DEFS[business_id]["name"],
		amount
	])
	_check_achievements()
	state_changed.emit()
	return amount

func _get_business_bank_cap(business_id: String) -> int:
	var business_def: Dictionary = GameCatalog.BUSINESS_DEFS.get(business_id, {})
	if business_def.is_empty():
		return 0
	return int(business_def["income_per_hour"]) * int(business_def["bank_cap_hours"])

func _accrue_business_income(seconds: float, period_start: int = -1) -> int:
	if seconds <= 0.0:
		return 0

	var total_added: int = 0
	for business_id_variant in GameCatalog.BUSINESS_DEFS:
		var business_id: String = str(business_id_variant)
		if not is_business_owned(business_id):
			continue
		var cap: int = _get_business_bank_cap(business_id)
		var banked: int = get_business_banked_cash(business_id)
		if banked >= cap:
			_business_income_fractional[business_id] = 0.0
			continue

		var business_def: Dictionary = GameCatalog.BUSINESS_DEFS[business_id]
		var accrual_seconds: float = seconds
		var purchased_at: int = int(business_purchased_at.get(business_id, 0))
		if period_start >= 0 and purchased_at > 0:
			accrual_seconds = maxf(
				0.0,
				float(period_start) + seconds - maxf(float(period_start), float(purchased_at))
			)
		if accrual_seconds <= 0.0:
			continue
		var remainder: float = float(_business_income_fractional.get(business_id, 0.0))
		var exact_income: float = (
			float(business_def["income_per_hour"]) * accrual_seconds / 3600.0
			+ remainder
		)
		var added: int = mini(cap - banked, int(floor(exact_income)))
		business_banked_cash[business_id] = banked + added
		_business_income_fractional[business_id] = exact_income - float(int(floor(exact_income)))
		if int(business_banked_cash[business_id]) >= cap:
			_business_income_fractional[business_id] = 0.0
		total_added += added
	return total_added

func is_max_shop_level() -> bool:
	return shop_level >= MAX_SHOP_LEVEL

func is_product_unlocked(product: Dictionary) -> bool:
	return shop_level >= int(product["unlock_shop_level"])

func get_unlocked_products() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p in products:
		if is_product_unlocked(p):
			result.append(p)
	return result

func get_product_by_id(product_id: String) -> Dictionary:
	for p in products:
		if str(p["id"]) == product_id:
			return p
	return {}

func get_station_stock_ratio(station_id: String) -> float:
	var total_stock: int = 0
	var total_cap: int = 0
	for p in products:
		if str(p["station"]) == station_id and is_product_unlocked(p):
			total_stock += int(p["stock"])
			total_cap += GameCatalog.get_product_capacity(p, shop_level)
	if total_cap <= 0:
		return 0.0
	return clampf(float(total_stock) / float(total_cap), 0.0, 1.0)

func has_any_empty_unlocked_shelf() -> bool:
	for p in products:
		if is_product_unlocked(p) and int(p["stock"]) <= 0:
			return true
	return false

func has_ready_veresiye() -> bool:
	for e in veresiye_entries:
		if float(e["remaining"]) <= 0.0:
			return true
	return false

func _dispatch_next_customer() -> void:
	var unlocked_customers: Array[Dictionary] = []
	for c in GameCatalog.CUSTOMER_TYPES:
		if shop_level >= int(c["unlock_shop_level"]):
			unlocked_customers.append(c)
	if unlocked_customers.is_empty():
		return

	var customer_def: Dictionary = unlocked_customers[_rng.randi_range(0, unlocked_customers.size() - 1)]
	if not active_event.is_empty() and str(active_event.get("id", "")) == "school_out":
		for c in unlocked_customers:
			if str(c["id"]) in ["student", "kid"] and _rng.randf() < 0.65:
				customer_def = c
				break

	var prefs: Array = customer_def["preferences"]
	var valid_products: Array[Dictionary] = []
	for pref_id in prefs:
		var prod: Dictionary = get_product_by_id(str(pref_id))
		if not prod.is_empty() and is_product_unlocked(prod):
			valid_products.append(prod)

	if valid_products.is_empty():
		valid_products = get_unlocked_products()
	if valid_products.is_empty():
		return

	var chosen_product: Dictionary = valid_products[_rng.randi_range(0, valid_products.size() - 1)]
	customer_spawn_requested.emit(customer_def, chosen_product)

func try_fulfill_shelf_pickup(product_id: String) -> bool:
	var prod: Dictionary = get_product_by_id(product_id)
	if prod.is_empty():
		return false
	var prod_name: String = str(prod["name"])
	var station_id: String = str(prod["station"])
	if int(prod["stock"]) > 0:
		prod["stock"] = int(prod["stock"]) - 1
		state_changed.emit()
		return true
	else:
		missed_sales += 1
		status_updated.emit("Müşteri %s bulamadı! Toptancıdan sipariş ver." % prod_name)
		sale_missed.emit(product_id, prod_name, station_id)
		state_changed.emit()
		return false

func complete_counter_payment(product_id: String, customer_def: Dictionary = {}) -> void:
	var prod: Dictionary = get_product_by_id(product_id)
	if prod.is_empty():
		return
	var base_p: float = float(GameCatalog.get_product_price(prod))
	var tip_mult: float = float(customer_def.get("tip_mult", 1.0))
	var cashier_bonus: float = 1.0 + float(staff_levels.get("cashier", 0)) * 0.04
	var event_mult: float = float(active_event.get("price_mult", 1.0)) if not active_event.is_empty() else 1.0
	var prestige_mult: float = get_prestige_multiplier()

	var final_amount: int = maxi(1, int(round(base_p * tip_mult * cashier_bonus * event_mult * prestige_mult)))
	var prod_name: String = str(prod["name"])
	var station_id: String = str(prod["station"])
	var cust_name: String = str(customer_def.get("name", "Köylü"))

	total_sales += 1
	_advance_quest("sales", 1)
	_advance_quest("product:" + product_id, 1)

	if shop_level >= 2 and veresiye_entries.size() < 8 and _rng.randf() < 0.16:
		var veresiye_total: int = int(round(float(final_amount) * 1.30))
		veresiye_entries.append({
			"customer": cust_name,
			"product": prod_name,
			"amount": veresiye_total,
			"remaining": _rng.randf_range(35.0, 65.0)
		})
		status_updated.emit("%s %s aldı ve veresiye yazdırdı (₺%s)." % [cust_name, prod_name, veresiye_total])
		sale_succeeded.emit(product_id, prod_name, veresiye_total, station_id, true)
	else:
		cash += final_amount
		lifetime_earnings += final_amount
		_advance_quest("earn", final_amount)
		status_updated.emit("%s satıldı! Kasaya +₺%s girdi." % [prod_name, final_amount])
		sale_succeeded.emit(product_id, prod_name, final_amount, station_id, false)

	_check_achievements()
	state_changed.emit()

func collect_veresiye(index: int) -> bool:
	if index < 0 or index >= veresiye_entries.size():
		return false
	var entry: Dictionary = veresiye_entries[index]
	if float(entry["remaining"]) > 0.0:
		return false
	var amount: int = int(entry["amount"])
	cash += amount
	lifetime_earnings += amount
	veresiye_collected += 1
	_advance_quest("earn", amount)
	veresiye_entries.remove_at(index)
	status_updated.emit("%s veresiye borcunu ödedi: +₺%s!" % [entry["customer"], amount])
	_check_achievements()
	state_changed.emit()
	return true

func collect_all_ready_veresiye() -> int:
	var total_got: int = 0
	for i in range(veresiye_entries.size() - 1, -1, -1):
		if float(veresiye_entries[i]["remaining"]) <= 0.0:
			var amt: int = int(veresiye_entries[i]["amount"])
			total_got += amt
			veresiye_collected += 1
			veresiye_entries.remove_at(i)
	if total_got > 0:
		cash += total_got
		lifetime_earnings += total_got
		_advance_quest("earn", total_got)
		status_updated.emit("Vadesi dolan tüm veresiyeler tahsil edildi: +₺%s!" % total_got)
		_check_achievements()
		state_changed.emit()
	return total_got

func restock_product(index: int) -> bool:
	if index < 0 or index >= products.size():
		return false
	var prod: Dictionary = products[index]
	if not is_product_unlocked(prod):
		return false
	var cap: int = GameCatalog.get_product_capacity(prod, shop_level)
	var current_stock: int = int(prod["stock"])
	if current_stock >= cap:
		status_updated.emit("%s rafı zaten tamamen dolu." % prod["name"])
		return false
	var cost: int = get_discounted_restock_cost(prod)
	if cash < cost:
		status_updated.emit("Sipariş için ₺%s gerekiyor." % cost)
		return false

	cash -= cost
	var added: int = mini(int(prod["pack_size"]), cap - current_stock)
	prod["stock"] = current_stock + added
	_advance_quest("restock", 1)
	truck_delivery_triggered.emit()
	status_updated.emit("Toptancıdan %s adet %s geldi." % [added, prod["name"]])
	state_changed.emit()
	return true

func restock_product_full(index: int) -> int:
	if index < 0 or index >= products.size():
		return 0
	var prod: Dictionary = products[index]
	if not is_product_unlocked(prod):
		return 0
	var packs_bought: int = 0
	var cap: int = GameCatalog.get_product_capacity(prod, shop_level)
	var cost: int = get_discounted_restock_cost(prod)
	while int(prod["stock"]) < cap and cash >= cost:
		cash -= cost
		var added: int = mini(int(prod["pack_size"]), cap - int(prod["stock"]))
		prod["stock"] = int(prod["stock"]) + added
		packs_bought += 1
		_advance_quest("restock", 1)
	if packs_bought > 0:
		truck_delivery_triggered.emit()
		status_updated.emit("%s rafı tamamen dolduruldu!" % prod["name"])
		state_changed.emit()
	return packs_bought

func restock_all_affordable() -> int:
	var count: int = 0
	for i in range(products.size()):
		var prod: Dictionary = products[i]
		if not is_product_unlocked(prod):
			continue
		var cap: int = GameCatalog.get_product_capacity(prod, shop_level)
		if int(prod["stock"]) < cap and cash >= get_discounted_restock_cost(prod):
			if restock_product(i):
				count += 1
	if count > 0:
		status_updated.emit("%s ürünün stoğu yenilendi!" % count)
	return count

func upgrade_product_shelf(index: int) -> bool:
	if index < 0 or index >= products.size():
		return false
	var prod: Dictionary = products[index]
	if not is_product_unlocked(prod):
		return false
	var lvl: int = int(prod.get("level", 1))
	if lvl >= MAX_PRODUCT_LEVEL:
		return false
	var cost: int = GameCatalog.get_product_upgrade_cost(prod)
	if cash < cost:
		status_updated.emit("Reyon geliştirme için ₺%s gerekiyor." % cost)
		return false

	cash -= cost
	prod["level"] = lvl + 1
	status_updated.emit("%s reyonu Sv.%s oldu! Kapasite ve kâr arttı." % [prod["name"], prod["level"]])
	state_changed.emit()
	return true

func upgrade_staff(staff_id: String) -> bool:
	var def: Dictionary = {}
	for s in GameCatalog.STAFF_DEFS:
		if str(s["id"]) == staff_id:
			def = s
			break
	if def.is_empty():
		return false
	if shop_level < int(def["unlock_shop_level"]):
		return false
	var cur_lvl: int = int(staff_levels.get(staff_id, 0))
	if cur_lvl >= int(def["max_level"]):
		return false
	var cost: int = GameCatalog.get_staff_upgrade_cost(def, cur_lvl)
	if cash < cost:
		status_updated.emit("%s için ₺%s gerekiyor." % [def["name"], cost])
		return false

	cash -= cost
	staff_levels[staff_id] = cur_lvl + 1
	status_updated.emit("%s Sv.%s seviyesine yükseldi!" % [def["name"], cur_lvl + 1])
	_check_achievements()
	state_changed.emit()
	return true

func upgrade_shop() -> bool:
	if is_max_shop_level():
		return false
	var cost: int = get_shop_upgrade_cost()
	if cash < cost:
		status_updated.emit("Dükkân büyütme için ₺%s gerekiyor." % cost)
		return false

	var previous_stage: int = GameCatalog.get_shop_stage_index(shop_level)
	cash -= cost
	shop_level += 1
	for prod in products:
		if int(prod["unlock_shop_level"]) == shop_level:
			prod["stock"] = int(prod["pack_size"]) * 2
	status_updated.emit("Dükkân Sv.%s oldu! Yeni ürünler ve müşteriler açıldı." % shop_level)
	_check_achievements()
	shop_upgraded.emit(shop_level)
	state_changed.emit()
	var current_stage: int = GameCatalog.get_shop_stage_index(shop_level)
	if current_stage > previous_stage:
		shop_stage_changed.emit(current_stage, shop_level)
	return true

func _generate_new_quest() -> void:
	var q_type: int = _rng.randi_range(0, 2)
	var scale_factor: float = pow(1.32, float(shop_level - 1))
	if q_type == 0:
		var target_sales: int = maxi(5, 6 + shop_level * 2)
		var reward: int = int(round(140.0 * scale_factor))
		active_quest = {
			"type": "sales",
			"title": "%s Müşteriye Satış Yap" % target_sales,
			"progress": 0,
			"target": target_sales,
			"reward": reward
		}
	elif q_type == 1:
		var target_earn: int = int(round(220.0 * scale_factor))
		var reward: int = int(round(160.0 * scale_factor))
		active_quest = {
			"type": "earn",
			"title": "Kasaya ₺%s Ciro Kazandır" % target_earn,
			"progress": 0,
			"target": target_earn,
			"reward": reward
		}
	else:
		var target_restock: int = maxi(2, 2 + int(shop_level / 4))
		var reward: int = int(round(130.0 * scale_factor))
		active_quest = {
			"type": "restock",
			"title": "Toptancıdan %s Paket Mal Al" % target_restock,
			"progress": 0,
			"target": target_restock,
			"reward": reward
		}

func _advance_quest(event_type: String, amount: int) -> void:
	if active_quest.is_empty():
		return
	if str(active_quest.get("type", "")) == event_type:
		active_quest["progress"] = mini(int(active_quest["target"]), int(active_quest["progress"]) + amount)

func claim_quest_reward() -> bool:
	if active_quest.is_empty():
		return false
	if int(active_quest["progress"]) < int(active_quest["target"]):
		return false
	var reward: int = int(active_quest["reward"])
	cash += reward
	lifetime_earnings += reward
	quests_completed += 1
	status_updated.emit("Köy görevi tamamlandı! +₺%s ödül kazandın." % reward)
	_generate_new_quest()
	_check_achievements()
	state_changed.emit()
	return true

func get_metric_value(metric: String) -> int:
	match metric:
		"total_sales":
			return total_sales
		"shop_level":
			return shop_level
		"veresiye_collected":
			return veresiye_collected
		"quests_completed":
			return quests_completed
		"prestige_stars":
			return prestige_stars
		"hired_staff_count":
			var cnt: int = 0
			for k in staff_levels.keys():
				if int(staff_levels[k]) > 0:
					cnt += 1
			return cnt
	return 0

func _check_achievements() -> void:
	for ach in GameCatalog.ACHIEVEMENT_DEFS:
		var aid: String = str(ach["id"])
		if unlocked_achievements.has(aid):
			continue
		var cur: int = get_metric_value(str(ach["metric"]))
		if cur >= int(ach["target"]):
			unlocked_achievements[aid] = true
			var rew: int = int(ach["reward"])
			cash += rew
			lifetime_earnings += rew
			status_updated.emit("BAŞARIM AÇILDI: %s (+₺%s)!" % [ach["name"], rew])

func can_prestige() -> bool:
	return shop_level >= PRESTIGE_MIN_SHOP_LEVEL

func get_pending_prestige_stars() -> int:
	if not can_prestige():
		return 0
	return 1 + int((shop_level - PRESTIGE_MIN_SHOP_LEVEL) / 2)

func perform_prestige() -> bool:
	if not can_prestige():
		return false
	var earned_stars: int = get_pending_prestige_stars()
	prestige_stars += earned_stars
	cash = 450 + prestige_stars * 150
	shop_level = 1
	products = GameCatalog.create_initial_products()
	veresiye_entries.clear()
	active_event = {}
	event_time_left = 0.0
	for k in staff_levels.keys():
		staff_levels[k] = 0
	_generate_new_quest()
	_check_achievements()
	status_updated.emit("Yeni köyde şube açıldı! +%s Kooperatif Yıldızı kazandın!" % earned_stars)
	shop_upgraded.emit(shop_level)
	state_changed.emit()
	save_game()
	return true

func reset_all_progress() -> void:
	cash = 360
	lifetime_earnings = 360
	shop_level = 1
	total_sales = 0
	missed_sales = 0
	veresiye_collected = 0
	quests_completed = 0
	prestige_stars = 0
	products = GameCatalog.create_initial_products()
	staff_levels = {"apprentice": 0, "cashier": 0, "driver": 0}
	for business_id_variant in GameCatalog.BUSINESS_DEFS:
		var business_id: String = str(business_id_variant)
		business_ownership[business_id] = false
		business_banked_cash[business_id] = 0
		business_purchased_at[business_id] = 0
		_business_income_fractional[business_id] = 0.0
	cafe_stage = 1
	bakery_stage = 1
	bakery_flour_stock = 0
	bakery_bread_stock = 0
	bakery_production_remaining = 0.0
	bakery_production_duration = 0.0
	veresiye_entries.clear()
	unlocked_achievements.clear()
	active_event = {}
	event_time_left = 0.0
	_generate_new_quest()
	save_game()
	status_updated.emit("Tüm oyun ilerlemesi sıfırlandı.")
	shop_upgraded.emit(shop_level)
	state_changed.emit()

func load_game() -> int:
	var now: int = int(Time.get_unix_time_from_system())
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return now

	cash = int(config.get_value("game", "cash", cash))
	lifetime_earnings = int(config.get_value("game", "lifetime_earnings", cash))
	shop_level = clampi(int(config.get_value("game", "shop_level", shop_level)), 1, MAX_SHOP_LEVEL)
	total_sales = int(config.get_value("game", "total_sales", total_sales))
	missed_sales = int(config.get_value("game", "missed_sales", missed_sales))
	veresiye_collected = int(config.get_value("game", "veresiye_collected", 0))
	quests_completed = int(config.get_value("game", "quests_completed", 0))
	prestige_stars = int(config.get_value("game", "prestige_stars", 0))
	muted = bool(config.get_value("settings", "muted", false))
	music_muted = bool(config.get_value("settings", "music_muted", false))

	for business_id_variant in GameCatalog.BUSINESS_DEFS:
		var business_id: String = str(business_id_variant)
		var owned: bool = bool(config.get_value("businesses", "%s_owned" % business_id, false))
		var banked: int = int(config.get_value("businesses", "%s_banked_cash" % business_id, 0))
		business_ownership[business_id] = owned
		business_banked_cash[business_id] = clampi(banked, 0, _get_business_bank_cap(business_id)) if owned else 0
		business_purchased_at[business_id] = (
			maxi(0, int(config.get_value("businesses", "%s_purchased_at" % business_id, 0)))
			if owned
			else 0
		)
		_business_income_fractional[business_id] = 0.0
	cafe_stage = (
		clampi(
			int(config.get_value("businesses", "%s_stage" % CAFE_BUSINESS_ID, 1)),
			1,
			GameCatalog.CAFE_STAGES.size()
		)
		if is_business_owned(CAFE_BUSINESS_ID)
		else 1
	)
	bakery_stage = (
		clampi(
			int(config.get_value("businesses", "%s_stage" % BAKERY_BUSINESS_ID, 1)),
			1,
			GameCatalog.BAKERY_STAGES.size()
		)
		if is_business_owned(BAKERY_BUSINESS_ID)
		else 1
	)
	bakery_flour_stock = (
		clampi(int(config.get_value("bakery", "flour_stock", 0)), 0, 9999)
		if is_business_owned(BAKERY_BUSINESS_ID)
		else 0
	)
	bakery_bread_stock = (
		clampi(int(config.get_value("bakery", "bread_stock", 0)), 0, 9999)
		if is_business_owned(BAKERY_BUSINESS_ID)
		else 0
	)
	bakery_production_duration = maxf(
		0.0,
		float(config.get_value("bakery", "production_duration", 0.0))
	)
	bakery_production_remaining = clampf(
		float(config.get_value("bakery", "production_remaining", 0.0)),
		0.0,
		bakery_production_duration
	)
	if not is_business_owned(BAKERY_BUSINESS_ID) or bakery_production_remaining <= 0.0:
		bakery_production_duration = 0.0
		bakery_production_remaining = 0.0

	for k in staff_levels.keys():
		staff_levels[k] = clampi(int(config.get_value("staff", k, 0)), 0, 10)

	for prod in products:
		var pid: String = str(prod["id"])
		prod["level"] = clampi(int(config.get_value("product_levels", pid, 1)), 1, MAX_PRODUCT_LEVEL)
		var cap: int = GameCatalog.get_product_capacity(prod, shop_level)
		prod["stock"] = clampi(int(config.get_value("products", pid, prod["stock"])), 0, cap)

	var saved_ach: Variant = config.get_value("achievements", "unlocked", {})
	if saved_ach is Dictionary:
		unlocked_achievements = saved_ach.duplicate(true)

	var saved_ver: Variant = config.get_value("veresiye", "entries", [])
	if saved_ver is Array:
		veresiye_entries.clear()
		for item in saved_ver:
			if item is Dictionary:
				veresiye_entries.append(item.duplicate(true))

	var saved_q: Variant = config.get_value("quest", "active", {})
	if saved_q is Dictionary and not saved_q.is_empty():
		active_quest = saved_q.duplicate(true)

	return int(config.get_value("game", "last_seen", now))

func save_game() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "cash", cash)
	config.set_value("game", "lifetime_earnings", lifetime_earnings)
	config.set_value("game", "shop_level", shop_level)
	config.set_value("game", "total_sales", total_sales)
	config.set_value("game", "missed_sales", missed_sales)
	config.set_value("game", "veresiye_collected", veresiye_collected)
	config.set_value("game", "quests_completed", quests_completed)
	config.set_value("game", "prestige_stars", prestige_stars)
	config.set_value("game", "last_seen", int(Time.get_unix_time_from_system()))
	config.set_value("settings", "muted", muted)
	config.set_value("settings", "music_muted", music_muted)

	for business_id_variant in GameCatalog.BUSINESS_DEFS:
		var business_id: String = str(business_id_variant)
		config.set_value("businesses", "%s_owned" % business_id, is_business_owned(business_id))
		config.set_value(
			"businesses",
			"%s_purchased_at" % business_id,
			int(business_purchased_at.get(business_id, 0))
		)
		config.set_value(
			"businesses",
			"%s_banked_cash" % business_id,
			clampi(get_business_banked_cash(business_id), 0, _get_business_bank_cap(business_id))
		)
	config.set_value("businesses", "%s_stage" % CAFE_BUSINESS_ID, cafe_stage)
	config.set_value("businesses", "%s_stage" % BAKERY_BUSINESS_ID, bakery_stage)
	config.set_value("bakery", "flour_stock", bakery_flour_stock)
	config.set_value("bakery", "bread_stock", bakery_bread_stock)
	config.set_value("bakery", "production_remaining", bakery_production_remaining)
	config.set_value("bakery", "production_duration", bakery_production_duration)

	for k in staff_levels.keys():
		config.set_value("staff", k, int(staff_levels[k]))

	for prod in products:
		var pid: String = str(prod["id"])
		config.set_value("products", pid, int(prod["stock"]))
		config.set_value("product_levels", pid, int(prod.get("level", 1)))

	config.set_value("achievements", "unlocked", unlocked_achievements)
	config.set_value("veresiye", "entries", veresiye_entries)
	config.set_value("quest", "active", active_quest)

	config.save(SAVE_PATH)

func process_offline_progress(last_seen: int, now: int) -> Dictionary:
	var away_seconds: int = clampi(now - last_seen, 0, OFFLINE_CAP_SECONDS)
	var previous_business_banks: Dictionary = business_banked_cash.duplicate(true)
	var business_income: int = _accrue_business_income(float(away_seconds), now - away_seconds)
	var business_income_by_id: Dictionary = {}
	for business_id_variant in GameCatalog.BUSINESS_DEFS:
		var business_id: String = str(business_id_variant)
		var added: int = (
			get_business_banked_cash(business_id)
			- int(previous_business_banks.get(business_id, 0))
		)
		if added > 0:
			business_income_by_id[business_id] = added
	if away_seconds < 60:
		if business_income > 0:
			state_changed.emit()
		return {
			"earnings": 0,
			"sales": 0,
			"away_seconds": away_seconds,
			"business_income": business_income,
			"business_income_by_id": business_income_by_id
		}

	for entry in veresiye_entries:
		entry["remaining"] = maxf(0.0, float(entry["remaining"]) - float(away_seconds))

	var avg_cycle: float = get_customer_spawn_interval() + 3.0
	var potential_visits: int = int(floor(float(away_seconds) / avg_cycle))
	var earnings: int = 0
	var sales: int = 0
	var has_apprentice: bool = int(staff_levels.get("apprentice", 0)) > 0
	var prestige_mult: float = get_prestige_multiplier()

	for _i in range(potential_visits):
		if has_apprentice:
			for p in products:
				if is_product_unlocked(p):
					var cap: int = GameCatalog.get_product_capacity(p, shop_level)
					if float(p["stock"]) <= float(cap) * 0.25:
						var rcost: int = get_discounted_restock_cost(p)
						if cash + earnings >= rcost:
							earnings -= rcost
							p["stock"] = mini(cap, int(p["stock"]) + int(p["pack_size"]))

		var in_stock: Array[Dictionary] = []
		for p in products:
			if is_product_unlocked(p) and int(p["stock"]) > 0:
				in_stock.append(p)
		if in_stock.is_empty():
			break
		var chosen: Dictionary = in_stock[_rng.randi_range(0, in_stock.size() - 1)]
		chosen["stock"] = int(chosen["stock"]) - 1
		var gain: int = maxi(1, int(round(float(GameCatalog.get_product_price(chosen)) * prestige_mult)))
		earnings += gain
		sales += 1
		total_sales += 1

	cash += earnings
	if earnings > 0:
		lifetime_earnings += earnings
	if sales > 0:
		_check_achievements()
	if sales > 0 or business_income > 0:
		state_changed.emit()

	return {
		"earnings": earnings,
		"sales": sales,
		"away_seconds": away_seconds,
		"business_income": business_income,
		"business_income_by_id": business_income_by_id
	}
