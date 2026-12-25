extends RefCounted
class_name SaveManager

const STORAGE_KEY := "sky_drop_gt_save_v1"

const CAR_CATALOG := [
	{"id": "apex-gt",      "name": "APEX GT",      "price": 0,   "base_speed": 88, "base_grip": 90, "base_nitro": 85},
	{"id": "viper-muscle", "name": "VIPER MUSCLE", "price": 350, "base_speed": 92, "base_grip": 82, "base_nitro": 90},
	{"id": "baja-trophy",  "name": "BAJA TROPHY",  "price": 450, "base_speed": 85, "base_grip": 96, "base_nitro": 92},
	{"id": "hyper-nova",   "name": "HYPER NOVA",   "price": 500, "base_speed": 95, "base_grip": 91, "base_nitro": 88},
	{"id": "solaris-x",    "name": "SOLARIS X",    "price": 650, "base_speed": 98, "base_grip": 93, "base_nitro": 95},
]

const PAINT_PALETTE := [
	{"name": "CRIMSON",   "color": Color(0.92, 0.09, 0.14)},
	{"name": "CYAN",      "color": Color(0.06, 0.72, 0.98)},
	{"name": "ORANGE",    "color": Color(0.98, 0.48, 0.06)},
	{"name": "GOLD",      "color": Color(0.98, 0.80, 0.12)},
	{"name": "MAGENTA",   "color": Color(0.95, 0.15, 0.68)},
	{"name": "EMERALD",   "color": Color(0.08, 0.86, 0.45)},
	{"name": "PEARL",     "color": Color(0.94, 0.96, 1.00)},
	{"name": "STEALTH",   "color": Color(0.11, 0.12, 0.16)},
]

const FLAME_PALETTE := [
	{"name": "ELECTRIC BLUE",  "color": Color(0.10, 0.78, 1.0)},
	{"name": "PLASMA MAGENTA", "color": Color(1.0, 0.22, 0.85)},
	{"name": "SOLAR GOLD",     "color": Color(1.0, 0.78, 0.12)},
	{"name": "EMERALD",        "color": Color(0.12, 0.96, 0.52)},
]

const UNDERGLOW_PALETTE := [
	{"name": "OFF",     "color": Color(0, 0, 0, 0)},
	{"name": "CYAN",    "color": Color(0.06, 0.88, 1.0, 1.0)},
	{"name": "MAGENTA", "color": Color(1.0, 0.20, 0.82, 1.0)},
	{"name": "GOLD",    "color": Color(1.0, 0.78, 0.12, 1.0)},
	{"name": "EMERALD", "color": Color(0.10, 0.95, 0.48, 1.0)},
]

const RIM_PALETTE := [
	{"name": "CHROME",      "color": Color(0.86, 0.89, 0.94)},
	{"name": "MATTE BLACK", "color": Color(0.10, 0.11, 0.13)},
	{"name": "GOLD",        "color": Color(0.94, 0.74, 0.18)},
	{"name": "NEON CYAN",   "color": Color(0.10, 0.90, 1.00)},
]

const UPGRADE_COSTS := [150, 300, 500]
const PAINT_COST := 50
const COSMETIC_COST := 75

var credits: int = 400
var diamonds: int = 10
var unlocked_cars: Array = ["apex-gt"]
var selected_car: String = "apex-gt"
var selected_track: int = 0
var reverse_mode: bool = false
var cup_best: int = 0
var car_custom: Dictionary = {}
var upgrades: Dictionary = {}

func _init() -> void:
	_ensure_defaults()
	load_data()

func _ensure_defaults() -> void:
	var default_paint := {
		"apex-gt": 0,
		"viper-muscle": 1,
		"baja-trophy": 2,
		"hyper-nova": 4,
		"solaris-x": 3,
	}
	for entry in CAR_CATALOG:
		var cid: String = entry["id"]
		if not car_custom.has(cid):
			car_custom[cid] = {
				"paint_idx": int(default_paint.get(cid, 0)),
				"flame_idx": 0,
				"underglow_idx": 1 if cid == "apex-gt" else 0,
				"rim_idx": 0,
			}
		if not upgrades.has(cid):
			upgrades[cid] = {"speed": 0, "grip": 0, "nitro": 0}

func is_unlocked(car_id: String) -> bool:
	return unlocked_cars.has(car_id)

func get_car_price(car_id: String) -> int:
	for entry in CAR_CATALOG:
		if entry["id"] == car_id:
			return int(entry["price"])
	return 0

func get_custom(car_id: String) -> Dictionary:
	_ensure_defaults()
	return car_custom.get(car_id, {"paint_idx": 0, "flame_idx": 0, "underglow_idx": 0, "rim_idx": 0})

func get_upgrades(car_id: String) -> Dictionary:
	_ensure_defaults()
	return upgrades.get(car_id, {"speed": 0, "grip": 0, "nitro": 0})

func get_paint_color(car_id: String) -> Color:
	var idx := clampi(int(get_custom(car_id).get("paint_idx", 0)), 0, PAINT_PALETTE.size() - 1)
	return PAINT_PALETTE[idx]["color"]

func get_flame_color(car_id: String) -> Color:
	var idx := clampi(int(get_custom(car_id).get("flame_idx", 0)), 0, FLAME_PALETTE.size() - 1)
	return FLAME_PALETTE[idx]["color"]

func get_underglow_color(car_id: String) -> Color:
	var idx := clampi(int(get_custom(car_id).get("underglow_idx", 0)), 0, UNDERGLOW_PALETTE.size() - 1)
	return UNDERGLOW_PALETTE[idx]["color"]

func get_rim_color(car_id: String) -> Color:
	var idx := clampi(int(get_custom(car_id).get("rim_idx", 0)), 0, RIM_PALETTE.size() - 1)
	return RIM_PALETTE[idx]["color"]

func get_speed_bonus(car_id: String) -> float:
	var lvl := clampi(int(get_upgrades(car_id).get("speed", 0)), 0, 3)
	return float(lvl) * 4.5

func get_grip_bonus(car_id: String) -> float:
	var lvl := clampi(int(get_upgrades(car_id).get("grip", 0)), 0, 3)
	return float(lvl) * 0.10

func get_nitro_cap(car_id: String) -> float:
	var lvl := clampi(int(get_upgrades(car_id).get("nitro", 0)), 0, 3)
	return 100.0 + float(lvl) * 18.0

func unlock_car(car_id: String) -> bool:
	if is_unlocked(car_id):
		return true
	var price := get_car_price(car_id)
	if credits >= price:
		credits -= price
		unlocked_cars.append(car_id)
		selected_car = car_id
		save_data()
		return true
	return false

func set_custom_field(car_id: String, field: String, idx: int) -> void:
	_ensure_defaults()
	car_custom[car_id][field] = idx
	save_data()

func upgrade_stat(car_id: String, stat_name: String) -> bool:
	_ensure_defaults()
	var u: Dictionary = upgrades[car_id]
	var cur := int(u.get(stat_name, 0))
	if cur >= 3:
		return false
	var cost := int(UPGRADE_COSTS[cur])
	if credits < cost:
		return false
	credits -= cost
	u[stat_name] = cur + 1
	save_data()
	return true

func add_rewards(add_cr: int, add_dia: int) -> void:
	credits += max(0, add_cr)
	diamonds += max(0, add_dia)
	save_data()

func save_data() -> void:
	if not OS.has_feature("web"):
		return
	var payload := {
		"credits": credits,
		"diamonds": diamonds,
		"unlocked_cars": unlocked_cars,
		"selected_car": selected_car,
		"selected_track": selected_track,
		"reverse_mode": reverse_mode,
		"cup_best": cup_best,
		"car_custom": car_custom,
		"upgrades": upgrades,
	}
	var json_str := JSON.stringify(payload)
	var b64 := Marshalls.utf8_to_base64(json_str)
	JavaScriptBridge.eval("try{localStorage.setItem('%s', atob('%s'));}catch(e){}" % [STORAGE_KEY, b64])

func load_data() -> void:
	if not OS.has_feature("web"):
		return
	var raw = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||'';}catch(e){return '';}})()" % STORAGE_KEY)
	if not (raw is String) or raw == "":
		return
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	credits = int(d.get("credits", credits))
	diamonds = int(d.get("diamonds", diamonds))
	var uc = d.get("unlocked_cars", unlocked_cars)
	if uc is Array and uc.size() > 0:
		unlocked_cars = uc
	selected_car = str(d.get("selected_car", selected_car))
	selected_track = clampi(int(d.get("selected_track", 0)), 0, 2)
	reverse_mode = bool(d.get("reverse_mode", false))
	cup_best = int(d.get("cup_best", 0))
	if d.get("car_custom") is Dictionary:
		for k in (d["car_custom"] as Dictionary).keys():
			car_custom[k] = d["car_custom"][k]
	if d.get("upgrades") is Dictionary:
		for k in (d["upgrades"] as Dictionary).keys():
			upgrades[k] = d["upgrades"][k]
	_ensure_defaults()
