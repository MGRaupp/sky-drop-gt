extends RefCounted
class_name SaveManager

const STORAGE_KEY := "sky_drop_gt_save_v3"

const CAR_CATALOG := [
	{"id": "apex-gt", "name": "APEX GT", "price": 0, "base_speed": 85, "base_grip": 84, "base_nitro": 82, "tagline": "Balanced Sunset Supercar"},
	{"id": "viper-muscle", "name": "VIPER MUSCLE", "price": 450, "base_speed": 89, "base_grip": 78, "base_nitro": 86, "tagline": "Heavy Torque Muscle Beast"},
	{"id": "hyper-nova", "name": "HYPER NOVA", "price": 850, "base_speed": 93, "base_grip": 89, "base_nitro": 88, "tagline": "Mid-Engine Corner Carver"},
	{"id": "baja-trophy", "name": "BAJA TROPHY", "price": 650, "base_speed": 84, "base_grip": 92, "base_nitro": 90, "tagline": "Heavy-Landing Trophy Truck"},
	{"id": "solaris-x", "name": "SOLARIS X", "price": 1350, "base_speed": 98, "base_grip": 91, "base_nitro": 95, "tagline": "V12 Hyper-Drop Prototype"},
]

const PAINT_PALETTE := [
	{"name": "Crimson Red", "color": Color(0.92, 0.09, 0.14)},
	{"name": "Electric Cyan", "color": Color(0.06, 0.72, 0.98)},
	{"name": "Hot Magenta", "color": Color(0.96, 0.14, 0.68)},
	{"name": "Hot Wheels Orange", "color": Color(0.98, 0.44, 0.06)},
	{"name": "Solar Gold", "color": Color(0.98, 0.80, 0.10)},
	{"name": "Emerald Pulse", "color": Color(0.08, 0.88, 0.44)},
	{"name": "Stealth White", "color": Color(0.94, 0.96, 1.0)},
	{"name": "Midnight Violet", "color": Color(0.42, 0.14, 0.92)},
]

const FLAME_PALETTE := [
	{"name": "Electric Blue", "color": Color(0.10, 0.78, 1.0)},
	{"name": "Plasma Magenta", "color": Color(1.0, 0.20, 0.84)},
	{"name": "Solar Gold", "color": Color(1.0, 0.74, 0.12)},
	{"name": "Emerald", "color": Color(0.12, 0.96, 0.50)},
]

const UNDERGLOW_PALETTE := [
	{"name": "Cyan Glow", "color": Color(0.06, 0.88, 1.0, 1.0)},
	{"name": "Magenta Glow", "color": Color(1.0, 0.18, 0.78, 1.0)},
	{"name": "Gold Glow", "color": Color(1.0, 0.76, 0.14, 1.0)},
	{"name": "Emerald Glow", "color": Color(0.12, 0.95, 0.48, 1.0)},
	{"name": "Off", "color": Color(0.0, 0.0, 0.0, 0.0)},
]

const RIM_PALETTE := [
	{"name": "Chrome", "color": Color(0.88, 0.90, 0.95)},
	{"name": "Obsidian", "color": Color(0.14, 0.15, 0.18)},
	{"name": "Gold Alloy", "color": Color(0.96, 0.76, 0.22)},
	{"name": "Neon Cyan", "color": Color(0.12, 0.88, 1.0)},
]

const UPGRADE_COSTS := [150, 300, 500]
const PAINT_COST := 50
const COSMETIC_COST := 75

var credits: int = 450
var selected_car: String = "apex-gt"
var selected_track: int = 0
var reverse_mode: bool = false
var unlocked_cars: Array = ["apex-gt"]
var custom_by_car: Dictionary = {}
var upgrades_by_car: Dictionary = {}
var best_times: Dictionary = {}

func _init() -> void:
	_ensure_defaults()
	load_data()
	_ensure_defaults()

func _ensure_defaults() -> void:
	if not unlocked_cars.has("apex-gt"):
		unlocked_cars.append("apex-gt")
	var default_paint := {
		"apex-gt": 0,
		"viper-muscle": 1,
		"hyper-nova": 2,
		"baja-trophy": 3,
		"solaris-x": 4,
	}
	for item in CAR_CATALOG:
		var cid: String = item["id"]
		if not custom_by_car.has(cid):
			custom_by_car[cid] = {
				"paint": default_paint.get(cid, 0),
				"flame": 0,
				"underglow": 0,
				"rim": 0,
			}
		if not upgrades_by_car.has(cid):
			upgrades_by_car[cid] = {"speed": 0, "grip": 0, "nitro": 0}

func is_unlocked(car_id: String) -> bool:
	return unlocked_cars.has(car_id)

func get_car_price(car_id: String) -> int:
	for item in CAR_CATALOG:
		if item["id"] == car_id:
			return int(item["price"])
	return 0

func get_custom(car_id: String) -> Dictionary:
	if not custom_by_car.has(car_id):
		_ensure_defaults()
	return custom_by_car[car_id]

func get_upgrades(car_id: String) -> Dictionary:
	if not upgrades_by_car.has(car_id):
		_ensure_defaults()
	return upgrades_by_car[car_id]

func get_paint_color(car_id: String) -> Color:
	var idx: int = clampi(int(get_custom(car_id).get("paint", 0)), 0, PAINT_PALETTE.size() - 1)
	return PAINT_PALETTE[idx]["color"]

func get_flame_color(car_id: String) -> Color:
	var idx: int = clampi(int(get_custom(car_id).get("flame", 0)), 0, FLAME_PALETTE.size() - 1)
	return FLAME_PALETTE[idx]["color"]

func get_underglow_color(car_id: String) -> Color:
	var idx: int = clampi(int(get_custom(car_id).get("underglow", 0)), 0, UNDERGLOW_PALETTE.size() - 1)
	return UNDERGLOW_PALETTE[idx]["color"]

func get_rim_color(car_id: String) -> Color:
	var idx: int = clampi(int(get_custom(car_id).get("rim", 0)), 0, RIM_PALETTE.size() - 1)
	return RIM_PALETTE[idx]["color"]

func get_speed_bonus(car_id: String) -> float:
	var lvl: int = int(get_upgrades(car_id).get("speed", 0))
	return float(lvl) * 3.5

func get_grip_bonus(car_id: String) -> float:
	var lvl: int = int(get_upgrades(car_id).get("grip", 0))
	return float(lvl) * 0.14

func get_nitro_cap(car_id: String) -> float:
	var lvl: int = int(get_upgrades(car_id).get("nitro", 0))
	return 100.0 + float(lvl) * 18.0

func unlock_car(car_id: String) -> bool:
	if is_unlocked(car_id):
		selected_car = car_id
		save_data()
		return true
	var price := get_car_price(car_id)
	if credits < price:
		return false
	credits -= price
	unlocked_cars.append(car_id)
	selected_car = car_id
	save_data()
	return true

func set_custom_field(car_id: String, field: String, idx: int) -> void:
	var c := get_custom(car_id)
	c[field] = idx
	save_data()

func upgrade_stat(car_id: String, stat_name: String) -> bool:
	var u := get_upgrades(car_id)
	var lvl: int = int(u.get(stat_name, 0))
	if lvl >= UPGRADE_COSTS.size():
		return false
	var cost: int = UPGRADE_COSTS[lvl]
	if credits < cost:
		return false
	credits -= cost
	u[stat_name] = lvl + 1
	save_data()
	return true

func add_rewards(add_cr: int) -> void:
	credits += maxi(0, add_cr)
	save_data()

func save_data() -> void:
	var payload := {
		"credits": credits,
		"selected_car": selected_car,
		"selected_track": selected_track,
		"reverse_mode": reverse_mode,
		"unlocked_cars": unlocked_cars,
		"custom_by_car": custom_by_car,
		"upgrades_by_car": upgrades_by_car,
		"best_times": best_times,
	}
	var js_str := JSON.stringify(payload)
	if OS.has_feature("web"):
		var escaped := js_str.replace("\\", "\\\\").replace("'", "\\'")
		JavaScriptBridge.eval("try { window.localStorage.setItem('" + STORAGE_KEY + "', '" + escaped + "'); } catch(e) {}")
	else:
		var f := FileAccess.open("user://sky_drop_gt_save_v3.json", FileAccess.WRITE)
		if f != null:
			f.store_string(js_str)
			f.close()

func load_data() -> void:
	var raw := ""
	if OS.has_feature("web"):
		var res = JavaScriptBridge.eval("try { window.localStorage.getItem('" + STORAGE_KEY + "') || ''; } catch(e) { '' }")
		if res != null:
			raw = str(res)
	else:
		if FileAccess.file_exists("user://sky_drop_gt_save_v3.json"):
			var f := FileAccess.open("user://sky_drop_gt_save_v3.json", FileAccess.READ)
			if f != null:
				raw = f.get_as_text()
				f.close()
	if raw.is_empty():
		return
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	credits = int(d.get("credits", 450))
	selected_car = str(d.get("selected_car", "apex-gt"))
	selected_track = clampi(int(d.get("selected_track", 0)), 0, 7)
	reverse_mode = bool(d.get("reverse_mode", false))
	if typeof(d.get("unlocked_cars")) == TYPE_ARRAY:
		unlocked_cars = d["unlocked_cars"]
	if typeof(d.get("custom_by_car")) == TYPE_DICTIONARY:
		custom_by_car = d["custom_by_car"]
	if typeof(d.get("upgrades_by_car")) == TYPE_DICTIONARY:
		upgrades_by_car = d["upgrades_by_car"]
	if typeof(d.get("best_times")) == TYPE_DICTIONARY:
		best_times = d["best_times"]
