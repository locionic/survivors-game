extends Node

## Central data, state, localization (EN/VI), and save persistence for Z-Survivor.

signal run_started
signal run_ended(victory: bool)
signal gold_updated(total_gold: int, run_gold: int)
signal locale_changed(new_locale: String)
signal arsenal_updated(weapons: Array)
signal stats_updated
signal bim_updated(bim_id: String, charges: int, max_charges: int)
signal materials_updated(materials: Dictionary)
signal noise_updated(noise_rating: float)
signal survival_resources_updated

const SAVE_PATH: String = "user://z_survivor_save.cfg"
const MAX_WEAPON_SLOTS: int = 2
const MAX_WEAPON_TIER: int = 4
const MAX_WAVES: int = 10

var locale: String = "en" # "en" default, "vi" optional
var total_gold: int = 100
var high_score: int = 0
var best_wave: int = 0
var intro_seen: bool = false
var total_crates_broken: int = 0
var total_bims_thrown: int = 0
var total_kills: int = 0
var quest_claimed: Dictionary = {"maya": false, "ren": false, "cole": false, "lin": false}
var active_radio_contact: String = "maya"
var scavenged_crates: int = 0
var scavenged_levels: int = 0

const CAMP_NPCS: Array[Dictionary] = [
	{
		"id": "maya",
		"name": "Vanguard Radio",
		"role_en": "Encrypted Extraction Frequency",
		"role_vi": "Tần Số Giải Cứu",
		"quote_en": "\"...static... Sector 7 survivor, we read you. Scavenge supply crates in the ruined houses for beacon parts and rations.\"",
		"quote_vi": "\"...rè... Người sống sót Khu 7, hãy lục soát các ngôi nhà bỏ hoang tìm linh kiện phát tín hiệu và lương thực.\"",
		"quest_en": "Scavenge 10 Supply Crates",
		"quest_vi": "Đập 10 Thùng Tiếp Tế",
		"short_quest_en": "Supply Crates",
		"short_quest_vi": "Thùng Tiếp Tế",
		"reward_en": "Reward: +40 Scrap & +10 Food Heal",
		"reward_vi": "Thưởng: +40 Phế Liệu & +10 Hồi Máu",
		"reward_badge_1_en": "+40 Scrap",
		"reward_badge_1_vi": "+40 Phế",
		"reward_badge_2_en": "+10 Heal",
		"reward_badge_2_vi": "+10 Hồi Máu",
		"goal": 10
	}
]

var selected_operator: String = "swat"
var danger_level: int = 0 # 0: Recruit, 1: Veteran, 2: Apocalypse

# Permanent meta-upgrades bought in Lobby Shop
var meta_upgrades: Dictionary = {
	"damage": 0,
	"hp": 0,
	"speed": 0,
	"magnet": 0,
	"armor": 0,
	"greed": 0
}

# Active run state
var is_run_active: bool = false
var run_gold: int = 0
var run_kills: int = 0
var run_time: float = 0.0
var current_wave: int = 1
var run_materials: Dictionary = {
	"gun_parts": 0,
	"gunpowder": 0,
	"med_chemicals": 0,
	"food_rations": 0,
	"wood_planks": 0
}
var ammo_reserve: Dictionary = {"9mm": 0, "shells": 0, "rifle": 0, "bolts": 0}
var bandage_count: int = 1
var starting_firearm: String = "pistol"
var noiseRating: float = 0.0
var noiseDecayPause: float = 0.0
var rescued_survivors: Dictionary = {"vance": false, "ash": false, "kuro": false}
var equipped_bim: String = "molotov"
var bim_charges: int = 3
var bim_max_charges: int = 3

const BIMS: Dictionary = {
	"molotov": {"id": "molotov", "name_en": "Molotov Cocktail", "name_vi": "Chai Xăng Molotov", "desc_en": "Ignites a lingering fire; moderate noise.", "desc_vi": "Tạo vùng cháy kéo dài; tiếng động vừa.", "damage": 38.0, "radius": 130.0, "noise_rating": 8, "price": 32},
	"nail_bomb": {"id": "nail_bomb", "name_en": "Nail Bomb", "name_vi": "Bom Đinh", "desc_en": "Loud shrapnel blast that wounds walkers.", "desc_vi": "Nổ mảnh đinh gây thương tích; tiếng nổ lớn.", "damage": 145.0, "radius": 165.0, "noise_rating": 28, "price": 40},
	"firecracker": {"id": "firecracker", "name_en": "Firecracker Decoy", "name_vi": "Pháo Dụ Zombie", "desc_en": "Silent throw; attracts walkers for four seconds.", "desc_vi": "Ném im lặng; dụ zombie trong bốn giây.", "damage": 0.0, "radius": 165.0, "noise_rating": 0, "price": 25}
}

# Fixed tactical loadout: melee at index 0 and firearm at index 1.
var equipped_weapons: Array[Dictionary] = []
var run_bonuses: Dictionary = {
	"damage_mult": 1.0,
	"reload_mult": 1.0,
	"melee_mult": 1.0,
	"throwable_mult": 1.0,
	"scrap_mult": 1.0,
	"fire_rate_mult": 1.0,
	"speed_mult": 1.0,
	"max_hp_bonus": 0.0,
	"armor_bonus": 0,
	"crit_chance": 0.05,
	"heal_mult": 1.0,
	"lifesteal": 0.0,
	"magnet_mult": 1.0,
	"extra_projectiles": 0
}

const OPERATORS: Dictionary = {
	"swat": {
		"id": "swat",
		"name": "Cpl. Miller (SWAT)",
		"role_en": "Ballistic Vanguard",
		"role_vi": "Đặc Nhiệm SWAT",
		"desc_en": "+25 Max HP, +2 Armor, +15% Gun Damage\nStarts with Tactical Pistol",
		"desc_vi": "+25 Máu, +2 Giáp, +15% Sát Thương Súng\nKhởi đầu: Súng Lục Tác Chiến",
		"texture": "res://assets/textures/hero_survivor.png",
		"starter_weapon": "pistol",
		"hp_bonus": 25.0, "armor": 2, "damage_mult": 1.15, "speed_mult": 1.0, "fire_rate_mult": 1.0, "crit": 0.05
	},
	"scout": {
		"id": "scout",
		"name": "Ghost (Recon)",
		"role_en": "High-Speed Flanker",
		"role_vi": "Trinh Sát Cơ Động",
		"desc_en": "+25% Move Speed, +25% Fire Rate\nStarts with Tactical SMG",
		"desc_vi": "+25% Tốc Chạy, +25% Tốc Bắn\nKhởi đầu: Tiểu Liên SMG",
		"texture": "res://assets/textures/hero_ranger.png",
		"starter_weapon": "smg",
		"hp_bonus": 0.0, "armor": 0, "damage_mult": 1.0, "speed_mult": 1.25, "fire_rate_mult": 1.25, "crit": 0.12
	},
	"pyro": {
		"id": "pyro",
		"name": "Blaze (Heavy)",
		"role_en": "Demolition & Burn",
		"role_vi": "Chuyên Gia Hỏa Lực",
		"desc_en": "+30% Damage, Heavy Crowd Control\nStarts with Riot Shotgun",
		"desc_vi": "+30% Sát Thương, Càn Quét Đám Đông\nKhởi đầu: Súng Shotgun",
		"texture": "res://assets/textures/hero_pyro.png",
		"starter_weapon": "shotgun",
		"hp_bonus": 15.0, "armor": 1, "damage_mult": 1.30, "speed_mult": 0.95, "fire_rate_mult": 0.95, "crit": 0.05
	},
	"medic": {
		"id": "medic",
		"name": "Dr. Hayes (Medic)",
		"role_en": "Combat Bio-Medic",
		"role_vi": "Bác Sĩ Quân Y",
		"desc_en": "+5% Lifesteal, +40% Pickup Magnet\nStarts with Assault Rifle",
		"desc_vi": "+5% Hút Máu, +40% Tầm Hút Đồ\nKhởi đầu: Súng Trường M4",
		"texture": "res://assets/textures/hero_knight.png",
		"starter_weapon": "rifle",
		"hp_bonus": 10.0, "armor": 1, "damage_mult": 1.05, "speed_mult": 1.08, "fire_rate_mult": 1.05, "crit": 0.08
	}
}

const WEAPONS: Dictionary = {
	"pistol": {
		"id": "pistol",
		"name_en": "9mm Pistol",
		"name_vi": "Súng Lục 9mm",
		"desc_en": "Accurate semi-auto sidearm with high crit.",
		"desc_vi": "Súng lục chính xác cao, tỷ lệ chí mạng tốt.",
		"texture": "res://assets/textures/gun_pistol.png",
		"price": 30,
		"damage": 20.0,
		"noise_rating": 3,
		"cooldown": 0.55,
		"mag_size": 12,
		"reload_time": 1.0,
		"range": 430.0,
		"pellets": 1,
		"spread_deg": 2.0,
		"speed": 640.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#FACC15"),
		"sfx": "gunshot"
	},
	"smg": {
		"id": "smg",
		"name_en": "Tactical SMG",
		"name_vi": "Tiểu Liên SMG",
		"desc_en": "Rapid-fire bullet hose for shredding runners.",
		"desc_vi": "Tốc độ xả đạn cực nhanh tiêu diệt zombie chạy.",
		"texture": "res://assets/textures/gun_smg.png",
		"price": 38,
		"damage": 11.0,
		"noise_rating": 4,
		"cooldown": 0.20,
		"mag_size": 28,
		"reload_time": 1.2,
		"range": 380.0,
		"pellets": 1,
		"spread_deg": 8.0,
		"speed": 680.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#38BDF8"),
		"sfx": "gunshot"
	},
	"shotgun": {
		"id": "shotgun",
		"name_en": "Pump Shotgun",
		"name_vi": "Súng Shotgun Bơm",
		"desc_en": "5-pellet buckshot blast that knocks back hordes.",
		"desc_vi": "Bắn 5 viên đạn chùm đẩy lùi cả bầy zombie.",
		"texture": "res://assets/textures/gun_shotgun.png",
		"price": 45,
		"damage": 14.0,
		"noise_rating": 24,
		"cooldown": 0.92,
		"mag_size": 6,
		"reload_time": 1.4,
		"range": 310.0,
		"pellets": 5,
		"spread_deg": 28.0,
		"speed": 580.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#F97316"),
		"sfx": "shotgun"
	},
	"rifle": {
		"id": "rifle",
		"name_en": "Hunting Rifle",
		"name_vi": "Súng Trường Săn",
		"desc_en": "High-caliber piercing rounds with long range.",
		"desc_vi": "Đạn xuyên phá tầm xa sát thương ổn định.",
		"texture": "res://assets/textures/gun_rifle.png",
		"price": 50,
		"damage": 24.0,
		"noise_rating": 30,
		"cooldown": 0.36,
		"mag_size": 24,
		"reload_time": 1.3,
		"range": 500.0,
		"pellets": 1,
		"spread_deg": 3.0,
		"speed": 760.0,
		"pierce": 2,
		"explosion_radius": 0.0,
		"bullet_color": Color("#4ADE80"),
		"sfx": "gunshot"
	},
	"flamer": {
		"id": "flamer",
		"name_en": "Flamethrower",
		"name_vi": "Súng Phun Lửa",
		"desc_en": "Short-range napalm stream piercing all targets.",
		"desc_vi": "Luồng lửa napalm tầm gần xuyên thấu mọi mục tiêu.",
		"texture": "res://assets/textures/gun_flamer.png",
		"price": 52,
		"damage": 13.0,
		"noise_rating": 20,
		"cooldown": 0.16,
		"mag_size": 40,
		"reload_time": 1.5,
		"range": 240.0,
		"pellets": 2,
		"spread_deg": 18.0,
		"speed": 390.0,
		"pierce": 4,
		"explosion_radius": 0.0,
		"bullet_color": Color("#FB923C"),
		"sfx": "gunshot"
	},
	"rpg": {
		"id": "rpg",
		"name_en": "Rocket Launcher",
		"name_vi": "Súng Phóng Lựu RPG",
		"desc_en": "Fires explosive warheads dealing massive AoE blast.",
		"desc_vi": "Bắn tên lửa nổ diện rộng càn quét đàn zombie.",
		"texture": "res://assets/textures/gun_rpg.png",
		"price": 65,
		"damage": 58.0,
		"noise_rating": 35,
		"cooldown": 1.35,
		"mag_size": 2,
		"reload_time": 2.0,
		"range": 520.0,
		"pellets": 1,
		"spread_deg": 0.0,
		"speed": 500.0,
		"pierce": 1,
		"explosion_radius": 110.0,
		"bullet_color": Color("#EF4444"),
		"sfx": "explosion"
	},
	"knife": {
		"id": "knife", "name_en": "Combat Knife", "name_vi": "Dao Chiến Đấu",
		"desc_en": "Fast, silent close-range stab.", "desc_vi": "Đâm cận chiến nhanh và im lặng.",
		"texture": "res://assets/textures/combat_machete.png", "price": 28, "mode": "melee",
		"damage": 26.0, "noise_rating": 0, "cooldown": 0.34, "mag_size": 999, "reload_time": 0.1,
		"range": 62.0, "melee_arc": 45.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#E2E8F0"), "sfx": "hit"
	},
	"machete": {
		"id": "machete", "name_en": "Machete", "name_vi": "Mã Tấu",
		"desc_en": "Silent 120-degree cleave with knockback.", "desc_vi": "Chém im lặng 120 độ, đẩy lùi zombie.",
		"texture": "res://assets/textures/combat_machete.png", "price": 42, "mode": "melee",
		"damage": 48.0, "noise_rating": 0, "cooldown": 0.82, "mag_size": 999, "reload_time": 0.1,
		"range": 84.0, "melee_arc": 120.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#CBD5E1"), "sfx": "hit"
	},
	"fire_axe": {
		"id": "fire_axe", "name_en": "Fire Axe", "name_vi": "Rìu Cứu Hỏa",
		"desc_en": "Heavy silent cleave with a powerful stagger.", "desc_vi": "Chém nặng im lặng, làm choáng mạnh.",
		"texture": "res://assets/textures/axe.png", "price": 54, "mode": "melee",
		"damage": 82.0, "noise_rating": 0, "cooldown": 1.15, "mag_size": 999, "reload_time": 0.1,
		"range": 92.0, "melee_arc": 105.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#F59E0B"), "sfx": "hit"
	},
	"crossbow": {
		"id": "crossbow", "name_en": "Hunting Crossbow", "name_vi": "Nỏ Săn",
		"desc_en": "Silent piercing bolt with high critical damage.", "desc_vi": "Nỏ im lặng, xuyên phá và chí mạng cao.",
		"texture": "res://assets/textures/gun_rifle.png", "price": 62, "mode": "ranged",
		"damage": 42.0, "noise_rating": 0, "cooldown": 1.0, "mag_size": 1, "reload_time": 1.6,
		"range": 520.0, "pellets": 1, "spread_deg": 0.5, "speed": 900.0, "pierce": 4,
		"explosion_radius": 0.0, "bullet_color": Color("#E2E8F0"), "sfx": "hit", "crit_bonus": 0.3
	}
}

const SHOP_ITEMS: Array[Dictionary] = [
	{"id": "ration", "name_en": "Combat Rations", "name_vi": "Lương Khô Quân Nhu", "desc_en": "+20 Max HP & Instant Full Heal", "desc_vi": "+20 Máu Tối Đa & Hồi Đầy Máu", "price": 32, "stat": "hp", "val": 20.0},
	{"id": "hollow_pt", "name_en": "Hollow-Point Ammo", "name_vi": "Đạn Đầu Rỗng", "desc_en": "+18% Gun Damage", "desc_vi": "+18% Sát Thương Súng", "price": 38, "stat": "damage", "val": 0.18},
	{"id": "trigger", "name_en": "Hair Trigger", "name_vi": "Cò Súng Nhạy", "desc_en": "+18% Attack Speed", "desc_vi": "+18% Tốc Độ Bắn", "price": 38, "stat": "fire_rate", "val": 0.18},
	{"id": "kevlar", "name_en": "Kevlar Vest", "name_vi": "Áo Giáp Kevlar", "desc_en": "+3 Armor, -5% Move Speed", "desc_vi": "+3 Giáp, -5% Tốc Chạy", "price": 36, "stat": "armor", "val": 3.0},
	{"id": "boots", "name_en": "Recon Boots", "name_vi": "Giày Trinh Sát", "desc_en": "+15% Move Speed", "desc_vi": "+15% Tốc Độ Chạy", "price": 30, "stat": "speed", "val": 0.15},
	{"id": "laser_sight", "name_en": "Red Dot Sight", "name_vi": "Kính Ngắm Laser", "desc_en": "+12% Crit Chance", "desc_vi": "+12% Tỷ Lệ Chí Mạng", "price": 34, "stat": "crit", "val": 0.12},
	{"id": "leech_stim", "name_en": "Bio-Leech Stim", "name_vi": "Huyết Thanh Hút Máu", "desc_en": "+5% Lifesteal on Hit", "desc_vi": "+5% Hút Máu Khi Bắn", "price": 44, "stat": "lifesteal", "val": 0.05},
	{"id": "magnet_coil", "name_en": "Loot Magnet", "name_vi": "Nam Châm Thu Gom", "desc_en": "+45% Pickup Radius", "desc_vi": "+45% Bán Kính Hút Đồ", "price": 26, "stat": "magnet", "val": 0.45},
	{"id": "field_medkit", "name_en": "Field Medkit", "name_vi": "Túi Cứu Thương Dã Chiến", "desc_en": "+25% Healing", "desc_vi": "+25% Hiệu Quả Hồi Máu", "price": 35, "stat": "healing", "val": 0.25}
]

func _ready() -> void:
	load_save()

func t(en_text: String, vi_text: String) -> String:
	return vi_text if locale == "vi" else en_text

func toggle_locale() -> void:
	locale = "vi" if locale == "en" else "en"
	save_game()
	emit_signal("locale_changed", locale)

func get_operator_data() -> Dictionary:
	return OPERATORS.get(selected_operator, OPERATORS["swat"])

func start_new_run() -> void:
	is_run_active = true
	run_gold = 55 # Enough to buy a 2nd gun or item right away!
	run_kills = 0
	run_time = 0.0
	current_wave = 1
	scavenged_crates = 0
	scavenged_levels = 0
	run_materials = {"gun_parts": 0, "gunpowder": 0, "med_chemicals": 0, "food_rations": 0, "wood_planks": 0}
	ammo_reserve = {"9mm": 0, "shells": 0, "rifle": 0, "bolts": 0}
	bandage_count = 1
	noiseRating = 0.0
	noiseDecayPause = 0.0
	rescued_survivors = {"vance": false, "ash": false, "kuro": false}

	var op := get_operator_data()
	starting_firearm = str(op["starter_weapon"])
	equipped_bim = "molotov"
	bim_max_charges = 3
	bim_charges = bim_max_charges
	equipped_weapons.clear()
	equipped_weapons.append({"id": "knife", "tier": 1})
	equipped_weapons.append({"id": op["starter_weapon"], "tier": 1})

	run_bonuses = {
		"damage_mult": float(op["damage_mult"]) + float(meta_upgrades["damage"]) * 0.10,
		"firearm_damage_mult": 1.0,
		"reload_mult": 1.0,
		"melee_mult": 1.0,
		"throwable_mult": 1.0,
		"scrap_mult": 1.0,
		"hp_regen_inside": 0.0,
		"fire_rate_mult": float(op["fire_rate_mult"]),
		"speed_mult": float(op["speed_mult"]) + float(meta_upgrades["speed"]) * 0.08,
		"max_hp_bonus": float(op["hp_bonus"]) + float(meta_upgrades["hp"]) * 20.0,
		"armor_bonus": int(op["armor"]) + int(meta_upgrades["armor"]),
		"crit_chance": float(op["crit"]),
		"heal_mult": 1.0,
		"lifesteal": 0.05 if selected_operator == "medic" else 0.0,
		"magnet_mult": (1.4 if selected_operator == "medic" else 1.0) + float(meta_upgrades["magnet"]) * 0.25,
		"extra_projectiles": 0
	}
	emit_signal("run_started")
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	emit_signal("materials_updated", run_materials)
	emit_signal("survival_resources_updated")
	emit_signal("noise_updated", noiseRating)
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("stats_updated")

func has_scavenged_draft() -> bool:
	return scavenged_crates > 0 or scavenged_levels > 0

func consume_scavenged_draft() -> void:
	scavenged_crates = 0
	scavenged_levels = 0

func end_run(victory: bool) -> void:
	if not is_run_active:
		return
	is_run_active = false
	var bonus := 200 if victory else 0
	total_gold += run_gold + bonus
	var score := run_kills * 15 + int(run_time) * 5 + (500 if victory else 0)
	if score > high_score:
		high_score = score
	if current_wave > best_wave:
		best_wave = current_wave
	save_game()
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("run_ended", victory)

func add_gold(amount: int) -> void:
	var mult := 1.0 + float(meta_upgrades["greed"]) * 0.15
	mult *= float(run_bonuses.get("scrap_mult", 1.0))
	var gained := maxi(1, int(round(float(amount) * mult)))
	run_gold += gained
	emit_signal("gold_updated", total_gold, run_gold)

func set_noise(value: float) -> void:
	var next_rating := clampf(value, 0.0, 100.0)
	if is_equal_approx(noiseRating, next_rating):
		return
	noiseRating = next_rating
	emit_signal("noise_updated", noiseRating)

func add_noise(amount: float) -> void:
	if amount > 0.0:
		set_noise(noiseRating + amount)
		noiseDecayPause = 0.8

func tick_noise(delta: float) -> void:
	if noiseDecayPause > 0.0:
		noiseDecayPause = maxf(0.0, noiseDecayPause - delta)
	else:
		set_noise(noiseRating - 6.0 * delta)

func rescue_survivor(survivor_id: String) -> bool:
	if not rescued_survivors.has(survivor_id) or bool(rescued_survivors[survivor_id]):
		return false
	rescued_survivors[survivor_id] = true
	match survivor_id:
		"vance":
			run_bonuses["hp_regen_inside"] = float(run_bonuses.get("hp_regen_inside", 0.0)) + 2.0
			run_bonuses["heal_mult"] = float(run_bonuses.get("heal_mult", 1.0)) + 0.25
		"ash":
			run_bonuses["reload_mult"] = float(run_bonuses.get("reload_mult", 1.0)) * 1.2
			run_bonuses["firearm_damage_mult"] = float(run_bonuses.get("firearm_damage_mult", 1.0)) * 1.15
		"kuro":
			run_bonuses["melee_mult"] = float(run_bonuses.get("melee_mult", 1.0)) * 1.3
			run_bonuses["throwable_mult"] = float(run_bonuses.get("throwable_mult", 1.0)) * 1.3
			run_bonuses["scrap_mult"] = float(run_bonuses.get("scrap_mult", 1.0)) * 1.2
	emit_signal("stats_updated")
	return true

func add_craft_material(material_id: String, amount: int = 1) -> void:
	if amount <= 0 or not run_materials.has(material_id):
		return
	run_materials[material_id] = int(run_materials[material_id]) + amount
	emit_signal("materials_updated", run_materials)
	if material_id == "wood_planks":
		emit_signal("survival_resources_updated")

func ammo_type_for_weapon(weapon_id: String) -> String:
	match weapon_id:
		"pistol", "smg":
			return "9mm"
		"shotgun":
			return "shells"
		"rifle":
			return "rifle"
		"crossbow":
			return "bolts"
		_:
			return ""

func add_ammo(ammo_type: String, amount: int) -> void:
	if amount <= 0 or not ammo_reserve.has(ammo_type):
		return
	ammo_reserve[ammo_type] = int(ammo_reserve[ammo_type]) + amount
	emit_signal("survival_resources_updated")

func add_bandages(amount: int = 1) -> void:
	if amount <= 0:
		return
	bandage_count += amount
	emit_signal("survival_resources_updated")

func add_wood_planks(amount: int = 1) -> void:
	if amount <= 0:
		return
	run_materials["wood_planks"] = int(run_materials.get("wood_planks", 0)) + amount
	emit_signal("materials_updated", run_materials)
	emit_signal("survival_resources_updated")

func consume_bandage() -> bool:
	if bandage_count <= 0:
		return false
	bandage_count -= 1
	emit_signal("survival_resources_updated")
	return true

func consume_barricade_resources() -> bool:
	if run_gold < 15 or int(run_materials.get("wood_planks", 0)) < 3:
		return false
	run_gold -= 15
	run_materials["wood_planks"] = int(run_materials["wood_planks"]) - 3
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("materials_updated", run_materials)
	emit_signal("survival_resources_updated")
	return true

func has_craft_materials(costs: Dictionary) -> bool:
	for material_id in costs:
		if int(run_materials.get(material_id, 0)) < int(costs[material_id]):
			return false
	return true

func consume_craft_materials(costs: Dictionary) -> bool:
	if not has_craft_materials(costs):
		return false
	for material_id in costs:
		run_materials[material_id] = int(run_materials[material_id]) - int(costs[material_id])
	emit_signal("materials_updated", run_materials)
	return true

func _merge_parts_cost(tier: int) -> int:
	return 0 if tier < 2 else tier

func _has_merge_parts(tier: int) -> bool:
	return int(run_materials.get("gun_parts", 0)) >= _merge_parts_cost(tier)

func _loadout_slot_for_weapon(weapon_id: String) -> int:
	return 0 if str(WEAPONS.get(weapon_id, {}).get("mode", "ranged")) == "melee" else 1

func _loadout_slot_occupied(slot_index: int) -> bool:
	for weapon in equipped_weapons:
		if _loadout_slot_for_weapon(str(weapon.get("id", ""))) == slot_index:
			return true
	return false

func buy_weapon(weapon_id: String, price: int, tier: int = 1) -> bool:
	if run_gold < price:
		return false
	var slot_index := _loadout_slot_for_weapon(weapon_id)
	if slot_index < equipped_weapons.size():
		run_gold -= price
		equipped_weapons[slot_index] = {"id": weapon_id, "tier": tier}
		emit_signal("arsenal_updated", equipped_weapons)
		emit_signal("gold_updated", total_gold, run_gold)
		return true
	if equipped_weapons.size() >= MAX_WEAPON_SLOTS:
		return false
	run_gold -= price
	equipped_weapons.insert(slot_index, {"id": weapon_id, "tier": tier})
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func can_merge_weapon(weapon_id: String, tier: int) -> bool:
	if tier >= MAX_WEAPON_TIER:
		return false
	var count := 0
	for w in equipped_weapons:
		if w["id"] == weapon_id and w["tier"] == tier:
			count += 1
	return count >= 2 and _has_merge_parts(tier)

func merge_weapons(weapon_id: String, tier: int) -> bool:
	if not can_merge_weapon(weapon_id, tier):
		return false
	var first_idx := -1
	var second_idx := -1
	for i in range(equipped_weapons.size()):
		if equipped_weapons[i]["id"] == weapon_id and equipped_weapons[i]["tier"] == tier:
			if first_idx == -1:
				first_idx = i
			else:
				second_idx = i
				break
	if second_idx == -1:
		return false
	if not consume_craft_materials({"gun_parts": _merge_parts_cost(tier)}):
		return false
	equipped_weapons[first_idx]["tier"] = tier + 1
	equipped_weapons.remove_at(second_idx)
	emit_signal("arsenal_updated", equipped_weapons)
	return true

func sell_weapon(index: int) -> int:
	if index < 0 or index >= equipped_weapons.size() or equipped_weapons.size() <= 1:
		return 0
	var w := equipped_weapons[index]
	var base_price := int(WEAPONS.get(w["id"], {}).get("price", 30))
	var refund := int(float(base_price) * pow(1.6, w["tier"] - 1) * 0.6)
	equipped_weapons.remove_at(index)
	run_gold += refund
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return refund

func drop_weapon(index: int) -> Dictionary:
	if index < 0 or index >= equipped_weapons.size():
		return {}
	var weapon: Dictionary = equipped_weapons[index].duplicate(true)
	equipped_weapons.remove_at(index)
	emit_signal("arsenal_updated", equipped_weapons)
	return weapon

func salvage_weapon(index: int) -> int:
	if index < 0 or index >= equipped_weapons.size():
		return 0
	var weapon: Dictionary = equipped_weapons[index]
	var base_price := int(WEAPONS.get(weapon.get("id", ""), {}).get("price", 30))
	var tier := int(weapon.get("tier", 1))
	var refund := int(round(float(base_price) * pow(1.6, tier - 1) * 0.45))
	equipped_weapons.remove_at(index)
	run_gold += refund
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return refund

func loot_weapon_would_full(weapon_id: String, tier: int = 1) -> bool:
	return _loadout_slot_occupied(_loadout_slot_for_weapon(weapon_id))

func loot_weapon(weapon_id: String, tier: int = 1, modifier: String = "") -> int:
	# Returns 1 when the matching loadout slot is free, otherwise 0 for a swap prompt.
	var slot_index := _loadout_slot_for_weapon(weapon_id)
	if _loadout_slot_occupied(slot_index):
		return 0
	if equipped_weapons.size() < MAX_WEAPON_SLOTS:
		var new_weapon := {"id": weapon_id, "tier": tier}
		if not modifier.is_empty():
			new_weapon["modifier"] = modifier
		equipped_weapons.insert(mini(slot_index, equipped_weapons.size()), new_weapon)
		emit_signal("arsenal_updated", equipped_weapons)
		return 1
	return 0

func can_craft_weapon() -> bool:
	if run_gold < 40 or not has_craft_materials({"gun_parts": 2, "gunpowder": 1}):
		return false
	if equipped_weapons.size() < MAX_WEAPON_SLOTS:
		return true
	for weapon in equipped_weapons:
		var tier := int(weapon.get("tier", 1))
		if tier < MAX_WEAPON_TIER and int(run_materials.get("gun_parts", 0)) >= 2 + _merge_parts_cost(tier):
			return true
	return false

func craft_random_weapon() -> Dictionary:
	if not can_craft_weapon():
		return {}
	var weapon_id := ""
	var tier := 1
	if equipped_weapons.size() >= MAX_WEAPON_SLOTS:
		var mergeable: Array[Dictionary] = []
		for weapon in equipped_weapons:
			var owned_tier := int(weapon.get("tier", 1))
			if owned_tier < MAX_WEAPON_TIER and int(run_materials.get("gun_parts", 0)) >= 2 + _merge_parts_cost(owned_tier):
				mergeable.append(weapon)
		if mergeable.is_empty():
			return {}
		var selected: Dictionary = mergeable[randi() % mergeable.size()]
		weapon_id = str(selected["id"])
		tier = int(selected["tier"])
	else:
		var keys := WEAPONS.keys()
		weapon_id = str(keys[randi() % keys.size()])
	var modifiers := ["incendiary", "piercing", "chain_shock", "crit_boost"]
	var modifier: String = modifiers[randi() % modifiers.size()]
	var result := loot_weapon(weapon_id, tier, modifier)
	if result == 0:
		return {}
	consume_craft_materials({"gun_parts": 2, "gunpowder": 1})
	run_gold -= 40
	emit_signal("gold_updated", total_gold, run_gold)
	return {"id": weapon_id, "tier": tier, "modifier": modifier, "result": result}

func can_craft_gadget() -> bool:
	return run_gold >= 25 and has_craft_materials({"gunpowder": 2})

func craft_gadget() -> bool:
	if not can_craft_gadget():
		return false
	var gadgets := ["molotov", "nail_bomb", "firecracker"]
	equipped_bim = gadgets[randi() % gadgets.size()]
	bim_max_charges += 1
	bim_charges = mini(bim_max_charges, bim_charges + 2)
	consume_craft_materials({"gunpowder": 2})
	run_gold -= 25
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	return true

func can_craft_stim() -> bool:
	return run_gold >= 20 and has_craft_materials({"med_chemicals": 1, "food_rations": 1})

func craft_survival_stim() -> bool:
	if not can_craft_stim():
		return false
	consume_craft_materials({"med_chemicals": 1, "food_rations": 1})
	run_gold -= 20
	run_bonuses["max_hp_bonus"] = float(run_bonuses.get("max_hp_bonus", 0.0)) + 15.0
	run_bonuses["speed_mult"] = float(run_bonuses.get("speed_mult", 1.0)) + 0.08
	run_bonuses["hp_regen"] = float(run_bonuses.get("hp_regen", 0.0)) + 1.0
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and player.has_method("refresh_stats"):
		player.refresh_stats()
		if player.has_method("heal"):
			player.heal(25.0)
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("stats_updated")
	return true

func swap_lowest_weapon(weapon_id: String, tier: int = 1) -> int:
	if not loot_weapon_would_full(weapon_id, tier) or equipped_weapons.is_empty():
		return -1
	var slot_index := _loadout_slot_for_weapon(weapon_id)
	if slot_index >= equipped_weapons.size():
		return -1
	var old_weapon: Dictionary = equipped_weapons[slot_index]
	var old_id: String = old_weapon["id"]
	var old_tier := int(old_weapon["tier"])
	var base_price := int(WEAPONS.get(old_id, {}).get("price", 30))
	var refund := int(float(base_price) * pow(1.6, old_tier - 1) * 0.5)
	equipped_weapons[slot_index] = {"id": weapon_id, "tier": tier}
	run_gold += refund
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return refund

func apply_gear_item(item: Dictionary) -> void:
	var val := float(item.get("val", 0.0))
	match item.get("stat", ""):
		"hp":
			run_bonuses["max_hp_bonus"] += val
			var p := get_tree().get_first_node_in_group("player")
			if p and p.has_method("heal"):
				p.heal(999.0)
		"damage":
			run_bonuses["damage_mult"] += val
		"fire_rate":
			run_bonuses["fire_rate_mult"] += val
		"armor":
			run_bonuses["armor_bonus"] += int(val)
			run_bonuses["speed_mult"] = maxf(0.65, run_bonuses["speed_mult"] - 0.05)
		"speed":
			run_bonuses["speed_mult"] += val
		"crit":
			run_bonuses["crit_chance"] = minf(0.85, run_bonuses["crit_chance"] + val)
		"lifesteal":
			run_bonuses["lifesteal"] += val
		"healing":
			run_bonuses["heal_mult"] += val
		"magnet":
			run_bonuses["magnet_mult"] += val
	emit_signal("stats_updated")

func apply_shop_item(item: Dictionary) -> bool:
	var price := int(item.get("price", 0))
	if run_gold < price:
		return false
	run_gold -= price
	var val := float(item.get("val", 0.0))
	match item.get("stat", ""):
		"hp":
			run_bonuses["max_hp_bonus"] += val
			var p := get_tree().get_first_node_in_group("player")
			if p and p.has_method("heal"):
				p.heal(999.0)
		"damage":
			run_bonuses["damage_mult"] += val
		"fire_rate":
			run_bonuses["fire_rate_mult"] += val
		"armor":
			run_bonuses["armor_bonus"] += int(val)
			run_bonuses["speed_mult"] = maxf(0.65, run_bonuses["speed_mult"] - 0.05)
		"speed":
			run_bonuses["speed_mult"] += val
		"crit":
			run_bonuses["crit_chance"] = minf(0.85, run_bonuses["crit_chance"] + val)
		"lifesteal":
			run_bonuses["lifesteal"] += val
		"healing":
			run_bonuses["heal_mult"] += val
		"magnet":
			run_bonuses["magnet_mult"] += val
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("stats_updated")
	return true

func get_meta_cost(stat_key: String) -> int:
	return 40 + int(meta_upgrades.get(stat_key, 0)) * 35

func buy_meta_upgrade(stat_key: String) -> bool:
	var lvl := int(meta_upgrades.get(stat_key, 0))
	if lvl >= 5:
		return false
	var cost := get_meta_cost(stat_key)
	if total_gold < cost:
		return false
	total_gold -= cost
	meta_upgrades[stat_key] = lvl + 1
	save_game()
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func get_quest_progress(npc_id: String) -> int:
	match npc_id:
		"maya": return total_crates_broken
		"ren": return total_bims_thrown
		"cole": return total_kills
		"lin": return best_wave
	return 0

func claim_npc_quest(npc_id: String) -> bool:
	if quest_claimed.get(npc_id, false):
		return false
	for npc in CAMP_NPCS:
		if npc["id"] == npc_id:
			if get_quest_progress(npc_id) < int(npc["goal"]):
				return false
			quest_claimed[npc_id] = true
			match npc_id:
				"maya":
					total_gold += 40
				"ren":
					total_gold += 50
				"cole":
					total_gold += 60
					meta_upgrades["damage"] = mini(5, int(meta_upgrades["damage"]) + 1)
				"lin":
					total_gold += 80
					meta_upgrades["hp"] = mini(5, int(meta_upgrades["hp"]) + 1)
			save_game()
			emit_signal("gold_updated", total_gold, run_gold)
			return true
	return false

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "locale", locale)
	cfg.set_value("meta", "total_gold", total_gold)
	cfg.set_value("meta", "high_score", high_score)
	cfg.set_value("meta", "best_wave", best_wave)
	cfg.set_value("meta", "intro_seen", intro_seen)
	cfg.set_value("meta", "total_crates_broken", total_crates_broken)
	cfg.set_value("meta", "total_bims_thrown", total_bims_thrown)
	cfg.set_value("meta", "total_kills", total_kills)
	cfg.set_value("meta", "selected_operator", selected_operator)
	cfg.set_value("meta", "danger_level", danger_level)
	for k in meta_upgrades.keys():
		cfg.set_value("upgrades", k, meta_upgrades[k])
	for qk in quest_claimed.keys():
		cfg.set_value("quests", qk, quest_claimed[qk])
	cfg.save(SAVE_PATH)

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	locale = str(cfg.get_value("meta", "locale", "en"))
	total_gold = int(cfg.get_value("meta", "total_gold", 100))
	high_score = int(cfg.get_value("meta", "high_score", 0))
	best_wave = int(cfg.get_value("meta", "best_wave", 0))
	intro_seen = bool(cfg.get_value("meta", "intro_seen", false))
	total_crates_broken = int(cfg.get_value("meta", "total_crates_broken", 0))
	total_bims_thrown = int(cfg.get_value("meta", "total_bims_thrown", 0))
	total_kills = int(cfg.get_value("meta", "total_kills", 0))
	selected_operator = str(cfg.get_value("meta", "selected_operator", "swat"))
	if not OPERATORS.has(selected_operator):
		selected_operator = "swat"
	danger_level = clampi(int(cfg.get_value("meta", "danger_level", 0)), 0, 2)
	for k in meta_upgrades.keys():
		meta_upgrades[k] = int(cfg.get_value("upgrades", k, 0))
	for qk in quest_claimed.keys():
		quest_claimed[qk] = bool(cfg.get_value("quests", qk, false))
