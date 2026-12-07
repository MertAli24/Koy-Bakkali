class_name GameCatalog
extends RefCounted

const SHOP_STAGES: Array[Dictionary] = [
	{
		"stage": 1,
		"min_level": 1,
		"max_level": 4,
		"title": "Küçük Köy Bakkalı",
		"description": "Mahallenin ilk rafları, temel ürünleri ve tanıdık müşterileri.",
		"capacity_multiplier": 1.0,
		"customer_capacity_bonus": 0,
		"min_spawn_interval": 1.7
	},
	{
		"stage": 2,
		"min_level": 5,
		"max_level": 8,
		"title": "Gelişen Bakkal",
		"description": "Yeni reyonlar, daha çeşitli ürünler ve artan raf kapasitesi.",
		"capacity_multiplier": 1.12,
		"customer_capacity_bonus": 0,
		"min_spawn_interval": 1.7
	},
	{
		"stage": 3,
		"min_level": 9,
		"max_level": 12,
		"title": "Büyük Bakkal",
		"description": "Geniş ürün seçkisi, daha büyük stoklar ve yoğun müşteri akışı.",
		"capacity_multiplier": 1.24,
		"customer_capacity_bonus": 0,
		"min_spawn_interval": 1.7
	},
	{
		"stage": 4,
		"min_level": 13,
		"max_level": 16,
		"title": "Modern Köy Marketi",
		"description": "Yenilenen dükkân, güçlü raf kapasitesi ve daha hızlı müşteri trafiği.",
		"capacity_multiplier": 1.36,
		"customer_capacity_bonus": 1,
		"min_spawn_interval": 1.6
	},
	{
		"stage": 5,
		"min_level": 17,
		"max_level": 20,
		"title": "Köyün Büyük Marketi",
		"description": "Köyün en geniş ürün seçkisi ve en yüksek işletme kapasitesi.",
		"capacity_multiplier": 1.48,
		"customer_capacity_bonus": 2,
		"min_spawn_interval": 1.5
	}
]

const BUSINESS_DEFS: Dictionary = {
	"koy_kahvesi": {
		"id": "koy_kahvesi",
		"name": "Köy Kahvesi",
		"unlock_shop_level": 20,
		"price_basis_shop_level": 19,
		"income_per_hour": 150000,
		"bank_cap_hours": 8
	},
	"koy_firini": {
		"id": "koy_firini",
		"name": "Köy Fırını",
		"unlock_shop_level": 1,
		"required_businesses": ["koy_kahvesi"],
		"income_per_hour": 240000,
		"bank_cap_hours": 8
	}
}

const CAFE_STAGES: Array[Dictionary] = [
	{
		"stage": 1,
		"title": "Başlangıç Kahvehanesi",
		"customer_capacity": 3,
		"arrival_interval": 12.0,
		"upgrade_cost": 0
	},
	{
		"stage": 2,
		"title": "Gelişen Kahvehane",
		"customer_capacity": 4,
		"arrival_interval": 9.0,
		"upgrade_cost": 1200000
	},
	{
		"stage": 3,
		"title": "Büyük Kahvehane",
		"customer_capacity": 5,
		"arrival_interval": 7.0,
		"upgrade_cost": 3600000
	}
]

const BAKERY_STAGES: Array[Dictionary] = [
	{
		"stage": 1,
		"title": "Köy Fırını",
		"customer_capacity": 2,
		"arrival_interval": 18.0,
		"production_time": 24.0,
		"purchase_cost": 14300000,
		"upgrade_cost": 0
	},
	{
		"stage": 2,
		"title": "Gelişen Köy Fırını",
		"customer_capacity": 3,
		"arrival_interval": 13.0,
		"production_time": 18.0,
		"purchase_cost": 0,
		"upgrade_cost": 3600000
	},
	{
		"stage": 3,
		"title": "Büyük Köy Fırını",
		"customer_capacity": 4,
		"arrival_interval": 9.0,
		"production_time": 12.0,
		"purchase_cost": 0,
		"upgrade_cost": 7200000
	}
]

const BAKERY_FLOUR_PACK_SIZE: int = 10
const BAKERY_FLOUR_PACK_COST: int = 1000
const BAKERY_STARTING_FLOUR: int = 5
const BAKERY_BREAD_PRICE: int = 280

const BAKERY_CUSTOMER_DEFS: Array[Dictionary] = [
	{
		"id": "firin_mudavimi",
		"name": "Fırın Müdavimi",
		"sprite": "res://assets/sprites/characters/customer_elder.png"
	},
	{
		"id": "ciftci_amca",
		"name": "Çiftçi Amca",
		"sprite": "res://assets/sprites/characters/customer_farmer.png"
	},
	{
		"id": "koy_teyzesi",
		"name": "Köy Teyzesi",
		"sprite": "res://assets/sprites/characters/customer_auntie.png"
	},
	{
		"id": "firinci_ciragi",
		"name": "Fırıncı Çırağı",
		"sprite": "res://assets/sprites/characters/customer_baker.png"
	}
]

const STATION_DEFS: Dictionary = {
	"bread_crate": {
		"id": "bread_crate",
		"name": "Ekmek Kasası",
		"category": "gida",
		"unlock_shop_level": 1,
		"x": 96.0
	},
	"wooden_shelf": {
		"id": "wooden_shelf",
		"name": "Ahşap Duvar Rafı",
		"category": "gida",
		"unlock_shop_level": 1,
		"x": 168.0
	},
	"glass_cooler": {
		"id": "glass_cooler",
		"name": "Camlı İçecek Dolabı",
		"category": "soguk",
		"unlock_shop_level": 2,
		"x": 236.0
	},
	"produce_stand": {
		"id": "produce_stand",
		"name": "Manav Kasaları",
		"category": "soguk",
		"unlock_shop_level": 3,
		"x": 298.0
	},
	"deli_counter": {
		"id": "deli_counter",
		"name": "Şarküteri Dolabı",
		"category": "sarkuteri",
		"unlock_shop_level": 4,
		"x": 356.0
	},
	"nuts_corner": {
		"id": "nuts_corner",
		"name": "Kuruyemiş & Lokum",
		"category": "sarkuteri",
		"unlock_shop_level": 7,
		"x": 408.0
	},
	"grocery_rack": {
		"id": "grocery_rack",
		"name": "Erzak & Kahve Reyonu",
		"category": "erzak",
		"unlock_shop_level": 10,
		"x": 286.0
	},
	"hardware_corner": {
		"id": "hardware_corner",
		"name": "Hırdavat & Züccaciye",
		"category": "erzak",
		"unlock_shop_level": 15,
		"x": 454.0
	}
}

const PRODUCT_DEFS: Array[Dictionary] = [
	{
		"id": "bread",
		"name": "Köy Ekmeği",
		"station": "bread_crate",
		"category": "gida",
		"unlock_shop_level": 1,
		"base_price": 18,
		"price_step": 4,
		"unit_cost": 10,
		"pack_size": 10,
		"base_capacity": 30,
		"capacity_step": 10,
		"upgrade_base_cost": 130,
		"icon": "res://assets/sprites/products/bread.png"
	},
	{
		"id": "simit",
		"name": "Susamlı Simit",
		"station": "bread_crate",
		"category": "gida",
		"unlock_shop_level": 2,
		"base_price": 24,
		"price_step": 5,
		"unit_cost": 13,
		"pack_size": 10,
		"base_capacity": 30,
		"capacity_step": 10,
		"upgrade_base_cost": 220,
		"icon": "res://assets/sprites/products/simit.png"
	},
	{
		"id": "lavash",
		"name": "Tandır Lavaş",
		"station": "bread_crate",
		"category": "gida",
		"unlock_shop_level": 6,
		"base_price": 46,
		"price_step": 9,
		"unit_cost": 26,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 680,
		"icon": "res://assets/sprites/products/lavash.png"
	},
	{
		"id": "milk",
		"name": "Köy Sütü",
		"station": "wooden_shelf",
		"category": "gida",
		"unlock_shop_level": 1,
		"base_price": 26,
		"price_step": 5,
		"unit_cost": 15,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 170,
		"icon": "res://assets/sprites/products/milk.png"
	},
	{
		"id": "eggs",
		"name": "Gezen Yumurta",
		"station": "wooden_shelf",
		"category": "gida",
		"unlock_shop_level": 1,
		"base_price": 34,
		"price_step": 7,
		"unit_cost": 20,
		"pack_size": 6,
		"base_capacity": 20,
		"capacity_step": 6,
		"upgrade_base_cost": 230,
		"icon": "res://assets/sprites/products/eggs.png"
	},
	{
		"id": "tarhana",
		"name": "Köy Tarhanası",
		"station": "wooden_shelf",
		"category": "gida",
		"unlock_shop_level": 8,
		"base_price": 76,
		"price_step": 15,
		"unit_cost": 44,
		"pack_size": 6,
		"base_capacity": 18,
		"capacity_step": 6,
		"upgrade_base_cost": 1150,
		"icon": "res://assets/sprites/products/tarhana.png"
	},
	{
		"id": "soda",
		"name": "Niğde Gazozu",
		"station": "glass_cooler",
		"category": "soguk",
		"unlock_shop_level": 2,
		"base_price": 36,
		"price_step": 7,
		"unit_cost": 20,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 290,
		"icon": "res://assets/sprites/products/soda.png"
	},
	{
		"id": "ayran",
		"name": "Yayık Ayranı",
		"station": "glass_cooler",
		"category": "soguk",
		"unlock_shop_level": 4,
		"base_price": 42,
		"price_step": 8,
		"unit_cost": 23,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 460,
		"icon": "res://assets/sprites/products/ayran.png"
	},
	{
		"id": "salgam",
		"name": "Adana Şalgamı",
		"station": "glass_cooler",
		"category": "soguk",
		"unlock_shop_level": 9,
		"base_price": 84,
		"price_step": 16,
		"unit_cost": 48,
		"pack_size": 6,
		"base_capacity": 18,
		"capacity_step": 6,
		"upgrade_base_cost": 1450,
		"icon": "res://assets/sprites/products/salgam.png"
	},
	{
		"id": "tomato",
		"name": "Köy Domatesi",
		"station": "produce_stand",
		"category": "soguk",
		"unlock_shop_level": 3,
		"base_price": 38,
		"price_step": 8,
		"unit_cost": 21,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 360,
		"icon": "res://assets/sprites/products/tomato.png"
	},
	{
		"id": "apple",
		"name": "Amasya Elması",
		"station": "produce_stand",
		"category": "soguk",
		"unlock_shop_level": 5,
		"base_price": 52,
		"price_step": 10,
		"unit_cost": 29,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 580,
		"icon": "res://assets/sprites/products/apple.png"
	},
	{
		"id": "watermelon",
		"name": "Diyarbakır Karpuzu",
		"station": "produce_stand",
		"category": "soguk",
		"unlock_shop_level": 11,
		"base_price": 115,
		"price_step": 22,
		"unit_cost": 66,
		"pack_size": 5,
		"base_capacity": 15,
		"capacity_step": 5,
		"upgrade_base_cost": 2200,
		"icon": "res://assets/sprites/products/watermelon.png"
	},
	{
		"id": "cheese",
		"name": "Köy Peyniri",
		"station": "deli_counter",
		"category": "sarkuteri",
		"unlock_shop_level": 4,
		"base_price": 64,
		"price_step": 12,
		"unit_cost": 36,
		"pack_size": 6,
		"base_capacity": 18,
		"capacity_step": 6,
		"upgrade_base_cost": 520,
		"icon": "res://assets/sprites/products/cheese.png"
	},
	{
		"id": "olives",
		"name": "Siyah Zeytin",
		"station": "deli_counter",
		"category": "sarkuteri",
		"unlock_shop_level": 5,
		"base_price": 72,
		"price_step": 14,
		"unit_cost": 41,
		"pack_size": 6,
		"base_capacity": 18,
		"capacity_step": 6,
		"upgrade_base_cost": 640,
		"icon": "res://assets/sprites/products/olives.png"
	},
	{
		"id": "butter",
		"name": "Yayık Tereyağı",
		"station": "deli_counter",
		"category": "sarkuteri",
		"unlock_shop_level": 10,
		"base_price": 105,
		"price_step": 20,
		"unit_cost": 60,
		"pack_size": 5,
		"base_capacity": 15,
		"capacity_step": 5,
		"upgrade_base_cost": 1850,
		"icon": "res://assets/sprites/products/butter.png"
	},
	{
		"id": "sunflower",
		"name": "Ayçekirdeği",
		"station": "nuts_corner",
		"category": "sarkuteri",
		"unlock_shop_level": 7,
		"base_price": 58,
		"price_step": 11,
		"unit_cost": 32,
		"pack_size": 8,
		"base_capacity": 24,
		"capacity_step": 8,
		"upgrade_base_cost": 920,
		"icon": "res://assets/sprites/products/sunflower.png"
	},
	{
		"id": "leblebi",
		"name": "Çorum Leblebisi",
		"station": "nuts_corner",
		"category": "sarkuteri",
		"unlock_shop_level": 12,
		"base_price": 128,
		"price_step": 24,
		"unit_cost": 74,
		"pack_size": 6,
		"base_capacity": 18,
		"capacity_step": 6,
		"upgrade_base_cost": 2750,
		"icon": "res://assets/sprites/products/leblebi.png"
	},
	{
		"id": "lokum",
		"name": "Çifte Kavrulmuş Lokum",
		"station": "nuts_corner",
		"category": "sarkuteri",
		"unlock_shop_level": 14,
		"base_price": 165,
		"price_step": 32,
		"unit_cost": 95,
		"pack_size": 5,
		"base_capacity": 15,
		"capacity_step": 5,
		"upgrade_base_cost": 3900,
		"icon": "res://assets/sprites/products/lokum.png"
	},
	{
		"id": "tea",
		"name": "Rize Çayı",
		"station": "grocery_rack",
		"category": "erzak",
		"unlock_shop_level": 10,
		"base_price": 112,
		"price_step": 22,
		"unit_cost": 64,
		"pack_size": 5,
		"base_capacity": 16,
		"capacity_step": 5,
		"upgrade_base_cost": 1950,
		"icon": "res://assets/sprites/products/tea.png"
	},
	{
		"id": "coffee",
		"name": "Dibek Türk Kahvesi",
		"station": "grocery_rack",
		"category": "erzak",
		"unlock_shop_level": 13,
		"base_price": 148,
		"price_step": 28,
		"unit_cost": 85,
		"pack_size": 5,
		"base_capacity": 15,
		"capacity_step": 5,
		"upgrade_base_cost": 3300,
		"icon": "res://assets/sprites/products/coffee.png"
	},
	{
		"id": "honey",
		"name": "Karakovan Balı",
		"station": "grocery_rack",
		"category": "erzak",
		"unlock_shop_level": 16,
		"base_price": 220,
		"price_step": 42,
		"unit_cost": 128,
		"pack_size": 4,
		"base_capacity": 12,
		"capacity_step": 4,
		"upgrade_base_cost": 5600,
		"icon": "res://assets/sprites/products/honey.png"
	},
	{
		"id": "teapot",
		"name": "Emaye Çaydanlık",
		"station": "hardware_corner",
		"category": "erzak",
		"unlock_shop_level": 15,
		"base_price": 195,
		"price_step": 38,
		"unit_cost": 112,
		"pack_size": 4,
		"base_capacity": 12,
		"capacity_step": 4,
		"upgrade_base_cost": 4700,
		"icon": "res://assets/sprites/products/teapot.png"
	},
	{
		"id": "basket",
		"name": "El Örgüsü Sepet",
		"station": "hardware_corner",
		"category": "erzak",
		"unlock_shop_level": 17,
		"base_price": 265,
		"price_step": 50,
		"unit_cost": 152,
		"pack_size": 4,
		"base_capacity": 12,
		"capacity_step": 4,
		"upgrade_base_cost": 6900,
		"icon": "res://assets/sprites/products/basket.png"
	},
	{
		"id": "lamp",
		"name": "Nostaljik Gaz Lambası",
		"station": "hardware_corner",
		"category": "erzak",
		"unlock_shop_level": 18,
		"base_price": 340,
		"price_step": 65,
		"unit_cost": 195,
		"pack_size": 4,
		"base_capacity": 12,
		"capacity_step": 4,
		"upgrade_base_cost": 8800,
		"icon": "res://assets/sprites/products/lamp.png"
	}
]

const CUSTOMER_TYPES: Array[Dictionary] = [
	{
		"id": "kid",
		"name": "Köy Çocuğu",
		"unlock_shop_level": 1,
		"speed": 96.0,
		"tip_mult": 1.0,
		"preferences": ["bread", "simit", "milk", "soda", "sunflower"],
		"sprite": "res://assets/sprites/characters/customer_kid.png",
		"desc": "Hızlı koşar; simit, gazoz ve ayçekirdeği sever."
	},
	{
		"id": "student",
		"name": "Okul Öğrencisi",
		"unlock_shop_level": 2,
		"speed": 102.0,
		"tip_mult": 1.05,
		"preferences": ["simit", "soda", "ayran", "apple", "sunflower"],
		"sprite": "res://assets/sprites/characters/customer_student.png",
		"desc": "Teneffüs ve okul çıkışında atıştırmalık alır."
	},
	{
		"id": "auntie",
		"name": "Köy Teyzesi",
		"unlock_shop_level": 2,
		"speed": 68.0,
		"tip_mult": 1.1,
		"preferences": ["bread", "eggs", "tomato", "cheese", "olives", "tarhana", "lavash"],
		"sprite": "res://assets/sprites/characters/customer_auntie.png",
		"desc": "Ev mutfağı için kahvaltılık, sebze ve tarhana alır."
	},
	{
		"id": "baker",
		"name": "Fırıncı Çırağı",
		"unlock_shop_level": 3,
		"speed": 90.0,
		"tip_mult": 1.15,
		"preferences": ["milk", "eggs", "butter", "cheese", "ayran"],
		"sprite": "res://assets/sprites/characters/customer_baker.png",
		"desc": "Fırın molasında süt, yumurta ve tereyağı alır."
	},
	{
		"id": "farmer",
		"name": "Çiftçi Amca",
		"unlock_shop_level": 4,
		"speed": 60.0,
		"tip_mult": 1.2,
		"preferences": ["cheese", "olives", "ayran", "tea", "butter", "watermelon", "teapot"],
		"sprite": "res://assets/sprites/characters/customer_farmer.png",
		"desc": "Tarla dönüşü çay, tereyağı ve köy ürünleri alır."
	},
	{
		"id": "muhtar",
		"name": "Mahalle Muhtarı",
		"unlock_shop_level": 5,
		"speed": 72.0,
		"tip_mult": 1.35,
		"preferences": ["tea", "coffee", "lokum", "cheese", "olives", "teapot"],
		"sprite": "res://assets/sprites/characters/customer_muhtar.png",
		"desc": "Misafirleri için çay-lokum alır, +%35 bahşiş bırakır."
	},
	{
		"id": "teacher",
		"name": "Köy Öğretmeni",
		"unlock_shop_level": 7,
		"speed": 78.0,
		"tip_mult": 1.25,
		"preferences": ["soda", "apple", "salgam", "leblebi", "coffee", "honey"],
		"sprite": "res://assets/sprites/characters/customer_teacher.png",
		"desc": "Okul sonrası kahve, meyve ve kuruyemiş tercih eder."
	},
	{
		"id": "expat",
		"name": "Gurbetçi & Yazlıkçı",
		"unlock_shop_level": 10,
		"speed": 84.0,
		"tip_mult": 1.5,
		"preferences": ["watermelon", "butter", "leblebi", "lokum", "honey", "basket", "lamp"],
		"sprite": "res://assets/sprites/characters/customer_expat.png",
		"desc": "Memleket hasretiyle bol alışveriş yapar (+%50 bahşiş)."
	},
	{
		"id": "wedding",
		"name": "Düğün Sahibi",
		"unlock_shop_level": 13,
		"speed": 74.0,
		"tip_mult": 1.4,
		"preferences": ["lavash", "salgam", "lokum", "tea", "coffee", "teapot", "basket"],
		"sprite": "res://assets/sprites/characters/customer_wedding.png",
		"desc": "Köy düğünü ikramları için yüksek tutarlı alışveriş yapar."
	},
	{
		"id": "elder",
		"name": "Hacı Dede",
		"unlock_shop_level": 15,
		"speed": 54.0,
		"tip_mult": 1.45,
		"preferences": ["honey", "tea", "coffee", "lokum", "lamp", "butter"],
		"sprite": "res://assets/sprites/characters/customer_elder.png",
		"desc": "Karakovan balı ve nostaljik eşyaları sever (+%45 bahşiş)."
	}
]

const STAFF_DEFS: Array[Dictionary] = [
	{
		"id": "apprentice",
		"name": "Çırak Ali",
		"role": "Otomatik Raf Yenileme",
		"unlock_shop_level": 2,
		"base_cost": 450,
		"cost_mult": 1.75,
		"max_level": 10,
		"desc": "Stoğu %25 altına inen raflara otomatik sipariş verir (çevrimdışı dahil)."
	},
	{
		"id": "cashier",
		"name": "Kasiyer Zeynep",
		"role": "Hızlı Kasa & Ek Bahşiş",
		"unlock_shop_level": 5,
		"base_cost": 1200,
		"cost_mult": 1.80,
		"max_level": 10,
		"desc": "Kasa ödeme süresini kısaltır ve satışlara seviye başına +%4 bahşiş ekler."
	},
	{
		"id": "driver",
		"name": "Şoför Hasan",
		"role": "Toptancı İndirimi",
		"unlock_shop_level": 8,
		"base_cost": 2600,
		"cost_mult": 1.85,
		"max_level": 10,
		"desc": "Tüm toptancı mal alımlarında seviye başına %3 indirim sağlar (maks. %30)."
	}
]

const CAFE_CUSTOMER_DEFS: Array[Dictionary] = [
	{
		"id": "kahve_dedesi",
		"name": "Kahve Müdavimi",
		"sprite": "res://assets/sprites/characters/customer_elder.png",
		"order": "ÇAY"
	},
	{
		"id": "ciftci_amca",
		"name": "Çiftçi Amca",
		"sprite": "res://assets/sprites/characters/customer_farmer.png",
		"order": "ÇAY"
	},
	{
		"id": "koy_teyzesi",
		"name": "Köy Teyzesi",
		"sprite": "res://assets/sprites/characters/customer_auntie.png",
		"order": "ÇAY"
	},
	{
		"id": "muhtar",
		"name": "Mahalle Muhtarı",
		"sprite": "res://assets/sprites/characters/customer_muhtar.png",
		"order": "ÇAY"
	}
]

const EVENT_DEFS: Array[Dictionary] = [
	{
		"id": "friday_market",
		"title": "CUMA PAZARI YOĞUNLUĞU!",
		"desc": "Köylüler pazara akın etti: Müşteri geliş hızı 2 kat!",
		"duration": 45.0,
		"spawn_mult": 0.5,
		"price_mult": 1.0,
		"cost_mult": 1.0
	},
	{
		"id": "school_out",
		"title": "OKUL ÇIKIŞI ZİLİ ÇALDI!",
		"desc": "Öğrenciler simit, gazoz ve ayçekirdeği için koşuyor!",
		"duration": 40.0,
		"spawn_mult": 0.65,
		"price_mult": 1.1,
		"cost_mult": 1.0
	},
	{
		"id": "festival_rush",
		"title": "KÖY DÜĞÜNÜ & BAYRAM TELASI!",
		"desc": "Tüm satışlarda +%25 bereket bonusu!",
		"duration": 45.0,
		"spawn_mult": 0.85,
		"price_mult": 1.25,
		"cost_mult": 1.0
	},
	{
		"id": "wholesaler_sale",
		"title": "TOPTANCI KAMYONU İNDİRİMİ!",
		"desc": "Tüm raf dolum maliyetleri %25 indirimli!",
		"duration": 45.0,
		"spawn_mult": 1.0,
		"price_mult": 1.0,
		"cost_mult": 0.75
	}
]

const ACHIEVEMENT_DEFS: Array[Dictionary] = [
	{"id": "sales_1", "name": "İlk Siftah", "desc": "İlk satışını gerçekleştir.", "metric": "total_sales", "target": 1, "reward": 100},
	{"id": "sales_25", "name": "Mahalle Bakkalı", "desc": "Toplam 25 satış yap.", "metric": "total_sales", "target": 25, "reward": 350},
	{"id": "sales_100", "name": "Köyün Gözdesi", "desc": "Toplam 100 satış yap.", "metric": "total_sales", "target": 100, "reward": 1200},
	{"id": "sales_500", "name": "Bereketli Tezgâh", "desc": "Toplam 500 satış yap.", "metric": "total_sales", "target": 500, "reward": 6500},
	{"id": "sales_2000", "name": "Efsane Esnaf", "desc": "Toplam 2.000 satış yap.", "metric": "total_sales", "target": 2000, "reward": 25000},
	{"id": "shop_5", "name": "Tuğla Dükkân", "desc": "Dükkânı Sv.5 seviyesine yükselt.", "metric": "shop_level", "target": 5, "reward": 1500},
	{"id": "shop_10", "name": "Kasaba Bakkalı", "desc": "Dükkânı Sv.10 seviyesine yükselt.", "metric": "shop_level", "target": 10, "reward": 8000},
	{"id": "shop_15", "name": "Tarihi Köy Marketi", "desc": "Dükkânı Sv.15 seviyesine yükselt.", "metric": "shop_level", "target": 15, "reward": 35000},
	{"id": "shop_20", "name": "Zirvedeki İşletme", "desc": "Dükkânı Sv.20 maksimum seviyeye ulaştır.", "metric": "shop_level", "target": 20, "reward": 120000},
	{"id": "veresiye_5", "name": "Güvenilir Esnaf", "desc": "5 adet veresiye borcunu tahsil et.", "metric": "veresiye_collected", "target": 5, "reward": 900},
	{"id": "veresiye_25", "name": "Veresiye Ustası", "desc": "25 adet veresiye borcunu tahsil et.", "metric": "veresiye_collected", "target": 25, "reward": 5500},
	{"id": "staff_all", "name": "Tam Kadro Ekip", "desc": "3 çalışanı da (Çırak, Kasiyer, Şoför) işe al.", "metric": "hired_staff_count", "target": 3, "reward": 4500},
	{"id": "quests_5", "name": "Çalışkan Muhtar Dostu", "desc": "5 köy sipariş görevini tamamla.", "metric": "quests_completed", "target": 5, "reward": 2000},
	{"id": "prestige_1", "name": "Kooperatif Ortağı", "desc": "İlk kez Yeni Köyde Şube Aç (Prestij) yap.", "metric": "prestige_stars", "target": 1, "reward": 5000}
]

static func create_initial_products() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for def in PRODUCT_DEFS:
		var item: Dictionary = def.duplicate(true)
		item["level"] = 1
		item["stock"] = int(def["pack_size"]) * 2 if int(def["unlock_shop_level"]) == 1 else int(def["pack_size"])
		list.append(item)
	return list

static func get_product_price(product: Dictionary) -> int:
	var lvl: int = maxi(1, int(product.get("level", 1)))
	return int(product["base_price"]) + (lvl - 1) * int(product["price_step"])

static func get_product_capacity(product: Dictionary, shop_level: int = 1) -> int:
	var lvl: int = maxi(1, int(product.get("level", 1)))
	var base_capacity: int = int(product["base_capacity"]) + (lvl - 1) * int(product["capacity_step"])
	var stage: Dictionary = get_shop_stage_definition(shop_level)
	return maxi(1, int(round(float(base_capacity) * float(stage["capacity_multiplier"]))))

static func get_base_restock_cost(product: Dictionary) -> int:
	return int(product["pack_size"]) * int(product["unit_cost"])

static func get_product_upgrade_cost(product: Dictionary) -> int:
	var lvl: int = maxi(1, int(product.get("level", 1)))
	return int(round(float(product["upgrade_base_cost"]) * pow(1.52, float(lvl - 1))))

static func get_staff_upgrade_cost(staff_def: Dictionary, current_level: int) -> int:
	return int(round(float(staff_def["base_cost"]) * pow(float(staff_def["cost_mult"]), float(current_level))))

static func get_cafe_stage_definition(stage_index: int) -> Dictionary:
	var safe_index: int = clampi(stage_index, 1, CAFE_STAGES.size())
	return CAFE_STAGES[safe_index - 1]

static func get_shop_era_title(shop_lvl: int) -> String:
	return get_shop_stage_title(shop_lvl)

static func get_shop_stage_index(shop_lvl: int) -> int:
	var safe_level: int = clampi(shop_lvl, 1, 20)
	return int((safe_level - 1) / 4) + 1

static func get_shop_stage_definition(shop_lvl: int) -> Dictionary:
	return SHOP_STAGES[get_shop_stage_index(shop_lvl) - 1]

static func get_shop_stage_title(shop_lvl: int) -> String:
	return str(get_shop_stage_definition(shop_lvl)["title"])

static func get_next_unlock_summary(shop_lvl: int) -> String:
	var next_lvl: int = 999
	var names: Array[String] = []
	for def in PRODUCT_DEFS:
		var ul: int = int(def["unlock_shop_level"])
		if ul > shop_lvl:
			if ul < next_lvl:
				next_lvl = ul
				names.clear()
				names.append(str(def["name"]))
			elif ul == next_lvl:
				names.append(str(def["name"]))
	if next_lvl == 999:
		return "Tüm 24 ürün ve 8 reyon açık!"
	return "Sv.%s Kilidi: %s" % [next_lvl, ", ".join(names)]
