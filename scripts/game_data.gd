extends Node

## Central data, state, localization (EN/VI), and save persistence for Z-Survivor.

signal run_started
signal run_ended(victory: bool)
signal gold_updated(total_gold: int, run_gold: int)
signal locale_changed(new_locale: String)
signal arsenal_updated(weapons: Array)
signal stats_updated
signal meta_scrap_updated(meta_scrap: int)
signal bim_updated(bim_id: String, charges: int, max_charges: int)
signal materials_updated(materials: Dictionary)
signal noise_updated(noise_rating: float)
signal survival_resources_updated
signal fever_updated(fever_level: float, antibiotics: int)
signal clock_updated(day: int, hour: float, is_night: bool)
signal medal_unlocked(medal_id: String, reward_scrap: int)
signal input_mode_changed(mode: String)
signal bounty_updated(bounty: Dictionary)
signal bounty_completed(bounty: Dictionary, reward_run: int, reward_meta: int)
signal night_condition_changed(cond_id: String)
signal perf_settings_changed()

const GAME_VERSION: String = "2.34.0"
const SAVE_PATH: String = "user://z_survivor_save.cfg"
const MAX_WEAPON_SLOTS: int = 2
const MAX_WEAPON_TIER: int = 4
const MAX_WAVES: int = 10
const WEAPON_MODIFIERS: Array[String] = ["incendiary", "piercing", "chain_shock", "crit_boost", "cryo_tipped", "vampiric", "corrosive", "concussive"]

var locale: String = "en" # "en" default, "vi" optional
var bgm_volume: float = 0.80
var sfx_volume: float = 0.90
var player_callsign: String = ""
var leaderboard_client_id: String = ""
var local_daily_scores: Dictionary = {}
var last_daily_rank: int = -1
var total_gold: int = 100
var meta_scrap: int = 0
var last_banked_meta_scrap: int = 0
var high_score: int = 0
var best_wave: int = 0
var intro_seen: bool = false
var total_crates_broken: int = 0
var total_containers_searched: int = 0
var total_barricades_built: int = 0
var total_survivors_rescued: int = 0
var total_bims_thrown: int = 0
var total_kills: int = 0
var total_bounties_completed: int = 0
var total_thermal_shocks: int = 0
var total_elites_slain: int = 0
var total_traps_triggered: int = 0
var total_storms_survived: int = 0
var total_weapons_reforged: int = 0
var total_airdrops_opened: int = 0
var total_corrosive_kills: int = 0
var total_vehicles_detonated: int = 0
var total_stomp_kills: int = 0
var total_stealth_kills: int = 0
var total_melee_kills: int = 0
var total_bandages_used: int = 0
var career_best_kill_streak: int = 0
var quest_claimed: Dictionary = {
	"vanguard_radio": false, "broadcast": false, "shelter": false,
	"maya": false,
	"ren": false, "cole": false, "lin": false
}
var active_radio_contact: String = "vanguard_radio"
var scavenged_crates: int = 0
var scavenged_levels: int = 0

const CAMP_NPCS: Array[Dictionary] = [
	{
		"id": "vanguard_radio",
		"name": "Vanguard Radio",
		"name_vi": "Radio Tiên Phong",
		"role_en": "Encrypted Extraction Frequency",
		"role_vi": "Tần Số Giải Cứu",
		"quote_en": "\"...static... Search abandoned containers for ammunition and medical supplies.\"",
		"quote_vi": "\"...rè... Hãy lục soát các thùng đồ bỏ hoang để tìm đạn và vật tư y tế.\"",
		"quest_en": "Search Containers",
		"quest_vi": "Lục Soát Thùng Đồ",
		"short_quest_en": "SEARCH CONTAINERS",
		"short_quest_vi": "LỤC SOÁT THÙNG",
		"reward_en": "Reward: +40 Scrap, +6 Ammo & +1 Bandage",
		"reward_vi": "Thưởng: +40 Phế Liệu, +6 Đạn & +1 Băng Gạc",
		"reward_badge_1_en": "+40 Scrap",
		"reward_badge_1_vi": "+40 Phế",
		"reward_badge_2_en": "+6 Ammo",
		"reward_badge_2_vi": "+6 Đạn",
		"reward_badge_3_en": "+1 Bandage",
		"reward_badge_3_vi": "+1 Băng",
		"goal": 12,
		"progress_key": "containers"
	},
	{
		"id": "broadcast",
		"name": "Survivor Broadcast",
		"name_vi": "Phát Thanh Người Sống Sót",
		"role_en": "Rescue Distress Frequency",
		"role_vi": "Tần Số Cầu Cứu",
		"quote_en": "\"Three survivors are trapped nearby. Bring them home to the Safehouse.\"",
		"quote_vi": "\"Ba người sống sót đang mắc kẹt gần đây. Hãy đưa họ về Nhà An Toàn.\"",
		"quest_en": "Rescue Survivors",
		"quest_vi": "Giải Cứu Người Sống Sót",
		"short_quest_en": "RESCUE SURVIVORS",
		"short_quest_vi": "GIẢI CỨU",
		"reward_en": "Reward: +50 Scrap & +5 Wood Planks",
		"reward_vi": "Thưởng: +50 Phế Liệu & +5 Ván Gỗ",
		"reward_badge_1_en": "+50 Scrap",
		"reward_badge_1_vi": "+50 Phế",
		"reward_badge_2_en": "+5 Planks",
		"reward_badge_2_vi": "+5 Ván",
		"reward_badge_3_en": "",
		"reward_badge_3_vi": "",
		"goal": 3,
		"progress_key": "rescues"
	},
	{
		"id": "shelter",
		"name": "Shelter Network",
		"name_vi": "Mạng Lưới Nơi Trú Ẩn",
		"role_en": "Safehouse Defense Network",
		"role_vi": "Mạng Lưới Phòng Thủ",
		"quote_en": "\"Reinforce the shelter entrances before the next horde arrives.\"",
		"quote_vi": "\"Gia cố lối vào nơi trú ẩn trước khi bầy xác sống tiếp theo kéo đến.\"",
		"quest_en": "Build Barricades",
		"quest_vi": "Dựng Chướng Ngại",
		"short_quest_en": "BUILD BARRICADES",
		"short_quest_vi": "DỰNG CHẮN",
		"reward_en": "Reward: +50 Scrap & +5 Wood Planks",
		"reward_vi": "Thưởng: +50 Phế Liệu & +5 Ván Gỗ",
		"reward_badge_1_en": "+50 Scrap",
		"reward_badge_1_vi": "+50 Phế",
		"reward_badge_2_en": "+5 Planks",
		"reward_badge_2_vi": "+5 Ván",
		"reward_badge_3_en": "",
		"reward_badge_3_vi": "",
		"goal": 6,
		"progress_key": "barricades"
	}
]

var selected_operator: String = "swat"
var danger_level: int = 0 # 0: Recruit, 1: Veteran, 2: Apocalypse

# Permanent meta-upgrades bought in Lobby Shop
var meta_upgrades: Dictionary = {
	"ammo_scavenge": 0,
	"hp": 0,
	"speed": 0,
	"stamina": 0,
	"armor": 0,
	"greed": 0
}

const SAFEHOUSE_UPGRADES: Array[Dictionary] = [
	{
		"id": "reinforced_timber",
		"name_en": "Reinforced Timber",
		"name_vi": "Gỗ Gia Cố",
		"desc_en": "+1 starting wood plank per rank",
		"desc_vi": "+1 ván gỗ khởi đầu mỗi cấp",
		"max_rank": 3,
		"base_cost": 30,
		"cost_step": 25
	},
	{
		"id": "tactical_flashlight",
		"name_en": "Tactical Flashlight",
		"name_vi": "Đèn Pin Chiến Thuật",
		"desc_en": "+10% vision cone range per rank",
		"desc_vi": "+10% tầm chiếu đèn pin mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "quiet_boots",
		"name_en": "Quiet Boots",
		"name_vi": "Giày Êm",
		"desc_en": "-8% movement noise per rank",
		"desc_vi": "-8% tiếng bước chân mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "field_vest",
		"name_en": "Field Vest",
		"name_vi": "Áo Giáp Dã Chiến",
		"desc_en": "+8 starting max HP per rank",
		"desc_vi": "+8 máu tối đa khởi đầu mỗi cấp",
		"max_rank": 3,
		"base_cost": 30,
		"cost_step": 25
	},
	{
		"id": "scavengers_eye",
		"name_en": "Scavenger's Eye",
		"name_vi": "Mắt Lục Soát",
		"desc_en": "+15% container search speed per rank",
		"desc_vi": "+15% tốc độ lục thùng mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "field_generator",
		"name_en": "Auxiliary Battery",
		"name_vi": "Ắc Quy Dự Phòng",
		"desc_en": "+15% generator fuel cap & -12% burn rate per rank",
		"desc_vi": "+15% bình xăng máy phát & -12% tiêu hao mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "salvage_bench",
		"name_en": "Salvage Workbench",
		"name_vi": "Bàn Tái Chế",
		"desc_en": "-10% Workbench crafting & reroll scrap cost per rank",
		"desc_vi": "-10% phế liệu chế tạo & đổi hàng mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "ammo_press",
		"name_en": "Field Ammo Press",
		"name_vi": "Máy Nạp Đạn Dã Chiến",
		"desc_en": "+15% starting reserve ammo per rank (min +2)",
		"desc_vi": "+15% đạn dự trữ khởi đầu mỗi cấp (tối thiểu +2)",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "field_clinic",
		"name_en": "Field Trauma Kit",
		"name_vi": "Túi Cấp Cứu Dã Chiến",
		"desc_en": "+1 starting bandage per rank",
		"desc_vi": "+1 băng gạc khởi đầu mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "perimeter_wire",
		"name_en": "Barbed Perimeter",
		"name_vi": "Hàng Rào Kẽm Gai",
		"desc_en": "+15% barricade Max HP per rank & slows attackers (1.5s)",
		"desc_vi": "+15% Máu hàng rào mỗi cấp & làm chậm zombie đập cửa (1.5s)",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "cqc_conditioning",
		"name_en": "CQC Conditioning",
		"name_vi": "Huấn Luyện Cận Chiến",
		"desc_en": "+12% melee DMG & -10% melee stamina cost per rank",
		"desc_vi": "+12% ST cận chiến & -10% thể lực vung mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	},
	{
		"id": "weather_rig",
		"name_en": "Storm Insulation",
		"name_vi": "Giáp Chống Bão",
		"desc_en": "-8% incoming DMG during active Night Storms per rank",
		"desc_vi": "-8% sát thương nhận vào khi có thời tiết đêm mỗi cấp",
		"max_rank": 3,
		"base_cost": 35,
		"cost_step": 25
	}
]

var camp_upgrades: Dictionary = {
	"reinforced_timber": 0,
	"tactical_flashlight": 0,
	"quiet_boots": 0,
	"field_vest": 0,
	"scavengers_eye": 0,
	"field_generator": 0,
	"salvage_bench": 0,
	"ammo_press": 0,
	"field_clinic": 0,
	"perimeter_wire": 0,
	"cqc_conditioning": 0,
	"weather_rig": 0
}

# Active run state
var is_run_active: bool = false
var run_gold: int = 0
var run_kills: int = 0
var run_elites_slain: int = 0
var run_time: float = 0.0
var current_wave: int = 1
var run_materials: Dictionary = {
	"gun_parts": 0,
	"gunpowder": 0,
	"med_chemicals": 0,
	"food_rations": 0,
	"wood_planks": 0
}
var ammo_reserve: Dictionary = {"9mm": 0, "shells": 0, "rifle": 0, "bolts": 0, "heavy": 0}
var bandage_count: int = 1
var shown_dawn_dilemma_ids: Array[String] = []
var starting_firearm: String = "pistol"
var starting_magazine_rounds: int = 12
var pending_start_ammo: Dictionary = {}
var pending_start_bandages: int = 0
var pending_start_planks: int = 0
var noiseRating: float = 0.0
var noiseDecayPause: float = 0.0
var zombie_kills_by_kind: Dictionary = {
	"walker": 0, "runner": 0, "bloater": 0, "spitter": 0,
	"breacher": 0, "screamer": 0, "alpha": 0, "boss": 0,
	"juggernaut_boss": 0, "cryo_boss": 0
}
var rescued_survivors: Dictionary = {"vance": false, "ash": false, "kuro": false}
var abandoned_survivor_ids: Array[String] = []
var selected_sector: String = "sector7"
var selected_district: String = "sector_7"
var best_wave_by_district: Dictionary = {"sector_7": 0, "industrial_yard": 0, "quarantine_lab": 0}
var endless_mode: bool = false
var barricade_kit_count: int = 0
var unlocked_intel_logs: Array[String] = []
var story_quest_stage: int = 0
var story_containers_run: int = 0
var story_alpha_slain: bool = false
var story_sector4_entered: bool = false
var dawn_choices_compassion: int = 0
var dawn_choices_pragmatic: int = 0
var touch_interact_held: bool = false
var touch_barricade_held: bool = false
var gamepad_interact_held: bool = false
var gamepad_barricade_held: bool = false
var active_input_mode: String = "kbm"
var unlocked_medals: Array[String] = []
var screen_shake_enabled: bool = true
var damage_numbers_enabled: bool = true
var low_fx_mode: bool = false
var show_fps_counter: bool = false
var operator_stats: Dictionary = {
	"swat": {"kills": 0, "best_wave": 0, "extractions": 0},
	"scout": {"kills": 0, "best_wave": 0, "extractions": 0},
	"pyro": {"kills": 0, "best_wave": 0, "extractions": 0},
	"medic": {"kills": 0, "best_wave": 0, "extractions": 0},
}

func _default_operator_stats() -> Dictionary:
	return {
		"swat": {"kills": 0, "best_wave": 0, "extractions": 0},
		"scout": {"kills": 0, "best_wave": 0, "extractions": 0},
		"pyro": {"kills": 0, "best_wave": 0, "extractions": 0},
		"medic": {"kills": 0, "best_wave": 0, "extractions": 0},
	}

func ensure_operator_stats(op_id: String) -> Dictionary:
	var oid: String = op_id if OPERATORS.has(op_id) else "swat"
	if not (operator_stats is Dictionary):
		operator_stats = _default_operator_stats()
	var existing: Variant = operator_stats.get(oid, null)
	if not (existing is Dictionary):
		operator_stats[oid] = {"kills": 0, "best_wave": 0, "extractions": 0}
	else:
		var entry: Dictionary = existing as Dictionary
		if not entry.has("kills"):
			entry["kills"] = 0
		if not entry.has("best_wave"):
			entry["best_wave"] = 0
		if not entry.has("extractions"):
			entry["extractions"] = 0
	return operator_stats[oid] as Dictionary

func _normalize_operator_stats(saved_val: Variant = null) -> void:
	var normalized: Dictionary = _default_operator_stats()
	if saved_val is Dictionary:
		var src: Dictionary = saved_val as Dictionary
		for oid: String in ["swat", "scout", "pyro", "medic"]:
			var raw_entry: Variant = src.get(oid, null)
			if raw_entry is Dictionary:
				var e: Dictionary = raw_entry as Dictionary
				normalized[oid] = {
					"kills": maxi(0, int(e.get("kills", 0))),
					"best_wave": maxi(0, int(e.get("best_wave", 0))),
					"extractions": maxi(0, int(e.get("extractions", 0))),
				}
	operator_stats = normalized

func get_operator_mastery_rank(op_id: String) -> int:
	var st: Dictionary = ensure_operator_stats(op_id)
	var kills: int = int(st.get("kills", 0))
	var op_best: int = int(st.get("best_wave", 0))
	var extracts: int = int(st.get("extractions", 0))
	var rank: int = 0
	if kills >= 15:
		rank += 1
	if op_best >= 5:
		rank += 1
	if kills >= 100:
		rank += 1
	if extracts >= 1:
		rank += 1
	if op_best >= 12 or kills >= 300:
		rank += 1
	return rank

func get_operator_rank_label(op_id: String) -> String:
	const ROMAN_RANKS: Array[String] = ["", "I", "II", "III", "IV", "V"]
	return ROMAN_RANKS[clampi(get_operator_mastery_rank(op_id), 0, 5)]

func get_operator_mastery_bonus_text(op_id: String) -> String:
	var oid: String = op_id if OPERATORS.has(op_id) else "swat"
	match oid:
		"swat":
			return t("R II: +10% Reload • R IV: +4 Shells • R V: +1 Armor", "R II: +10% Nạp • R IV: +4 Đạn • R V: +1 Giáp")
		"scout":
			return t("R II: +10% Search • R IV: +15 Stamina • R V: +10% Crit", "R II: +10% Lục • R IV: +15 Thể Lực • R V: +10% Chí Mạng")
		"pyro":
			return t("R II: +10% Fire • R IV: +1 Powder • R V: +1 Tool", "R II: +10% Lửa • R IV: +1 Thuốc Súng • R V: +1 Vật Ném")
		"medic":
			return t("R II: +10% Heal • R IV: +1 Anti • R V: +1 Bandage/15% Res", "R II: +10% Hồi • R IV: +1 K.Sinh • R V: +1 Băng/15% Kháng")
		_:
			return ""

func set_screen_shake_enabled(enabled: bool) -> void:
	screen_shake_enabled = enabled
	save_game()

func set_damage_numbers_enabled(enabled: bool) -> void:
	damage_numbers_enabled = enabled
	save_game()

func set_low_fx_mode(enabled: bool) -> void:
	low_fx_mode = enabled
	perf_settings_changed.emit()
	save_game()

func set_show_fps_counter(enabled: bool) -> void:
	show_fps_counter = enabled
	perf_settings_changed.emit()
	save_game()

func set_input_mode(mode: String) -> void:
	if not (mode in ["kbm", "gamepad", "touch"]):
		return
	if active_input_mode == mode:
		return
	active_input_mode = mode
	input_mode_changed.emit(mode)

func prompt_key(action_name: String) -> String:
	var is_pad: bool = active_input_mode == "gamepad"
	match action_name:
		"interact":
			return "X" if is_pad else "F"
		"barricade":
			return "B"
		"reload":
			return "Y" if is_pad else "R"
		"heal":
			return "R3" if is_pad else "Q"
		"tool":
			return "RB" if is_pad else "E"
		"map":
			return "BACK" if is_pad else "M"
		"crouch", "stealth":
			return "L3" if is_pad else "C"
		"dash", "shove":
			return "A" if is_pad else "SPACE"
		"swap":
			return "LB" if is_pad else "X"
		"antibiotics":
			return "D-DOWN" if is_pad else "H"
		_:
			return action_name.to_upper()

func is_interact_held() -> bool:
	return Input.is_key_pressed(KEY_F) or touch_interact_held or gamepad_interact_held

func is_barricade_held() -> bool:
	return Input.is_key_pressed(KEY_B) or touch_barricade_held or gamepad_barricade_held

const SECTORS: Dictionary = {
	"sector7": {
		"id": "sector7",
		"name_en": "SECTOR 7 · CROSSROADS",
		"name_vi": "KHU 7 · NGÃ TƯ",
		"desc_en": "Quarantine hub, 5 landmarks, central Helipad LZ",
		"desc_vi": "Trung tâm cách ly, 5 địa điểm, bãi đáp LZ giữa phố",
	},
	"sector4": {
		"id": "sector4",
		"name_en": "SECTOR 4 · RAIL YARD",
		"name_vi": "KHU 4 · BÃI TÀU",
		"desc_en": "Freight tracks, Rail Depot & Armory Gate (+15% Scrap)",
		"desc_vi": "Đường ray hàng hóa, Ga Tàu & Cổng Vũ Khí (+15% Phế Liệu)",
	},
}

const DISTRICTS: Dictionary = {
	"sector_7": {
		"id": "sector_7",
		"name_en": "SECTOR 7 — SUBURBS",
		"name_vi": "KHU 7 — NGOẠI Ô",
		"summary_en": "Balanced loot • open sightlines • 5 shelters",
		"summary_vi": "Vật phẩm cân bằng • tầm nhìn rộng • 5 nơi trú",
		"loot_badge_en": "BALANCED LOOT",
		"loot_badge_vi": "VẬT PHẨM CÂN BẰNG",
		"threat_badge_en": "STANDARD THREAT",
		"threat_badge_vi": "NGUY HIỂM TIÊU CHUẨN",
		"palette": "#343842",
		"road_tint": "#B8C0CC",
		"loot_bias": {"scrap": 1.0, "planks": 1.0, "barrels": 3},
		"threat_pressure": 1.0,
		"houses": [
			{"pos": [ -340, -260 ], "size": [280, 220], "label_en": "SAFEHOUSE", "label_vi": "NHÀ AN TOÀN", "hint_en": "WORKBENCH & SCRAP", "hint_vi": "BÀN SỬA & PHẾ LIỆU", "theme": "safehouse", "roof": "#3D3532"},
			{"pos": [380, -240], "size": [260, 200], "label_en": "CLINIC", "label_vi": "PHÒNG KHÁM", "hint_en": "MEDKITS & STIMS", "hint_vi": "TÚI CỨU THƯƠNG & HỒI SỨC", "theme": "clinic", "roof": "#323C44"},
			{"pos": [-360, 310], "size": [270, 210], "label_en": "DINER", "label_vi": "QUÁN ĂN", "hint_en": "FOOD & SPEED", "hint_vi": "THỨC ĂN & TỐC ĐỘ", "theme": "diner", "roof": "#42332F"},
			{"pos": [390, 320], "size": [290, 220], "label_en": "HARDWARE", "label_vi": "TIỆM SỬA CHỮA", "hint_en": "BOMBS & HEAVY", "hint_vi": "BOM & VŨ KHÍ NẶNG", "theme": "hardware", "roof": "#363B42"},
			{"pos": [0, -560], "size": [310, 220], "label_en": "POLICE POST", "label_vi": "ĐỒN CẢNH SÁT", "hint_en": "GUNS & ARMOR", "hint_vi": "SÚNG & GIÁP", "theme": "police", "roof": "#2C3546"}
		],
		"barrel_spots": [[-320, 95], [245, 135], [-65, 295]]
	},
	"industrial_yard": {
		"id": "industrial_yard",
		"name_en": "SECTOR 9 — INDUSTRIAL YARD",
		"name_vi": "KHU 9 — XƯỞNG CÔNG NGHIỆP",
		"summary_en": "Heavy horde • tight alleys • scrap bias",
		"summary_vi": "Bầy mạnh • hẻm chật • thiên về phế liệu",
		"loot_badge_en": "SCRAP + PLANKS",
		"loot_badge_vi": "PHẾ LIỆU + VÁN",
		"threat_badge_en": "HEAVY THREAT",
		"threat_badge_vi": "NGUY HIỂM CỰC ĐỘ",
		"palette": "#252A2F",
		"road_tint": "#9BA6B2",
		"loot_bias": {"scrap": 1.35, "planks": 1.5, "barrels": 6},
		"threat_pressure": 1.35,
		"houses": [
			{"pos": [-330, -250], "size": [300, 220], "label_en": "SAFEHOUSE", "label_vi": "NHÀ AN TOÀN", "hint_en": "WORKBENCH & SCRAP", "hint_vi": "BÀN SỬA & PHẾ LIỆU", "theme": "safehouse", "roof": "#423830"},
			{"pos": [350, -260], "size": [330, 230], "label_en": "WAREHOUSE", "label_vi": "KHO HÀNG", "hint_en": "SCRAP & PLANKS", "hint_vi": "PHẾ LIỆU & VÁN GỖ", "theme": "warehouse", "roof": "#40464E"},
			{"pos": [-350, 300], "size": [300, 220], "label_en": "HARDWARE DEPOT", "label_vi": "KHO CƠ KHÍ", "hint_en": "BIMs & EXPLOSIVES", "hint_vi": "BIM & CHẤT NỔ", "theme": "hardware", "roof": "#4B3F33"},
			{"pos": [360, 310], "size": [270, 210], "label_en": "POWER STATION", "label_vi": "TRẠM ĐIỆN", "hint_en": "GENERATORS & AMMO", "hint_vi": "MÁY PHÁT & ĐẠN", "theme": "power", "roof": "#33444D"}
		],
		"barrel_spots": [[-260, 20], [210, -90], [-55, 240], [420, 80], [-430, 380], [40, -380]]
	},
	"quarantine_lab": {
		"id": "quarantine_lab",
		"name_en": "SECTOR 12 — CRYO LAB",
		"name_vi": "KHU 12 — PHÒNG THÍ NGHIỆM",
		"summary_en": "Flooded cryo-lab • toxic leaks • med & tech bias",
		"summary_vi": "Phòng lab ngập nước • khí độc • thiên về y tế & công nghệ",
		"loot_badge_en": "MEDS + CRYOTECH",
		"loot_badge_vi": "Y TẾ + CÔNG NGHỆ",
		"threat_badge_en": "CRYO BIO-HAZARD",
		"threat_badge_vi": "NGUY CƠ SINH HỌC",
		"palette": "#192632",
		"road_tint": "#8EA6BE",
		"loot_bias": {"scrap": 1.45, "planks": 1.25, "barrels": 5, "meds": 1.5},
		"threat_pressure": 1.45,
		"houses": [
			{"pos": [-340, -260], "size": [290, 220], "label_en": "SAFEHOUSE", "label_vi": "NHÀ AN TOÀN", "hint_en": "WORKBENCH & SCRAP", "hint_vi": "BÀN SỬA & PHẾ LIỆU", "theme": "safehouse", "roof": "#2E3B42"},
			{"pos": [360, -250], "size": [300, 220], "label_en": "CRYO BAY", "label_vi": "KHO ĐÔNG LẠNH", "hint_en": "MEDS & ANTIBIOTICS", "hint_vi": "THUỐC & KHÁNG SINH", "theme": "cryo", "roof": "#243D4D"},
			{"pos": [-350, 300], "size": [310, 220], "label_en": "RESEARCH LAB", "label_vi": "VIỆN NGHIÊN CỨU", "hint_en": "CHEMS & PLASMA TECH", "hint_vi": "HÓA CHẤT & VŨ KHÍ", "theme": "lab", "roof": "#233340"},
			{"pos": [360, 300], "size": [280, 210], "label_en": "REACTOR CORE", "label_vi": "LÕI PHẢN ỨNG", "hint_en": "AMMO & FUEL CELLS", "hint_vi": "ĐẠN & PIN NĂNG LƯỢNG", "theme": "power", "roof": "#283848"}
		],
		"barrel_spots": [[-240, 30], [235, -75], [-60, 235], [410, 85], [-420, 390]]
	}
}

const INTEL_LOGS: Array[Dictionary] = [
	{
		"id": "log_safehouse",
		"district": "sector_7",
		"speaker": "VANGUARD-01",
		"hint_en": "Search Safehouse containers",
		"hint_vi": "Lục soát thùng trong Nhà An Toàn",
		"title_en": "INTEL #01 — SAFEHOUSE STATIC",
		"title_vi": "TÌNH BÁO #01 — TÍN HIỆU SAFEHOUSE",
		"body_en": "Day 0: Emergency shutters locked. Power grid failing across Sector 7. If you're hearing this loop, hold the workbench and keep the generator fueled until Relay Bravo answers.",
		"body_vi": "Ngày 0: Cửa cuốn khẩn cấp đã khóa. Lưới điện Khu 7 đang sụp đổ. Nếu nghe được bản ghi này, hãy giữ bàn chế tạo và chờ Trạm Bravo phản hồi."
	},
	{
		"id": "log_clinic",
		"district": "sector_7",
		"speaker": "DR. VANCE",
		"hint_en": "Search Clinic containers in Sector 7",
		"hint_vi": "Lục soát thùng trong Phòng Khám (Khu 7)",
		"title_en": "INTEL #02 — PATIENT ZERO TRIAGE",
		"title_vi": "TÌNH BÁO #02 — HỒ SƠ BỆNH NHÂN ĐẦU TIÊN",
		"body_en": "Antibiotics slow the fever, but bites from mutated Bio-Titans carry a bioluminescent strain. Do NOT let survivors bleed out outside the Safehouse perimeter.",
		"body_vi": "Kháng sinh làm chậm cơn sốt, nhưng vết cắn từ Bio-Titan mang chủng phát quang sinh học. Đừng để người sống sót gục ngã ngoài Safehouse."
	},
	{
		"id": "log_police",
		"district": "sector_7",
		"speaker": "CAPT. REYES",
		"hint_en": "Search Police Post containers",
		"hint_vi": "Lục soát thùng trong Đồn Cảnh Sát",
		"title_en": "INTEL #03 — PERIMETER BREACH",
		"title_vi": "TÌNH BÁO #03 — VỠ VÀNH ĐAI",
		"body_en": "Order 44-B failed. Heavy gunfire from the Police Post drew every runner within six blocks. Crossbows and batons buy you time—save 12-gauge shells for horde surges.",
		"body_vi": "Mệnh lệnh 44-B thất bại. Tiếng súng từ Đồn Cảnh Sát đã kéo toàn bộ zombie tới. Nỏ và dùi cui giúp giữ im lặng—hãy để dành đạn cho đợt tràn."
	},
	{
		"id": "log_hardware",
		"district": "sector_7",
		"speaker": "KURO",
		"hint_en": "Search Hardware containers",
		"hint_vi": "Lục soát thùng trong Tiệm Cơ Khí",
		"title_en": "INTEL #04 — FREIGHT & FUEL",
		"title_vi": "TÌNH BÁO #04 — HÀNG HÓA & NHIÊN LIỆU",
		"body_en": "Raided Hardware & Sector 4 Rail Yard for timber and black powder. Barricade every doorway before 19:00—and toss Molotovs at the choke points.",
		"body_vi": "Đã gom gỗ và thuốc súng ở Tiệm Sửa Chữa & Bãi Tàu Khu 4. Hãy chặn mọi cửa trước 19:00—và ném Molotov vào điểm nghẽn."
	},
	{
		"id": "log_warehouse",
		"district": "industrial_yard",
		"speaker": "FOREMAN HALE",
		"hint_en": "Search Warehouse containers in Sector 9",
		"hint_vi": "Lục soát thùng trong Kho Hàng (Khu 9)",
		"title_en": "INTEL #05 — YARD LOCKDOWN MANIFEST",
		"title_vi": "TÌNH BÁO #05 — NHẬT KÝ PHONG TỎA KHO",
		"body_en": "Sector 9 freight cranes jammed during the evacuation stampede. We sealed 40 crates of timber and salvage inside the Warehouse—watch the tight alleys when the sirens trip.",
		"body_vi": "Cần trục hàng hóa Khu 9 bị kẹt giữa làn sóng di tản. Chúng tôi đã niêm phong 40 kiện gỗ và phế liệu trong Kho Hàng—cẩn thận các hẻm hẹp khi còi báo động hú."
	},
	{
		"id": "log_power",
		"district": "industrial_yard",
		"speaker": "TECH. SATO",
		"hint_en": "Search Power Station containers in Sector 9",
		"hint_vi": "Lục soát thùng trong Trạm Điện (Khu 9)",
		"title_en": "INTEL #06 — GRID OVERLOAD LOG",
		"title_vi": "TÌNH BÁO #06 — NHẬT KÝ QUÁ TẢI TRẠM ĐIỆN",
		"body_en": "Substation turbines are running on reserve diesel. The hum draws armored Breachers and Bio-Titans straight into Sector 9—keep Relay Bravo's extraction transponder lit until dawn.",
		"body_vi": "Tuabin trạm điện đang chạy bằng dầu dự phòng. Tiếng ầm ĩ kéo đám Breacher giáp dày và Bio-Titan thẳng vào Khu 9—giữ máy phát tín hiệu giải cứu hoạt động tới bình minh."
	},
	{
		"id": "log_cryo",
		"district": "quarantine_lab",
		"speaker": "DR. VANCE",
		"hint_en": "Search Cryo Bay containers in Sector 12",
		"hint_vi": "Lục soát thùng trong Kho Đông Lạnh (Khu 12)",
		"title_en": "INTEL #07 — CRYO CONTAINMENT BREACH",
		"title_vi": "TÌNH BÁO #07 — RÒ RỈ KHO ĐÔNG LẠNH",
		"body_en": "Sub-zero coolant pipes ruptured beneath Cryo Bay. Subject Zero adapted to liquid nitrogen—frost armor dulls pellets unless cracked by thermite or sustained headshots.",
		"body_vi": "Ống dẫn nitơ lỏng dưới Kho Đông Lạnh đã vỡ. Vật Thí Nghiệm Số 0 thích nghi với cái lạnh sâu—giáp băng chỉ nứt dưới hỏa lực hoặc đạn xuyên giáp."
	},
	{
		"id": "log_lab",
		"district": "quarantine_lab",
		"speaker": "COL. KANE",
		"hint_en": "Search Research Lab containers in Sector 12",
		"hint_vi": "Lục soát thùng trong Viện Nghiên Cứu (Khu 12)",
		"title_en": "INTEL #08 — PROJECT CRYO-STALKER",
		"title_vi": "TÌNH BÁO #08 — DỰ ÁN CRYO-STALKER",
		"body_en": "Vault doors melted open during Night 4 blackout. Extract any med-chem samples from Research Lab and hold Central Reactor LZ until Vanguard clears the sector.",
		"body_vi": "Cửa hầm thí nghiệm đã tan chảy trong đêm mất điện thứ 4. Hãy thu hồi mẫu hóa chất ở Viện Nghiên Cứu và giữ bãi đáp Lõi Phản Ứng."
	},
	{
		"id": "log_elites",
		"district": "industrial_yard",
		"speaker": "ASH",
		"hint_en": "Slay an Elite infected mutant",
		"hint_vi": "Hạ gục một quái Tinh Anh",
		"title_en": "INTEL #09 — APEX MUTANTS",
		"title_vi": "TÌNH BÁO #09 — CHỦNG TINH ANH",
		"body_en": "Amber-glowing Apex variants started leading packs after Night 3. They shrug off glancing hits and move faster—use piercing fire or thermal shock to drop them and claim their salvage.",
		"body_vi": "Các biến thể Tinh Anh phát sáng hổ phách bắt đầu dẫn đầu bầy từ Đêm 3. Chúng chịu đòn tốt và nhanh hơn—hãy dùng đạn xuyên giáp hoặc sốc nhiệt để hạ gục và thu chiến lợi phẩm."
	},
	{
		"id": "log_weather",
		"district": "quarantine_lab",
		"speaker": "DR. VANCE",
		"hint_en": "Survive a Blood Moon, Acid Rain, or Cryo Fog night",
		"hint_vi": "Trải qua đêm Trăng Máu, Mưa Axit hoặc Sương Mù Đặc",
		"title_en": "INTEL #10 — STORM ANOMALIES",
		"title_vi": "TÌNH BÁO #10 — BÃO DỊ THƯỜNG",
		"body_en": "Atmospheric fallout is destabilizing the quarantine grid. Blood Moons whip infected into a frenzy, Acid Rain amplifies thermal and corrosive burns, and Cryo Fog blinds walkers while favoring stealth strikes.",
		"body_vi": "Bụi sinh học đang làm biến đổi thời tiết khu cách ly. Trăng Máu khiến xác sống điên cuồng, Mưa Axit khuếch đại cháy và ăn mòn, còn Sương Mù Đặc làm giảm tầm nhìn của chúng."
	},
	{
		"id": "log_airdrops",
		"district": "sector_7",
		"speaker": "VANGUARD-01",
		"hint_en": "Crack any Military Supply Airdrop",
		"hint_vi": "Mở bất kỳ Thùng Tiếp Tế Quân Sự nào",
		"title_en": "INTEL #11 — VANGUARD SUPPLY DROPS",
		"title_vi": "TÌNH BÁO #11 — TIẾP TẾ VANGUARD",
		"body_en": "Autonomous cargo drones drop flare-marked crates along quarantine roads every wave. Hold inside the green beacon ring to crack the seal for Tier-2 wildcards, gear, and gadgets.",
		"body_vi": "Drone chở hàng tự hành thả thùng pháo sáng dọc đường khu cách ly mỗi đợt. Đứng trong vòng xanh để phá niêm phong lấy vũ khí bậc 2, trang bị và vật ném."
	},
	{
		"id": "log_caustic",
		"district": "quarantine_lab",
		"speaker": "DR. VANCE",
		"hint_en": "Slay any Corroded infected mutant",
		"hint_vi": "Hạ bất kỳ zombie nào đang bị Ăn Mòn",
		"title_en": "INTEL #12 — CAUSTIC SOLVENTS",
		"title_vi": "TÌNH BÁO #12 — DUNG MÔI ĂN MÒN",
		"body_en": "Industrial acid rain strips keratin plating off Breachers and frost shells off Sector 12 mutants. Pairing Corrosive rounds with Caustic Payload melts armored packs before they breach the Safehouse.",
		"body_vi": "Mưa axit công nghiệp làm tan lớp giáp của Breacher và vỏ băng của đột biến Khu 12. Kết hợp đạn Ăn Mòn với Đầu Đạn Axit giúp hạ nhanh bầy quái giáp dày trước khi chúng phá cửa."
	},
	{
		"id": "log_vehicles",
		"district": "sector_7",
		"speaker": "VANGUARD-01",
		"hint_en": "Detonate any abandoned vehicle in the streets",
		"hint_vi": "Cho nổ bất kỳ chiếc xe bỏ hoang nào trên phố",
		"title_en": "INTEL #13 — STREET DEMOLITIONS",
		"title_vi": "TÌNH BÁO #13 — PHÁ HỦY ĐƯỜNG PHỐ",
		"body_en": "Fuel-logged sedans double as mobile claymores. Lure hordes with a car alarm, then ignite the chassis with explosives or Rigged Ignition to clear entire blocks and harvest Gun Parts.",
		"body_vi": "Xe bỏ hoang còn xăng là mìn di động cực mạnh. Dụ bầy xác sống bằng còi xe rồi bắn nổ thân xe kết hợp Kíp Nổ Xe để quét sạch cả khu phố và thu thêm Linh Kiện."
	},
	{
		"id": "log_stealth",
		"district": "sector_7",
		"speaker": "VANGUARD-01",
		"hint_en": "Eliminate an infected from stealth crouch",
		"hint_vi": "Hạ gục một xác sống từ trạng thái ẩn nấp",
		"title_en": "INTEL #14 — ACOUSTIC DISCIPLINE",
		"title_vi": "TÌNH BÁO #14 — KỶ LUẬT ÂM THANH",
		"body_en": "Crouching cuts footstep noise and primes Silent Takedown ambushes for 1.5s after breaking cover. Pair low-profile movement with window vaults to outflank night packs without pulling the entire block.",
		"body_vi": "Cúi người giảm tiếng bước chân và kích hoạt đòn Hạ Sát Thầm Lặng trong 1.5s sau khi rời ẩn nấp. Kết hợp di chuyển êm ái với trèo cửa sổ để đánh bọc hậu bầy đêm mà không kéo cả khu phố."
	},
	{
		"id": "log_melee_doctrine",
		"district": "sector_7",
		"speaker": "VANGUARD-01",
		"hint_en": "Eliminate an infected with a melee weapon",
		"hint_vi": "Hạ gục một xác sống bằng vũ khí cận chiến",
		"title_en": "INTEL #15 — CLOSE-QUARTERS DOCTRINE",
		"title_vi": "TÌNH BÁO #15 — HỌC THUYẾT CẬN CHIẾN",
		"body_en": "When magazines run dry at midnight, cold steel keeps the perimeter quiet. Chain consecutive swings under Blade Tempo to accelerate strikes and recover stamina on every third connect, and invest in CQC Conditioning between runs.",
		"body_vi": "Khi hết đạn giữa đêm, vũ khí lạnh giúp giữ hàng rào yên tĩnh. Đánh liên tiếp với Nhịp Đao để tăng tốc vung và hồi thể lực ở mỗi đòn thứ 3, kết hợp nâng cấp Huấn Luyện Cận Chiến tại Trại."
	},
	{
		"id": "log_ash_squall",
		"district": "industrial_yard",
		"speaker": "VANGUARD-01",
		"hint_en": "Encounter an Ash Squall night condition",
		"hint_vi": "Gặp thời tiết đêm Bão Tro Tàn",
		"title_en": "INTEL #16 — BAROMETRIC TELEMETRY",
		"title_vi": "TÌNH BÁO #16 — ĐO ĐẠC KHÍ ÁP",
		"body_en": "Ash Squall gusts smother sound by 25% while superheating Molotovs, Nail Bombs, and close-quarters strikes (+20% DMG). Pair Thermal Optics with Storm Insulation to turn severe weather into a tactical advantage.",
		"body_vi": "Gió Bão Tro Tàn giảm 25% bán kính tiếng động đồng thời khuếch đại Bom Xăng, Bom Đinh và đòn cận chiến (+20% ST). Kết hợp Kính Nhiệt với Giáp Chống Bão để biến thời tiết khắc nghiệt thành lợi thế."
	},
	{
		"id": "log_blackbox",
		"district": "quarantine_lab",
		"speaker": "DR. VANCE",
		"hint_en": "Decode the Signal Relay Tower at dawn",
		"hint_vi": "Giải mã Tháp Phát Tín Hiệu lúc bình minh",
		"title_en": "INTEL #17 — QUARANTINE BLACKBOX",
		"title_vi": "TÌNH BÁO #17 — HỘP ĐEN CÁCH LY",
		"body_en": "Final relay log before containment failed: the Cryo-Stalker adapts to prolonged gunfire but falters against staggered thermal shocks and EMP disruption. Keep Trauma Dressings and Combat Stimulants ready for extended midnight holds.",
		"body_vi": "Nhật ký cuối trước khi phong tỏa sụp đổ: Cryo-Stalker thích nghi với hỏa lực kéo dài nhưng suy yếu trước sốc nhiệt và xung EMP. Luôn giữ Băng Cầm Máu và Huyết Thanh Chiến Đấu sẵn sàng cho các đợt trụ đêm."
	},
]

const BESTIARY_DATA: Array[Dictionary] = [
	{
		"id": "walker", "title_en": "QUARANTINE WALKER", "title_vi": "ZOMBIE LANG THANG",
		"role_en": "SWARM INFANTRY", "role_vi": "QUÂN ĐÔNG ĐẢO",
		"hp": 30, "speed": 78, "dmg": 10, "color": "#9CA3AF",
		"tip_en": "Slow individually, deadly in packs at broken windows. Shove (Space) knocks them prone for fatal stomps.",
		"tip_vi": "Chậm khi đi lẻ nhưng cực nguy hiểm khi tràn qua cửa sổ. Đẩy ngã (Space) để giẫm kết liễu."
	},
	{
		"id": "runner", "title_en": "FERAL RUNNER", "title_vi": "KẺ SĂN ĐUỔI",
		"role_en": "HIGH-SPEED FLANKER", "role_vi": "TỐC ĐỘ CAO",
		"hp": 18, "speed": 148, "dmg": 8, "color": "#FB7185",
		"tip_en": "Sprints fast when alerted by gunfire. Keep shotguns or sweeping melee arcs ready around corners.",
		"tip_vi": "Chạy rất nhanh khi nghe tiếng súng. Luôn thủ sẵn shotgun hoặc cận chiến khi vào góc khuất."
	},
	{
		"id": "bloater", "title_en": "TOXIC BLOATER", "title_vi": "QUÁI BỤNG ĐỘC",
		"role_en": "ACID BURST TANK", "role_vi": "NỔ AXIT ĐỘC",
		"hp": 68, "speed": 58, "dmg": 16, "color": "#4ADE80",
		"tip_en": "Ruptures on death into a corrosive puddle. Finish from range and kite crowds through its splash.",
		"tip_vi": "Phát nổ thành vũng axit khi chết. Kết liễu từ xa và dụ bầy zombie đi qua vùng độc."
	},
	{
		"id": "spitter", "title_en": "ACID SPITTER", "title_vi": "PHUN AXIT TẦM XA",
		"role_en": "RANGED ARTILLERY", "role_vi": "TẤN CÔNG TẦM XA",
		"hp": 42, "speed": 68, "dmg": 12, "color": "#A3E635",
		"tip_en": "Lobs corrosive bile bolts from outside your flashlight. Sidestep glow projectiles and snipe early.",
		"tip_vi": "Phun đạn axit từ ngoài vùng sáng đèn pin. Né đạn xanh lục và tiêu diệt sớm."
	},
	{
		"id": "breacher", "title_en": "RIOT BREACHER", "title_vi": "KẺ PHÁ CHẮN GIÁP DÀY",
		"role_en": "SIEGE ARMOR", "role_vi": "PHÁ CỬA SỔ / VÁN",
		"hp": 150, "speed": 52, "dmg": 18, "color": "#60A5FA",
		"tip_en": "Heavy SWAT plating shrugs weak grazing hits and tears barricades apart fast. Focus high-pierce fire.",
		"tip_vi": "Giáp chống bạo động dày và phá ván chắn cực nhanh. Ưu tiên vũ khí xuyên giáp hoặc bom đinh."
	},
	{
		"id": "screamer", "title_en": "SIREN SCREAMER", "title_vi": "QUÁI HÉT BÁO ĐỘNG",
		"role_en": "HORDE MAGNET", "role_vi": "GỌI BẦY ĐÔNG",
		"hp": 22, "speed": 118, "dmg": 7, "color": "#F472B6",
		"tip_en": "Telegraphs a crimson shriek that draws nearby zombies into full sprint. Interrupt during its 0.8s windup.",
		"tip_vi": "Hú còi đỏ kéo toàn bộ zombie lân cận lao tới. Ngắt chiêu ngay khi thấy vòng báo động."
	},
	{
		"id": "alpha", "title_en": "ALPHA BRUTE", "title_vi": "TRÙM ALPHA",
		"role_en": "NIGHT 1 BOSS", "role_vi": "TRÙM ĐÊM 1",
		"hp": 260, "speed": 104, "dmg": 16, "color": "#F59E0B",
		"tip_en": "Hunts Night 1 survivors before Sector Gate unlocks. Dodge telegraphed ground slams and bait into cars.",
		"tip_vi": "Xuất hiện cuối Đêm 1 trước khi mở cổng khu mới. Né vòng giậm đất và dụ gần xe nổ."
	},
	{
		"id": "boss", "title_en": "APEX BIO-TITAN", "title_vi": "BIO-TITAN TỐI THƯỢNG",
		"role_en": "SECTOR 7 APEX BOSS", "role_vi": "TRÙM CUỐI KHU 7",
		"hp": 950, "speed": 92, "dmg": 24, "color": "#22C55E",
		"tip_en": "Sector 7 apex mutant with shockwave slams and high-speed charges. Burn it down with Synergy Perks.",
		"tip_vi": "Đột biến tối thượng Khu 7 với cú giậm địa chấn và húc thẳng. Tận dụng kỹ năng hiệp lực."
	},
	{
		"id": "juggernaut_boss", "title_en": "SIEGE JUGGERNAUT", "title_vi": "JUGGERNAUT THIẾT GIÁP",
		"role_en": "SECTOR 9 APEX BOSS", "role_vi": "TRÙM CUỐI KHU 9",
		"hp": 1250, "speed": 72, "dmg": 32, "color": "#F97316",
		"tip_en": "Armored industrial colossus smashing barricades in one blow. Keep moving laterally out of its magma ring.",
		"tip_vi": "Khổng lồ thiết giáp Khu 9 nghiền nát ván chắn. Luôn di chuyển ngang để thoát vòng chấn động."
	},
	{
		"id": "cryo_boss", "title_en": "CRYO-STALKER ZERO", "title_vi": "CRYO-STALKER SỐ 0",
		"role_en": "SECTOR 12 APEX BOSS", "role_vi": "TRÙM CUỐI KHU 12",
		"hp": 1150, "speed": 98, "dmg": 28, "color": "#22D3EE",
		"tip_en": "Hyper-agile Sector 12 lab horror firing sub-zero frostnova slams that chill movement speed. Fire & explosions melt it.",
		"tip_vi": "Ác mộng phòng thí nghiệm Khu 12 với chiêu nổ băng làm chậm. Molotov và hỏa lực cực hiệu quả."
	},
]

func unlock_intel_log(log_id: String) -> bool:
	if log_id.is_empty() or log_id in unlocked_intel_logs:
		return false
	unlocked_intel_logs.append(log_id)
	save_game()
	return true

func get_district_short_name() -> String:
	if selected_district == "industrial_yard":
		return t("Sector 9 — Industrial Yard", "Khu 9 — Xưởng Công Nghiệp")
	if selected_district == "quarantine_lab":
		return t("Sector 12 — Cryo Lab", "Khu 12 — Phòng Thí Nghiệm")
	return t("Sector 7", "Khu 7")

func get_district_lz_label() -> String:
	if selected_district == "industrial_yard":
		return "SECTOR 9 LZ"
	if selected_district == "quarantine_lab":
		return "SECTOR 12 LZ"
	return "SECTOR 7 LZ"

func get_north_gate_short_label() -> String:
	if selected_district == "industrial_yard":
		return t("NORTH FREIGHT YARD", "BÃI HÀNG PHÍA BẮC")
	if selected_district == "quarantine_lab":
		return t("CRYO CONTAINMENT WING", "KHU CÁCH LY ĐÔNG LẠNH")
	return t("SECTOR 4 GATE", "CỔNG KHU 4")

func get_escalation_zone_name() -> String:
	if selected_district == "industrial_yard":
		return t("Sector 9 Freight Core", "Lõi Hàng Hóa Khu 9")
	if selected_district == "quarantine_lab":
		return t("Sector 12 Reactor Core", "Lõi Phản Ứng Khu 12")
	return t("Sector 4 Rail Yard", "Bãi Tàu Khu 4")

func get_final_boss_name() -> String:
	if selected_district == "industrial_yard":
		return t("Juggernaut", "Juggernaut")
	if selected_district == "quarantine_lab":
		return t("Cryo-Stalker", "Cryo-Stalker")
	return t("Bio-Titan", "Bio-Titan")

func record_dawn_choice(dilemma_id: String, take_risk: bool) -> void:
	match dilemma_id:
		"wounded_newcomer", "clinic_surgery", "storm_rations", "diner_brew", "cryo_vault":
			if take_risk:
				dawn_choices_compassion += 1
			else:
				dawn_choices_pragmatic += 1
		"burned_bus", "alarm_test", "police_armory", "generator_repair", "reactor_coolant", "freight_crane", "substation_surge", "armored_convoy", "signal_tower":
			if take_risk:
				dawn_choices_pragmatic += 1
			else:
				dawn_choices_compassion += 1
		_:
			if take_risk:
				dawn_choices_compassion += 1
			else:
				dawn_choices_pragmatic += 1
var is_daily_outbreak: bool = false
var run_seed: int = 0
var daily_seed_label: String = ""
var car_alarms_triggered: int = 0
var bullets_fired: int = 0
var best_kill_streak: int = 0
var run_cause_of_death: String = ""
var day_count: int = 1
var time_of_day: float = 8.0 # 06:00 - 19:00 Day, 19:00 - 06:00 Night
var fever_level: float = 0.0
var antibiotics_count: int = 0
var equipped_bim: String = "molotov"
var bim_charges: int = 2
var bim_max_charges: int = 2
var active_perks: Array[String] = []
var active_mutators: Array[String] = []
var active_bounty: Dictionary = {}
var run_bounties_completed: int = 0
var active_night_condition: String = "clear_storm"
var _endless_milestones_awarded: Array[int] = []

const NIGHT_CONDITIONS: Dictionary = {
	"clear_storm": {"id": "clear_storm", "name_en": "STORM FRONT", "name_vi": "BÃO ĐÊM", "desc_en": "Standard night storm.", "desc_vi": "Cơn bão đêm tiêu chuẩn.", "color": "#38BDF8"},
	"blood_moon": {"id": "blood_moon", "name_en": "BLOOD MOON", "name_vi": "TRĂNG MÁU", "desc_en": "+15% zombie SPD • +15% Crit & +25% Scrap.", "desc_vi": "+15% tốc zombie • +15% Chí mạng & +25% Phế.", "color": "#EF4444"},
	"acid_rain": {"id": "acid_rain", "name_en": "ACID RAIN", "name_vi": "MƯA AXIT", "desc_en": "+15% burn & corrosive damage.", "desc_vi": "+15% sát thương lửa & ăn mòn.", "color": "#84CC16"},
	"dense_fog": {"id": "dense_fog", "name_en": "CRYO FOG", "name_vi": "SƯƠNG MÙ ĐẶC", "desc_en": "-20% zombie vision • +15% Stealth Crit.", "desc_vi": "-20% tầm nhìn zombie • +15% Chí mạng ẩn.", "color": "#94A3B8"},
	"emp_storm": {"id": "emp_storm", "name_en": "ION STORM", "name_vi": "BÃO ION", "desc_en": "+35% EMP slow • +20% arc/mine DMG • +15% reload.", "desc_vi": "+35% làm chậm EMP • +20% ST sét/mìn • +15% nạp đạn.", "color": "#A855F7"},
	"ash_squall": {"id": "ash_squall", "name_en": "ASH SQUALL", "name_vi": "BÃO TRO TÀN", "desc_en": "-25% noise radius • +20% melee DMG • +20% fire/blast DMG.", "desc_vi": "-25% bán kính tiếng động • +20% ST cận chiến • +20% ST lửa/nổ.", "color": "#F97316"}
}

const WAVE_BOUNTIES: Array[Dictionary] = [
	{"id": "slayer_10", "event": "kill", "target": 10, "reward_run": 30, "reward_meta": 10, "title_en": "Eliminate 10 infected", "title_vi": "Hạ 10 xác sống"},
	{"id": "streak_6", "event": "streak", "target": 6, "reward_run": 35, "reward_meta": 10, "title_en": "Hit a 6x kill streak", "title_vi": "Đạt chuỗi hạ x6"},
	{"id": "fortify_2", "event": "barricade", "target": 2, "reward_run": 30, "reward_meta": 10, "title_en": "Build 2 barricades", "title_vi": "Dựng 2 hàng rào"},
	{"id": "vehicle_blast", "event": "car_explode", "target": 1, "reward_run": 40, "reward_meta": 15, "title_en": "Detonate 1 vehicle", "title_vi": "Cho nổ 1 xe hơi"},
	{"id": "shatter_combo", "event": "thermal_shock", "target": 1, "reward_run": 40, "reward_meta": 15, "title_en": "Trigger 1 Cryo Shatter", "title_vi": "Kích hoạt 1 Vỡ Băng"},
	{"id": "elite_hunter", "event": "elite_kill", "target": 2, "reward_run": 45, "reward_meta": 15, "title_en": "Slay 2 Elite infected", "title_vi": "Hạ 2 quái Tinh Anh"},
	{"id": "trap_specialist", "event": "trap_trigger", "target": 2, "reward_run": 40, "reward_meta": 15, "title_en": "Detonate 2 Arc Mines", "title_vi": "Kích nổ 2 Mìn Xung Điện"},
	{"id": "scrap_smith", "event": "reforge", "target": 1, "reward_run": 35, "reward_meta": 15, "title_en": "Forge or Reforge 1 weapon", "title_vi": "Rèn hoặc Đổi mod 1 vũ khí"},
	{"id": "airdrop_raider", "event": "airdrop", "target": 1, "reward_run": 40, "reward_meta": 15, "title_en": "Crack 1 Supply Airdrop", "title_vi": "Mở 1 Thùng Tiếp Tế"},
	{"id": "acid_dissolve", "event": "corrosive_kill", "target": 4, "reward_run": 40, "reward_meta": 15, "title_en": "Slay 4 Corroded infected", "title_vi": "Hạ 4 xác sống bị Ăn Mòn"},
	{"id": "stomp_executioner", "event": "stomp_kill", "target": 3, "reward_run": 40, "reward_meta": 15, "title_en": "Stomp 3 downed infected", "title_vi": "Giẫm hạ 3 xác sống ngã"},
	{"id": "silent_hunter", "event": "stealth_kill", "target": 5, "reward_run": 40, "reward_meta": 15, "title_en": "Eliminate 5 infected from stealth", "title_vi": "Hạ 5 xác sống từ trạng thái ẩn nấp"},
	{"id": "melee_reaper", "event": "melee_kill", "target": 6, "reward_run": 40, "reward_meta": 15, "title_en": "Slay 6 infected with melee", "title_vi": "Hạ 6 xác sống bằng cận chiến"},
	{"id": "blast_specialist", "event": "blast_kill", "target": 5, "reward_run": 45, "reward_meta": 15, "title_en": "Slay 5 infected with throwables", "title_vi": "Hạ 5 xác sống bằng vật ném"}
]

const BIMS: Dictionary = {
	"molotov": {"id": "molotov", "name_en": "Molotov Cocktail", "name_vi": "Chai Xăng Molotov", "desc_en": "Ignites a lingering fire; moderate noise.", "desc_vi": "Tạo vùng cháy kéo dài; tiếng động vừa.", "damage": 38.0, "radius": 130.0, "noise_rating": 8, "price": 32},
	"nail_bomb": {"id": "nail_bomb", "name_en": "Nail Bomb", "name_vi": "Bom Đinh", "desc_en": "Loud shrapnel blast that wounds walkers.", "desc_vi": "Nổ mảnh đinh gây thương tích; tiếng nổ lớn.", "damage": 145.0, "radius": 165.0, "noise_rating": 28, "price": 40},
	"firecracker": {"id": "firecracker", "name_en": "Firecracker Decoy", "name_vi": "Pháo Dụ Zombie", "desc_en": "Silent throw; attracts walkers for four seconds.", "desc_vi": "Ném im lặng; dụ zombie trong bốn giây.", "texture": "res://assets/textures/firecracker.png", "damage": 0.0, "radius": 165.0, "noise_rating": 0, "price": 25},
	"cryo_grenade": {"id": "cryo_grenade", "name_en": "Cryo Canister", "name_vi": "Bình Đạn Băng", "desc_en": "Freezes walkers (-45% SPD, 3.5s); shatters burning infected for +45 bonus DMG.", "desc_vi": "Đóng băng zombie (-45% tốc, 3.5s); vỡ băng +45 ST lên mục tiêu đang cháy.", "damage": 55.0, "radius": 155.0, "noise_rating": 12, "price": 38},
	"emp_mine": {"id": "emp_mine", "name_en": "Proximity Arc Mine", "name_vi": "Mìn Xung Điện", "desc_en": "Arms on landing; triggers at 64px for 95 EMP DMG, knockdown & 3.5s slow.", "desc_vi": "Tự kích hoạt khi chạm đất; nổ ở 64px gây 95 ST EMP, đánh ngã & làm chậm 3.5s.", "damage": 95.0, "radius": 150.0, "noise_rating": 18, "price": 42}
}

# Fixed tactical loadout: melee at index 0 and firearm at index 1.
var equipped_weapons: Array[Dictionary] = []
var run_bonuses: Dictionary = {
	"damage_mult": 1.0,
	"firearm_damage_mult": 1.0,
	"fire_damage_mult": 1.0,
	"reload_mult": 1.0,
	"melee_mult": 1.0,
	"throwable_mult": 1.0,
	"scrap_mult": 1.0,
	"ammo_scavenge_mult": 1.0,
	"max_stamina_bonus": 0.0,
	"search_speed_mult": 1.0,
	"bleed_resist": 0.0,
	"fever_resist": 0.0,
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
		"sprite_id": "survivor",
		"role_en": "Ballistic Vanguard",
		"role_vi": "Đặc Nhiệm SWAT",
		"desc_en": "+25 HP • +1 Armor • +15% Gun • Heavy Bash Shove",
		"desc_vi": "+25 Máu • +1 Giáp • +15% Súng • Húc Đẩy Mạnh",
		"texture": "res://assets/textures/hero_survivor.png",
		"starter_melee": "baton", "starter_weapon": "shotgun", "starting_ammo": 6, "starting_reserve": 12,
		"hp_bonus": 25.0, "armor": 1, "damage_mult": 1.0, "firearm_damage_mult": 1.15,
		"speed_mult": 1.0, "max_stamina_bonus": 0.0, "search_speed_mult": 1.0,
		"melee_mult": 1.0, "fire_damage_mult": 1.0, "starting_bandages": 0, "heal_mult": 1.0, "bleed_resist": 0.0
	},
	"scout": {
		"id": "scout",
		"name": "Ghost (Recon)",
		"sprite_id": "ranger",
		"role_en": "High-Speed Flanker",
		"role_vi": "Trinh Sát Cơ Động",
		"desc_en": "+20% Speed • +25 Stamina • Quiet Sprint (No Alarms)",
		"desc_vi": "+20% Tốc Độ • +25 Thể Lực • Chạy Êm (Không Hú Còi)",
		"texture": "res://assets/textures/hero_ranger.png",
		"starter_melee": "knife", "starter_weapon": "pistol", "starting_ammo": 12, "starting_reserve": 18,
		"hp_bonus": 0.0, "armor": 0, "damage_mult": 1.0, "firearm_damage_mult": 1.0,
		"speed_mult": 1.2, "max_stamina_bonus": 25.0, "search_speed_mult": 1.2,
		"melee_mult": 1.0, "fire_damage_mult": 1.0, "starting_bandages": 0, "heal_mult": 1.0, "bleed_resist": 0.0
	},
	"pyro": {
		"id": "pyro",
		"name": "Blaze (Heavy)",
		"sprite_id": "pyro",
		"role_en": "Demolition & Burn",
		"role_vi": "Chuyên Gia Hỏa Lực",
		"desc_en": "+20% Melee • +1 Molotov • Wildfire Burn Spread",
		"desc_vi": "+20% Cận Chiến • +1 Molotov • Lửa Lan Khi Hạ Địch",
		"texture": "res://assets/textures/hero_pyro.png",
		"starter_melee": "fire_axe", "starter_weapon": "sawed_off", "starting_ammo": 2, "starting_reserve": 12,
		"hp_bonus": 0.0, "armor": 0, "damage_mult": 1.0, "firearm_damage_mult": 1.0,
		"speed_mult": 1.0, "max_stamina_bonus": 0.0, "search_speed_mult": 1.0,
		"melee_mult": 1.2, "fire_damage_mult": 1.15, "starting_bandages": 0, "heal_mult": 1.0, "bleed_resist": 0.0,
		"starting_bim_charges": 1
	},
	"medic": {
		"id": "medic",
		"name": "Dr. Hayes (Medic)",
		"sprite_id": "knight",
		"role_en": "Combat Bio-Medic",
		"role_vi": "Bác Sĩ Quân Y",
		"desc_en": "+2 Bandages • +30% Heal • Escort Aura & Anti-Fever",
		"desc_vi": "+2 Băng Gạc • +30% Hồi • Hào Quang Hộ Tống & Hạ Sốt",
		"texture": "res://assets/textures/hero_knight.png",
		"starter_melee": "machete", "starter_weapon": "pistol", "starting_ammo": 10, "starting_reserve": 15,
		"hp_bonus": 0.0, "armor": 0, "damage_mult": 1.0, "firearm_damage_mult": 1.0,
		"speed_mult": 1.0, "max_stamina_bonus": 0.0, "search_speed_mult": 1.0,
		"melee_mult": 1.0, "fire_damage_mult": 1.0, "starting_bandages": 2, "heal_mult": 1.3, "bleed_resist": 0.6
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
		"damage": 24.0,
		"noise_rating": 3,
		"cooldown": 0.36,
		"mag_size": 12,
		"reload_time": 1.0,
		"range": 430.0,
		"pellets": 1,
		"spread_deg": 2.0,
		"speed": 640.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#FACC15"),
		"sfx": "gunshot",
		"crit_bonus": 0.15
	},
	"smg": {
		"id": "smg",
		"name_en": "Tactical SMG",
		"name_vi": "Tiểu Liên SMG",
		"desc_en": "Rapid-fire bullet hose for shredding runners.",
		"desc_vi": "Tốc độ xả đạn cực nhanh tiêu diệt zombie chạy.",
		"texture": "res://assets/textures/gun_smg.png",
		"price": 38,
		"damage": 14.0,
		"noise_rating": 6,
		"cooldown": 0.15,
		"mag_size": 30,
		"reload_time": 1.2,
		"range": 380.0,
		"pellets": 1,
		"spread_deg": 8.0,
		"speed": 680.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#38BDF8"),
		"sfx": "smg_shot"
	},
	"shotgun": {
		"id": "shotgun",
		"name_en": "Pump Shotgun",
		"name_vi": "Súng Shotgun Bơm",
		"desc_en": "5-pellet buckshot blast that knocks back hordes.",
		"desc_vi": "Bắn 5 viên đạn chùm đẩy lùi cả bầy zombie.",
		"texture": "res://assets/textures/gun_shotgun.png",
		"price": 45,
		"damage": 17.0,
		"noise_rating": 24,
		"cooldown": 0.78,
		"mag_size": 6,
		"reload_time": 1.35,
		"range": 310.0,
		"pellets": 5,
		"spread_deg": 28.0,
		"speed": 580.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#F97316"),
		"sfx": "shotgun"
	},
	"carbine": {
		"id": "carbine",
		"name_en": "Suppressed Carbine",
		"name_vi": "Carbine Giảm Thanh",
		"desc_en": "Suppressed tactical carbine with tight grouping, piercing rounds, and minimal noise.",
		"desc_vi": "Súng trường giảm thanh độ chính xác cao, đạn xuyên và cực ít tiếng ồn.",
		"texture": "res://assets/textures/tactical_gun.png",
		"price": 48,
		"damage": 28.0,
		"noise_rating": 3,
		"cooldown": 0.28,
		"mag_size": 16,
		"reload_time": 1.15,
		"range": 460.0,
		"pellets": 1,
		"spread_deg": 2.5,
		"speed": 740.0,
		"pierce": 2,
		"explosion_radius": 0.0,
		"bullet_color": Color("#38BDF8"),
		"sfx": "smg_shot",
		"crit_bonus": 0.12
	},
	"rifle": {
		"id": "rifle",
		"name_en": "Hunting Rifle",
		"name_vi": "Súng Trường Săn",
		"desc_en": "High-caliber piercing rounds with long range.",
		"desc_vi": "Đạn xuyên phá tầm xa sát thương ổn định.",
		"texture": "res://assets/textures/gun_rifle.png",
		"price": 50,
		"damage": 42.0,
		"noise_rating": 30,
		"cooldown": 0.52,
		"mag_size": 10,
		"reload_time": 1.45,
		"range": 500.0,
		"pellets": 1,
		"spread_deg": 3.0,
		"speed": 760.0,
		"pierce": 2,
		"explosion_radius": 0.0,
		"bullet_color": Color("#4ADE80"),
		"sfx": "rifle_shot",
		"crit_bonus": 0.12
	},
	"flamer": {
		"id": "flamer",
		"name_en": "Flamethrower",
		"name_vi": "Súng Phun Lửa",
		"desc_en": "Short-range napalm stream piercing all targets.",
		"desc_vi": "Luồng lửa napalm tầm gần xuyên thấu mọi mục tiêu.",
		"texture": "res://assets/textures/gun_flamer.png",
		"price": 52,
		"damage": 14.0,
		"noise_rating": 20,
		"cooldown": 0.20,
		"mag_size": 20,
		"reload_time": 1.5,
		"range": 240.0,
		"pellets": 2,
		"spread_deg": 18.0,
		"speed": 390.0,
		"pierce": 4,
		"explosion_radius": 0.0,
		"bullet_color": Color("#FB923C"),
		"sfx": "flamer_burst"
	},
	"rpg": {
		"id": "rpg",
		"name_en": "Rocket Launcher",
		"name_vi": "Súng Phóng Lựu RPG",
		"desc_en": "Fires explosive warheads dealing massive AoE blast.",
		"desc_vi": "Bắn tên lửa nổ diện rộng càn quét đàn zombie.",
		"texture": "res://assets/textures/gun_rpg.png",
		"price": 65,
		"damage": 135.0,
		"noise_rating": 35,
		"cooldown": 1.45,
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
	"sawed_off": {
		"id": "sawed_off",
		"name_en": "Sawed-Off Shotgun",
		"name_vi": "Shotgun Cưa Ngắn",
		"desc_en": "Close-range buckshot with heavy recoil.",
		"desc_vi": "Đạn chùm tầm gần, độ giật mạnh.",
		"texture": "res://assets/textures/gun_sawed_off.png",
		"price": 38,
		"damage": 13.0,
		"noise_rating": 26,
		"cooldown": 0.55,
		"mag_size": 2,
		"reload_time": 1.25,
		"range": 220.0,
		"pellets": 6,
		"spread_deg": 34.0,
		"speed": 560.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#F97316"),
		"sfx": "shotgun"
	},
	"flare_gun": {
		"id": "flare_gun",
		"name_en": "Emergency Flare Gun",
		"name_vi": "Súng Pháo Sáng Khẩn Cấp",
		"desc_en": "Blazing flare lights up the fog, burns infected, and draws nearby walkers.",
		"desc_vi": "Pháo sáng xé tan sương mù, thiêu zombie và thu hút bầy đàn xung quanh.",
		"texture": "res://assets/textures/gun_flare.png",
		"price": 75,
		"airdrop_only": true,
		"is_flare": true,
		"damage": 66.0,
		"noise_rating": 12,
		"cooldown": 0.85,
		"mag_size": 3,
		"reload_time": 1.45,
		"range": 520.0,
		"pellets": 1,
		"spread_deg": 0.0,
		"speed": 310.0,
		"pierce": 1,
		"explosion_radius": 95.0,
		"bullet_color": Color("#FB7185"),
		"sfx": "shotgun"
	},
	"sawblade": {
		"id": "sawblade",
		"name_en": "Ricochet Sawblade Launcher",
		"name_vi": "Súng Phóng Lưỡi Cưa Dội Tường",
		"desc_en": "Low-noise piercing sawblade that bounces up to 3 times off walls.",
		"desc_vi": "Lưỡi cưa xuyên phá ít tiếng động, dội tường tối đa 3 lần.",
		"texture": "res://assets/textures/gun_sawblade.png",
		"price": 80,
		"airdrop_only": true,
		"is_sawblade": true,
		"ricochet_bounces": 3,
		"damage": 56.0,
		"noise_rating": 2,
		"cooldown": 0.62,
		"mag_size": 4,
		"reload_time": 1.35,
		"range": 680.0,
		"pellets": 1,
		"spread_deg": 0.0,
		"speed": 520.0,
		"pierce": 4,
		"explosion_radius": 0.0,
		"bullet_color": Color("#38BDF8"),
		"sfx": "reload"
	},
	"baton": {
		"id": "baton",
		"name_en": "Tactical Baton",
		"name_vi": "Gậy Chiến Thuật",
		"desc_en": "Durable silent blunt weapon.",
		"desc_vi": "Vũ khí cùn bền, gần như im lặng.",
		"texture": "res://assets/textures/melee_baton.png",
		"price": 30,
		"mode": "melee",
		"damage": 20.0,
		"noise_rating": 0,
		"cooldown": 0.52,
		"mag_size": 999,
		"reload_time": 0.1,
		"range": 72.0,
		"melee_arc": 75.0,
		"speed": 0.0,
		"pellets": 1,
		"spread_deg": 0.0,
		"pierce": 1,
		"explosion_radius": 0.0,
		"bullet_color": Color("#94A3B8"),
		"sfx": "hit"
	},
	"knife": {
		"id": "knife", "name_en": "Combat Knife", "name_vi": "Dao Chiến Đấu",
		"desc_en": "Fast, silent close-range stab.", "desc_vi": "Đâm cận chiến nhanh và im lặng.",
		"texture": "res://assets/textures/melee_knife.png", "price": 28, "mode": "melee",
		"damage": 16.0, "noise_rating": 0, "cooldown": 0.38, "mag_size": 999, "reload_time": 0.1,
		"range": 62.0, "melee_arc": 45.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#E2E8F0"), "sfx": "hit"
	},
	"machete": {
		"id": "machete", "name_en": "Machete", "name_vi": "Mã Tấu",
		"desc_en": "Silent 120-degree cleave with knockback.", "desc_vi": "Chém im lặng 120 độ, đẩy lùi zombie.",
		"texture": "res://assets/textures/combat_machete.png", "price": 42, "mode": "melee",
		"damage": 34.0, "noise_rating": 0, "cooldown": 0.72, "mag_size": 999, "reload_time": 0.1,
		"range": 84.0, "melee_arc": 120.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#CBD5E1"), "sfx": "hit"
	},
	"fire_axe": {
		"id": "fire_axe", "name_en": "Fire Axe", "name_vi": "Rìu Cứu Hỏa",
		"desc_en": "Heavy silent cleave with a powerful stagger.", "desc_vi": "Chém nặng im lặng, làm choáng mạnh.",
		"texture": "res://assets/textures/axe.png", "price": 54, "mode": "melee",
		"damage": 56.0, "noise_rating": 0, "cooldown": 1.08, "mag_size": 999, "reload_time": 0.1,
		"range": 92.0, "melee_arc": 105.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#F59E0B"), "sfx": "hit"
	},
	"stun_baton": {
		"id": "stun_baton", "name_en": "Arc Baton", "name_vi": "Gậy Xung Điện",
		"desc_en": "Electrified tactical baton that applies 1.4s EMP slow on hit.", "desc_vi": "Gậy chiến thuật xung điện làm chậm EMP 1.4s khi đánh trúng.",
		"texture": "res://assets/textures/melee_baton.png", "price": 46, "mode": "melee",
		"damage": 26.0, "noise_rating": 1, "cooldown": 0.48, "mag_size": 999, "reload_time": 0.1,
		"range": 76.0, "melee_arc": 85.0, "speed": 0.0, "pellets": 1, "spread_deg": 0.0,
		"pierce": 1, "explosion_radius": 0.0, "bullet_color": Color("#38BDF8"), "sfx": "hit"
	},
	"crossbow": {
		"id": "crossbow", "name_en": "Hunting Crossbow", "name_vi": "Nỏ Săn",
		"desc_en": "Silent piercing bolt with high critical damage.", "desc_vi": "Nỏ im lặng, xuyên phá và chí mạng cao.",
		"texture": "res://assets/textures/gun_crossbow.png", "price": 54, "mode": "ranged",
		"damage": 78.0, "noise_rating": 0, "cooldown": 0.55, "mag_size": 2, "reload_time": 1.20,
		"range": 520.0, "pellets": 1, "spread_deg": 0.5, "speed": 900.0, "pierce": 4,
		"explosion_radius": 0.0, "bullet_color": Color("#E2E8F0"), "sfx": "crossbow_shot", "crit_bonus": 0.35
	}
}

const SHOP_ITEMS: Array[Dictionary] = [
	{"id": "ration", "name_en": "Combat Rations", "name_vi": "Lương Khô Quân Nhu", "desc_en": "+20 Max HP & Heal 45 HP", "desc_vi": "+20 Máu Tối Đa & Hồi 45 Máu", "price": 32, "stat": "hp", "val": 20.0},
	{"id": "hollow_pt", "name_en": "Hollow-Point Ammo", "name_vi": "Đạn Đầu Rỗng", "desc_en": "+18% Gun Damage", "desc_vi": "+18% Sát Thương Súng", "price": 38, "stat": "damage", "val": 0.18},
	{"id": "trigger", "name_en": "Hair Trigger", "name_vi": "Cò Súng Nhạy", "desc_en": "+18% Attack Speed", "desc_vi": "+18% Tốc Độ Bắn", "price": 38, "stat": "fire_rate", "val": 0.18},
	{"id": "kevlar", "name_en": "Kevlar Vest", "name_vi": "Áo Giáp Kevlar", "desc_en": "+3 Armor, -5% Move Speed", "desc_vi": "+3 Giáp, -5% Tốc Chạy", "price": 36, "stat": "armor", "val": 3.0},
	{"id": "boots", "name_en": "Recon Boots", "name_vi": "Giày Trinh Sát", "desc_en": "+15% Move Speed", "desc_vi": "+15% Tốc Độ Chạy", "price": 30, "stat": "speed", "val": 0.15},
	{"id": "laser_sight", "name_en": "Red Dot Sight", "name_vi": "Kính Ngắm Laser", "desc_en": "+12% Crit Chance", "desc_vi": "+12% Tỷ Lệ Chí Mạng", "price": 34, "stat": "crit", "val": 0.12},
	{"id": "leech_stim", "name_en": "Bio-Leech Stim", "name_vi": "Huyết Thanh Hút Máu", "desc_en": "+5% Lifesteal on Hit", "desc_vi": "+5% Hút Máu Khi Bắn", "price": 44, "stat": "lifesteal", "val": 0.05},
	{"id": "magnet_coil", "name_en": "Loot Magnet", "name_vi": "Nam Châm Thu Gom", "desc_en": "+45% Pickup Radius", "desc_vi": "+45% Bán Kính Hút Đồ", "price": 26, "stat": "magnet", "val": 0.45},
	{"id": "field_medkit", "name_en": "Field Medkit", "name_vi": "Túi Cứu Thương Dã Chiến", "desc_en": "+25% Healing", "desc_vi": "+25% Hiệu Quả Hồi Máu", "price": 35, "stat": "healing", "val": 0.25},
	{"id": "adrenaline_shot", "name_en": "Stamina Injector", "name_vi": "Ống Tiêm Thể Lực", "desc_en": "+25 Max Stamina & +10% Move Speed", "desc_vi": "+25 Thể Lực Tối Đa & +10% Tốc Chạy", "price": 32, "stat": "stamina", "val": 25.0},
	{"id": "armor_plate", "name_en": "Composite Plate", "name_vi": "Tấm Giáp Tổng Hợp", "desc_en": "+2 Armor & +15% Bleed Resist", "desc_vi": "+2 Giáp & +15% Kháng Chảy Máu", "price": 36, "stat": "composite_armor", "val": 2.0},
	{"id": "hazmat_filter", "name_en": "Hazmat Filter", "name_vi": "Mặt Nạ Lọc Độc", "desc_en": "-25% Fever Gain & +15% Bleed Resist", "desc_vi": "-25% Tốc Độ Sốt & +15% Kháng Chảy Máu", "price": 34, "stat": "hazmat_filter", "val": 0.25},
	{"id": "tactical_rig", "name_en": "Tactical Webbing", "name_vi": "Đai Chiến Thuật", "desc_en": "+18% Melee DMG & +15% Reload Speed", "desc_vi": "+18% ST Cận Chiến & +15% Tốc Nạp Đạn", "price": 36, "stat": "tactical_rig", "val": 0.18},
	{"id": "kinetic_boots", "name_en": "Kinetic Stabilizers", "name_vi": "Giày Ổn Định Xung Lực", "desc_en": "+12% Move Speed & -15% Noise Emission", "desc_vi": "+12% Tốc Chạy & -15% Tiếng Động", "price": 34, "stat": "kinetic_boots", "val": 0.12}
]

const SYNERGY_PERKS: Array[Dictionary] = [
	{"id": "shockwave_stomp", "name_en": "Seismic Boot", "name_vi": "Ủng Địa Chấn", "desc_en": "Stomping a downed zombie unleashes a 115px shockwave knocking down up to 3 zombies + 22 DMG.", "desc_vi": "Giẫm zombie tạo sóng xung kích 115px đánh ngã tối đa 3 zombie + 22 ST.", "price": 48, "tag": "STOMP", "icon_hint": "boot"},
	{"id": "incendiary_rounds", "name_en": "Dragon's Breath", "name_vi": "Đạn Hơi Rồng", "desc_en": "Firearms ignite zombies (6 DPS for 3s) and deal 2x damage to vehicles & barrels.", "desc_vi": "Súng gây cháy (6 ST/s trong 3s) và gấp đôi sát thương lên xe & thùng nổ.", "price": 52, "tag": "FIRE", "icon_hint": "gun"},
	{"id": "corpse_detonation", "name_en": "Volatile Blood", "name_vi": "Máu Dễ Nổ", "desc_en": "Bleeding or burning zombies explode on death (95px, 32 DMG scaling with DMG), chaining ignite/bleed.", "desc_vi": "Zombie đang chảy máu hoặc cháy phát nổ khi chết (95px, 32 ST tăng theo ST), lan hiệu ứng.", "price": 54, "tag": "CHAIN", "icon_hint": "vial"},
	{"id": "arc_alarm", "name_en": "Tesla Alarm", "name_vi": "Còi Điện Tesla", "desc_en": "Active car alarms zap lured zombies with electric arcs (155px, 26 DMG + stun) every 1.2s.", "desc_vi": "Còi xe đang hú phóng tia sét (155px, 26 ST + choáng) mỗi 1.2s vào zombie.", "price": 46, "tag": "TRAP", "icon_hint": "bomb"},
	{"id": "shatter_shrapnel", "name_en": "Razor Glass", "name_vi": "Mảnh Kính Sắc", "desc_en": "Broken windows/barricades blast shrapnel (115px, 45 DMG + bleed) with 50% chance to salvage +1 plank.", "desc_vi": "Vỡ kính hoặc sập ván bắn mảnh vỡ (115px, 45 ST + chảy máu), 50% thu hồi +1 ván gỗ.", "price": 44, "tag": "DEFENSE", "icon_hint": "shield"},
	{"id": "adrenaline_reload", "name_en": "Combat Surge", "name_vi": "Xung Kích Chiến Đấu", "desc_en": "Stomp or melee kills refill 50% mag from reserve (25% if empty) and +25% speed for 2.5s.", "desc_vi": "Hạ bằng giẫm hoặc cận chiến nạp 50% băng từ kho (25% nếu cạn) và +25% tốc chạy trong 2.5s.", "price": 50, "tag": "TEMPO", "icon_hint": "food"},
	{"id": "ricochet_slugs", "name_en": "Ricochet Rounds", "name_vi": "Đạn Nảy Tường", "desc_en": "All firearm bullets gain +1 wall bounce.", "desc_vi": "Mọi viên đạn súng đều được +1 lần nảy tường.", "price": 48, "tag": "BALLISTIC", "icon_hint": "gun"},
	{"id": "barricade_thorns", "name_en": "Spiked Planks", "name_vi": "Ván Chông Gai", "desc_en": "Zombies hitting doors or barricades take 36 armor-piercing splinter DMG and 8 DPS bleed.", "desc_vi": "Zombie đập cửa hoặc ván chắn nhận 36 ST xuyên giáp và chảy máu 8 ST/s.", "price": 45, "tag": "DEFENSE", "icon_hint": "shield"},
	{"id": "fever_mutation", "name_en": "Mutant Strain", "name_vi": "Biến Chủng Sốt", "desc_en": "Every 10% Fever grants +5% DMG & +2.5% Speed; >=50% melee knocks prone; >=75% takes +15% DMG.", "desc_vi": "Mỗi 10% Sốt tăng +5% ST & +2.5% Tốc độ; >=50% cận chiến đánh ngã; >=75% nhận +15% ST.", "price": 56, "tag": "FEVER", "icon_hint": "vial"},
	{"id": "overclocked_gen", "name_en": "EMP Overdrive", "name_vi": "Quá Tải EMP", "desc_en": "Running Safehouse generator expands light +40% and pulses a 240px -45% slow ring every 2s.", "desc_vi": "Máy phát mở rộng đèn +40% và phát xung làm chậm 240px (-45% tốc) mỗi 2s.", "price": 46, "tag": "BASE", "icon_hint": "magnet"},
	{"id": "executioner_boot", "name_en": "Vampiric Stomp", "name_vi": "Ủng Hút Huyết", "desc_en": "Stomp kills heal +6 HP, restore +16 stamina, and cut panic by 50% (1.5s CD).", "desc_vi": "Giẫm hạ zombie hồi +6 Máu, +16 Thể lực và giảm 50% Hoảng loạn (hồi 1.5s).", "price": 50, "tag": "STOMP", "icon_hint": "vial"},
	{"id": "chain_barrel", "name_en": "Napalm Fallout", "name_vi": "Bụi Lửa Napalm", "desc_en": "Explosive barrels and vehicles spawn 3 lingering fire pools (4.5s burn) on detonation.", "desc_vi": "Thùng nổ và xe nổ tạo 3 vũng lửa (cháy 4.5s) khi phát nổ.", "price": 48, "tag": "FIRE", "icon_hint": "bomb"},
	{"id": "cryo_shatter", "name_en": "Cryo Resonance", "name_vi": "Cộng Hưởng Băng", "desc_en": "Slowed zombies take 1.25x DMG and burst on death (90px frost ring slowing nearby zombies 2s).", "desc_vi": "Zombie bị làm chậm nhận 1.25x ST và bùng băng khi chết (vòng 90px làm chậm 2s).", "price": 50, "tag": "CRYO", "icon_hint": "vial"},
	{"id": "scavenger_surge", "name_en": "Tactical Salvage", "name_vi": "Thu Gom Chiến Thuật", "desc_en": "Breaking crates or searching containers grants +15% Move Speed for 3s & 25% chance for +1 material.", "desc_vi": "Phá thùng hoặc lục đồ tăng +15% Tốc Chạy trong 3s và 25% nhận +1 nguyên liệu chế tạo.", "price": 44, "tag": "LOOT", "icon_hint": "food"},
	{"id": "emergency_shield", "name_en": "Trauma Plate", "name_vi": "Giáp Khẩn Cấp", "desc_en": "Once per wave at <=35% HP: 1.4s invulnerability & 110px shockwave knockdown (18 DMG).", "desc_vi": "Mỗi đợt 1 lần khi <=35% Máu: bất tử 1.4s và sóng xung kích 110px đánh ngã (18 ST).", "price": 50, "tag": "DEFENSE", "icon_hint": "shield"},
	{"id": "quick_hands", "name_en": "Tactical Magwell", "name_vi": "Hộp Tiếp Đạn Nhanh", "desc_en": "+25% reload speed; finishing a reload restores +12 stamina & +15% move speed for 1.5s.", "desc_vi": "+25% tốc độ nạp đạn; nạp xong hồi +12 thể lực và +15% tốc chạy trong 1.5s.", "price": 46, "tag": "TEMPO", "icon_hint": "gun"},
	{"id": "arc_overcharge", "name_en": "Overclocked Mines", "name_vi": "Mìn Quá Tải", "desc_en": "+25% Arc Mine & Nail Bomb radius; Arc Mines chain 2 arcs (35 DMG + slow) & 25% charge refund.", "desc_vi": "+25% bán kính Mìn Điện & Bom Đinh; Mìn Điện phóng thêm 2 tia sét (35 ST + chậm) & 25% hoàn lượt.", "price": 48, "tag": "TRAP", "icon_hint": "bomb"},
	{"id": "field_triage", "name_en": "Combat Triage", "name_vi": "Sơ Cứu Chiến Trường", "desc_en": "Bandages & antibiotics grant +20% SPD & -30% DMG taken for 4s; +1 Bandage each wave.", "desc_vi": "Dùng băng hoặc kháng sinh tăng +20% Tốc & -30% ST nhận trong 4s; +1 Băng mỗi đợt.", "price": 46, "tag": "SURVIVAL", "icon_hint": "medkit"},
	{"id": "acid_flask", "name_en": "Caustic Payload", "name_vi": "Đầu Đạn Axit", "desc_en": "Throwables & explosive barrels corrode zombies (4s, 7 DPS, strips armor & +20% DMG taken).", "desc_vi": "Vật ném & thùng nổ ăn mòn zombie (4s, 7 ST/s, phá giáp & +20% ST nhận).", "price": 48, "tag": "ACID", "icon_hint": "vial"},
	{"id": "airdrop_beacon", "name_en": "Vanguard Beacon", "name_vi": "Đèn Hiệu Tiếp Tế", "desc_en": "Airdrops crack 2x faster (0.6s), grant +20 Scrap & +1 material, and knock down zombies (180px).", "desc_vi": "Thùng tiếp tế mở nhanh x2 (0.6s), tặng +20 Phế & +1 nguyên liệu, đánh ngã zombie (180px).", "price": 46, "tag": "LOOT", "icon_hint": "magnet"},
	{"id": "kinetic_shove", "name_en": "Breach Ram", "name_vi": "Húc Phá Vây", "desc_en": "Shove reaches +28px, deals 28 armor-piercing DMG (+14 SWAT), knocks prone & restores +10 stamina on 2+ hits.", "desc_vi": "Đẩy lùi xa +28px, gây 28 ST xuyên giáp (+14 SWAT), đánh ngã & hồi +10 thể lực khi trúng 2+.", "price": 46, "tag": "KINETIC", "icon_hint": "shield"},
	{"id": "bastion_pulse", "name_en": "Safehouse Bastion", "name_vi": "Pháo Đài An Toàn", "desc_en": "Inside a powered Safehouse: +1.5 HP/s & +15% Gun DMG; refueling the generator heals +18 HP.", "desc_vi": "Trong Nhà An Toàn có điện: +1.5 Máu/s & +15% ST súng; đổ xăng máy phát hồi +18 Máu.", "price": 48, "tag": "BASE", "icon_hint": "shield"},
	{"id": "momentum_rush", "name_en": "Overclocked Streak", "name_vi": "Xung Nhịp Hạ Gục", "desc_en": "Kill streak timer lasts 3.2s; hitting 5x/8x/12x+ streaks restores +15 stamina & refills 25% mag.", "desc_vi": "Chuỗi hạ kéo dài 3.2s; đạt chuỗi x5/x8/x12+ hồi +15 thể lực & nạp 25% băng đạn.", "price": 46, "tag": "TEMPO", "icon_hint": "gun"},
	{"id": "hotwire_rig", "name_en": "Rigged Ignition", "name_vi": "Kíp Nổ Xe", "desc_en": "Car trunks trigger 0% accidental alarms; vehicle blasts gain +45px radius, 1.25x DMG & drop +2 materials.", "desc_vi": "Cốp xe 0% hú còi nhầm; nổ xe tăng +45px bán kính, 1.25x ST & rơi +2 nguyên liệu.", "price": 48, "tag": "TRAP", "icon_hint": "bomb"},
	{"id": "steel_bracing", "name_en": "Steel Bracing", "name_vi": "Thanh Giằng Thép", "desc_en": "Door & window barricades gain +50% Max HP and auto-repair +8 HP/s while you are inside.", "desc_vi": "Hàng rào cửa & cửa sổ +50% Máu tối đa và tự sửa +8 Máu/s khi bạn ở trong nhà.", "price": 46, "tag": "DEFENSE", "icon_hint": "shield"},
	{"id": "shrapnel_magnet", "name_en": "Scrap Scavenger", "name_vi": "Thu Hút Phế Liệu", "desc_en": "+35% pickup magnet radius; explosive kills drop +6 bonus Scrap.", "desc_vi": "+35% bán kính hút đồ; hạ mục tiêu bằng nổ tặng thêm +6 Phế Liệu.", "price": 44, "tag": "LOOT", "icon_hint": "magnet"},
	{"id": "reactive_plating", "name_en": "Reactive Plating", "name_vi": "Giáp Phản Xung", "desc_en": "Taking a hit blasts a 110px shockwave (24 armor-piercing DMG + knockdown, 3.5s CD) and +15% SPD for 1.8s.", "desc_vi": "Khi trúng đòn phát xung 110px (24 ST xuyên giáp + đánh ngã, hồi 3.5s) và +15% Tốc trong 1.8s.", "price": 48, "tag": "DEFENSE", "icon_hint": "shield"},
	{"id": "deadeye_focus", "name_en": "Deadeye Focus", "name_vi": "Xạ Thủ Tập Trung", "desc_en": "+12% Crit Chance, +20% bullet speed, and critical kills refund +1 round into your active magazine.", "desc_vi": "+12% Chí mạng, +20% tốc độ đạn, và hạ gục chí mạng hoàn +1 viên vào băng đạn đang dùng.", "price": 48, "tag": "BALLISTIC", "icon_hint": "gun"},
	{"id": "vault_surge", "name_en": "Parkour Breach", "name_vi": "Vượt Rào Xung Kích", "desc_en": "Vaulting a window grants +30% SPD (2s), 0.5s graze invuln (3s CD), and knocks down zombies within 80px.", "desc_vi": "Trèo cửa sổ tăng +30% Tốc (2s), 0.5s miễn thương (hồi 3s) và đánh ngã zombie trong 80px.", "price": 46, "tag": "PARKOUR", "icon_hint": "boot"},
	{"id": "ghost_ambush", "name_en": "Silent Takedown", "name_vi": "Hạ Sát Thầm Lặng", "desc_en": "Attacks while crouched or within 1.5s of stealth deal +35% DMG, +15% Crit, and emit 50% less noise.", "desc_vi": "Đòn đánh khi cúi hoặc trong 1.5s sau ẩn nấp gây +35% ST, +15% Chí mạng và giảm 50% tiếng ồn.", "price": 48, "tag": "STEALTH", "icon_hint": "gun"},
	{"id": "headhunter_protocol", "name_en": "Apex Hunter", "name_vi": "Thợ Săn Đầu Đàn", "desc_en": "+25% DMG vs Elites & Bosses; slaying one heals +20 HP, +25 stamina & refills 50% active mag.", "desc_vi": "+25% ST lên Tinh Anh & Trùm; hạ gục hồi +20 Máu, +25 thể lực & nạp 50% băng đạn.", "price": 52, "tag": "APEX", "icon_hint": "gun"},
	{"id": "overwatch_brace", "name_en": "Overwatch Brace", "name_vi": "Thế Đứng Bắn Tỉa", "desc_en": "Holding still for 0.55s cuts firearm spread by 40% and boosts fire rate by +20%.", "desc_vi": "Đứng vững 0.55s giảm 40% độ tản đạn súng và tăng +20% tốc độ bắn.", "price": 46, "tag": "BALLISTIC", "icon_hint": "gun"},
	{"id": "ordnance_expert", "name_en": "Demolitionist", "name_vi": "Chuyên Gia Khí Tài", "desc_en": "+1 max throwable charge, +25% throwable DMG, and Workbench gadget crafts grant +1 bonus charge.", "desc_vi": "+1 lượt vật ném tối đa, +25% ST vật ném và chế tạo vật ném ở Bàn Chế Tạo tặng +1 lượt.", "price": 48, "tag": "TRAP", "icon_hint": "bomb"},
	{"id": "blade_tempo", "name_en": "Blade Tempo", "name_vi": "Nhịp Đao Cận Chiến", "desc_en": "Consecutive melee hits (3.5s) stack up to 3x: +15% DMG & +8% swing speed per stack; every 3rd hit refunds +12 stamina.", "desc_vi": "Đòn cận chiến liên tiếp (3.5s) cộng dồn 3 tầng: +15% ST & +8% tốc đánh/tầng; mỗi đòn thứ 3 hồi +12 thể lực.", "price": 46, "tag": "CQC", "icon_hint": "blade"},
	{"id": "concussive_doctrine", "name_en": "Shockwave Doctrine", "name_vi": "Học Thuyết Chấn Động", "desc_en": "+35% DMG vs knocked-down infected; Concussive weapons release a 90px shockwave (30% DMG) on hit.", "desc_vi": "+35% ST lên xác sống bị đánh ngã; vũ khí Chấn Động phát sóng xung kích 90px (30% ST) khi trúng đích.", "price": 48, "tag": "CQC", "icon_hint": "bomb"},
	{"id": "thermal_optics", "name_en": "Thermal Optics", "name_vi": "Kính Nhiệt Chiến Thuật", "desc_en": "+15% Crit & +15% Gun/Melee DMG during any active Night Storm condition; halves panic spread.", "desc_vi": "+15% Chí mạng & +15% ST Súng/Cận chiến trong mọi thời tiết đêm; giảm nửa độ tản đạn hoảng loạn.", "price": 50, "tag": "OPS", "icon_hint": "gun"},
	{"id": "breaker_strike", "name_en": "Armor Breaker", "name_vi": "Phá Giáp Cận Chiến", "desc_en": "Melee swings gain +2 pierce, +30% DMG vs armored/elite/boss targets, and +20% DMG vs EMP-slowed infected.", "desc_vi": "Đòn cận chiến +2 xuyên giáp, +30% ST lên quái giáp/tinh anh/trùm và +20% ST lên quái bị chậm EMP.", "price": 50, "tag": "CQC", "icon_hint": "blade"},
	{"id": "combat_stim", "name_en": "Combat Stimulant", "name_vi": "Huyết Thanh Chiến Đấu", "desc_en": "Using a Bandage also restores +35 Stamina, clears 40% Panic, and refills 35% of your active firearm magazine.", "desc_vi": "Dùng Băng Gạc hồi thêm +35 Thể lực, giảm 40% Hoảng loạn và nạp lại 35% băng đạn súng đang dùng.", "price": 46, "tag": "MEDIC", "icon_hint": "medkit"}
]

const RUN_MUTATORS: Array[Dictionary] = [
	{"id": "mutant_strain", "name_en": "Mutant Strain", "name_vi": "Biến Chủng Sốt", "desc_en": "Start with Mutant Strain + 45% Fever; antibiotics cure -50% (+25% Meta Scrap).", "desc_vi": "Khởi đầu Biến Chủng Sốt + 45% Sốt; kháng sinh chỉ giảm 50% (+25% Phế Trại).", "unlock_hint_en": "Unlock: 25 total kills", "unlock_hint_vi": "Mở: 25 zombie bị hạ", "scrap_bonus": 0.25},
	{"id": "volatile_streets", "name_en": "Volatile Streets", "name_vi": "Phố Dễ Nổ", "desc_en": "Start with Volatile Blood + extra explosive cars; take +20% damage (+30% Meta Scrap).", "desc_vi": "Khởi đầu Máu Dễ Nổ + thêm xe nổ; nhận +20% sát thương (+30% Phế Trại).", "unlock_hint_en": "Unlock: 10 containers or 1 boss", "unlock_hint_vi": "Mở: 10 thùng đồ hoặc 1 trùm", "scrap_bonus": 0.30},
	{"id": "horde_surge", "name_en": "Overdrive Horde", "name_vi": "Bầy Đàn Quá Tải", "desc_en": "+35% zombie spawn rate & +8 active cap; +15% stamina regen (+35% Meta Scrap).", "desc_vi": "+35% tốc độ ra zombie & +8 giới hạn bầy; +15% hồi thể lực (+35% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 3", "unlock_hint_vi": "Mở: Đạt Đợt 3", "scrap_bonus": 0.35},
	{"id": "cryo_blackout", "name_en": "Permafrost Blackout", "name_vi": "Đêm Mất Điện Băng Giá", "desc_en": "Longer guaranteed night blackouts & -10% blackout speed; +1 Molotov (+40% Meta Scrap).", "desc_vi": "Mất điện đêm kéo dài & -10% tốc chạy trong bóng tối; +1 Molotov (+40% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 5 or slay any Apex Boss", "unlock_hint_vi": "Mở: Đạt Đợt 5 hoặc hạ 1 Trùm Cuối", "scrap_bonus": 0.40},
	{"id": "elite_horde", "name_en": "Apex Strain", "name_vi": "Chủng Tinh Anh", "desc_en": "2x Elite zombie spawn rate; start with +1 Gun Parts & +1 Gunpowder (+40% Meta Scrap).", "desc_vi": "Gấp đôi tỷ lệ quái Tinh Anh; khởi đầu +1 Linh kiện & +1 Thuốc súng (+40% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 6 or slay any Apex Boss", "unlock_hint_vi": "Mở: Đạt Đợt 6 hoặc hạ 1 Trùm Cuối", "scrap_bonus": 0.40},
	{"id": "iron_man", "name_en": "Zero-Margin Protocol", "name_vi": "Giao Thức Khắc Nghiệt", "desc_en": "No Second Wind revive & -20% healing; start with Arc Mine & +35 Scrap (+45% Meta Scrap).", "desc_vi": "Không hồi sinh Second Wind & -20% hồi máu; khởi đầu Mìn Điện & +35 Phế (+45% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 8 or slay 3 Elites", "unlock_hint_vi": "Mở: Đạt Đợt 8 hoặc hạ 3 Tinh Anh", "scrap_bonus": 0.45},
	{"id": "caustic_front", "name_en": "Caustic Front", "name_vi": "Mặt Trận Axit", "desc_en": "Storms (Acid Rain / Ion Storm) lock from Wave 2+; start with Corrosive gun (+45% Meta Scrap).", "desc_vi": "Bão Axit / Ion cố định từ Đợt 2+; súng khởi đầu Ăn Mòn (+45% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 7 or crack 2 Airdrops", "unlock_hint_vi": "Mở: Đạt Đợt 7 hoặc mở 2 Thùng Tiếp Tế", "scrap_bonus": 0.45},
	{"id": "glass_cannon", "name_en": "Lethal Protocol", "name_vi": "Giao Thức Sát Thương", "desc_en": "Deal +35% all DMG & start with Crit Boost gun, but take +35% incoming DMG (+40% Meta Scrap).", "desc_vi": "Gây +35% mọi ST & súng khởi đầu Chí Mạng, nhưng nhận +35% ST (+40% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 6 or 10x kill streak", "unlock_hint_vi": "Mở: Đạt Đợt 6 hoặc chuỗi hạ x10", "scrap_bonus": 0.40},
	{"id": "blackout_protocol", "name_en": "Shadow Extraction", "name_vi": "Chiến Dịch Bóng Đêm", "desc_en": "Start with Silent Takedown & 2 Cryo Canisters, but loud actions emit +35% noise (+40% Meta Scrap).", "desc_vi": "Khởi đầu Hạ Sát Thầm Lặng & 2 Bình Băng, nhưng tiếng ồn tăng +35% (+40% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 6 or 10 stealth kills", "unlock_hint_vi": "Mở: Đạt Đợt 6 hoặc 10 hạ gục ẩn nấp", "scrap_bonus": 0.40},
	{"id": "iron_blade", "name_en": "Iron Blade Protocol", "name_vi": "Giao Thức Lưỡi Thép", "desc_en": "Start with Blade Tempo & Tier 2 Machete (+25% melee DMG), but starting reserve ammo is halved (+40% Meta Scrap).", "desc_vi": "Khởi đầu Nhịp Đao & Mã Tấu Cấp 2 (+25% ST cận chiến), nhưng đạn dự trữ khởi đầu giảm nửa (+40% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 5 or 15 melee kills", "unlock_hint_vi": "Mở: Đạt Đợt 5 hoặc 15 hạ gục cận chiến", "scrap_bonus": 0.40},
	{"id": "stormfront_protocol", "name_en": "Stormfront Protocol", "name_vi": "Giao Thức Bão Đêm", "desc_en": "Start with Thermal Optics & Wave 2+ rotates Ash Squall / Blood Moon, but zombies deal +15% DMG (+45% Meta Scrap).", "desc_vi": "Khởi đầu Kính Nhiệt & Đợt 2+ luân phiên Bão Tro Tàn / Trăng Máu, nhưng zombie đánh đau hơn +15% (+45% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 6 or survive 3 storms", "unlock_hint_vi": "Mở: Đạt Đợt 6 hoặc sống sót 3 cơn bão", "scrap_bonus": 0.45},
	{"id": "medic_protocol", "name_en": "Field Medic Protocol", "name_vi": "Giao Thức Quân Y", "desc_en": "Start with Combat Stimulant & +2 Bandages (+25% Healing), but -20 Max HP (+40% Meta Scrap).", "desc_vi": "Khởi đầu Huyết Thanh Chiến Đấu & +2 Băng gạc (+25% Hồi máu), nhưng -20 Máu tối đa (+40% Phế Trại).", "unlock_hint_en": "Unlock: Reach Wave 5 or use 10 bandages", "unlock_hint_vi": "Mở: Đạt Đợt 5 hoặc dùng 10 băng gạc", "scrap_bonus": 0.40}
]

const FIELD_MEDALS: Array[Dictionary] = [
	{"id": "first_blood", "title_en": "First Blood", "title_vi": "Chiến Công Đầu", "desc_en": "Eliminate 25 infected across all runs.", "desc_vi": "Hạ 25 xác sống qua các lượt chơi.", "reward": 15, "color": "#F59E0B"},
	{"id": "barricade_eng", "title_en": "Fortification Engineer", "title_vi": "Kỹ Sư Công Sự", "desc_en": "Construct 10 barricades across all runs.", "desc_vi": "Dựng 10 hàng rào phòng thủ.", "reward": 15, "color": "#D97706"},
	{"id": "squad_savior", "title_en": "Squad Savior", "title_vi": "Người Hùng Giải Cứu", "desc_en": "Rescue all 3 field specialists in a single run.", "desc_vi": "Cứu cả 3 chuyên gia trong cùng một lượt.", "reward": 30, "color": "#38BDF8"},
	{"id": "streak_breaker", "title_en": "Outbreak Breaker", "title_vi": "Kẻ Phá Vây", "desc_en": "Reach a 12x rapid kill streak.", "desc_vi": "Đạt chuỗi hạ nhanh x12.", "reward": 30, "color": "#EF4444"},
	{"id": "titan_slayer", "title_en": "Bio-Titan Slayer", "title_vi": "Diệt Bio-Titan", "desc_en": "Defeat the Sector 7 Apex Bio-Titan.", "desc_vi": "Hạ gục Apex Bio-Titan ở Khu 7.", "reward": 45, "color": "#4ADE80"},
	{"id": "juggernaut_breaker", "title_en": "Juggernaut Breaker", "title_vi": "Phá Giáp Juggernaut", "desc_en": "Defeat the Sector 9 Juggernaut.", "desc_vi": "Hạ gục Juggernaut ở Khu 9.", "reward": 55, "color": "#F97316"},
	{"id": "cryo_hunter", "title_en": "Cryo-Stalker Hunter", "title_vi": "Thợ Săn Cryo-Stalker", "desc_en": "Defeat the Sector 12 Cryo-Stalker.", "desc_vi": "Hạ gục Cryo-Stalker ở Khu 12.", "reward": 60, "color": "#22D3EE"},
	{"id": "dawn_survivor", "title_en": "Night 10 Extractor", "title_vi": "Rút Quân Đêm 10", "desc_en": "Survive Night 10 and extract in any district.", "desc_vi": "Sống sót qua Đêm 10 và rút quân an toàn.", "reward": 50, "color": "#22C55E"},
	{"id": "endless_legend", "title_en": "Endless Legend", "title_vi": "Huyền Thoại Vô Tận", "desc_en": "Reach Wave 15 in Endless survival mode.", "desc_vi": "Đạt Đợt 15 ở chế độ Vô Tận.", "reward": 75, "color": "#C084FC"},
	{"id": "mutator_veteran", "title_en": "Mutator Tactician", "title_vi": "Chiến Thuật Biến Thể", "desc_en": "Survive to Wave 5 with an active Run Mutator.", "desc_vi": "Sống tới Đợt 5 khi bật Biến Thể.", "reward": 35, "color": "#A855F7"},
	{"id": "bounty_hunter", "title_en": "Contract Hunter", "title_vi": "Thợ Săn Nhiệm Vụ", "desc_en": "Complete 3 Wave Tactical Bounties across all runs.", "desc_vi": "Hoàn thành 3 Nhiệm Vụ Đợt qua các lượt chơi.", "reward": 35, "color": "#A855F7"},
	{"id": "thermal_alchemist", "title_en": "Thermal Alchemist", "title_vi": "Giả Kim Nhiệt Băng", "desc_en": "Trigger 5 Cryo Thermal Shock shatters across all runs.", "desc_vi": "Kích hoạt 5 cú Vỡ Băng Sốc Nhiệt qua các lượt chơi.", "reward": 40, "color": "#22D3EE"},
	{"id": "elite_slayer", "title_en": "Apex Hunter", "title_vi": "Thợ Săn Tinh Anh", "desc_en": "Eliminate 5 Elite infected across all runs.", "desc_vi": "Hạ 5 quái Tinh Anh qua các lượt chơi.", "reward": 45, "color": "#F59E0B"},
	{"id": "master_operator", "title_en": "Field Veteran", "title_vi": "Chiến Binh Tinh Thông", "desc_en": "Reach Operator Mastery Rank IV with any operator.", "desc_vi": "Đạt Cấp Tinh Thông IV với bất kỳ đặc nhiệm nào.", "reward": 50, "color": "#38BDF8"},
	{"id": "trap_master", "title_en": "Grid Trapper", "title_vi": "Bậc Thầy Gài Mìn", "desc_en": "Detonate 5 Proximity Arc Mines on infected across all runs.", "desc_vi": "Kích nổ 5 Mìn Xung Điện trúng zombie qua các lượt chơi.", "reward": 40, "color": "#A855F7"},
	{"id": "storm_walker", "title_en": "Storm Veteran", "title_vi": "Chiến Binh Bão Đêm", "desc_en": "Survive 3 special Night Weather storms across all runs.", "desc_vi": "Sống sót qua 3 cơn Bão Đêm đặc biệt qua các lượt chơi.", "reward": 45, "color": "#A855F7"},
	{"id": "master_smith", "title_en": "Master Gunsmith", "title_vi": "Thợ Rèn Vũ Khí", "desc_en": "Reforge weapon modifiers 3 times across all runs.", "desc_vi": "Đổi hiệu ứng vũ khí 3 lần qua các lượt chơi.", "reward": 40, "color": "#F97316"},
	{"id": "supply_raider", "title_en": "Supply Raider", "title_vi": "Thợ Săn Tiếp Tế", "desc_en": "Crack 3 Military Supply Airdrops across all runs.", "desc_vi": "Mở 3 Thùng Tiếp Tế Quân Sự qua các lượt chơi.", "reward": 45, "color": "#22C55E"},
	{"id": "acid_alchemist", "title_en": "Acid Alchemist", "title_vi": "Nhà Giả Kim Axit", "desc_en": "Eliminate 15 Corroded infected across all runs.", "desc_vi": "Hạ 15 xác sống bị Ăn Mòn qua các lượt chơi.", "reward": 45, "color": "#84CC16"},
	{"id": "apex_conqueror", "title_en": "Quarantine Conqueror", "title_vi": "Chinh Phục Cách Ly", "desc_en": "Defeat all 3 District Apex Bosses (Bio-Titan, Juggernaut & Cryo-Stalker) across your career.", "desc_vi": "Hạ gục cả 3 Trùm Cuối Khu (Bio-Titan, Juggernaut & Cryo-Stalker) trong sự nghiệp.", "reward": 75, "color": "#FACC15"},
	{"id": "demolition_expert", "title_en": "Street Demolitionist", "title_vi": "Chuyên Gia Phá Nổ", "desc_en": "Detonate 3 vehicles across all runs.", "desc_vi": "Cho nổ 3 xe hơi qua các lượt chơi.", "reward": 45, "color": "#F97316"},
	{"id": "stomp_master", "title_en": "Boot Executioner", "title_vi": "Đao Phủ Ủng Thép", "desc_en": "Stomp 15 downed infected across all runs.", "desc_vi": "Giẫm hạ 15 xác sống ngã qua các lượt chơi.", "reward": 45, "color": "#38BDF8"},
	{"id": "phantom_ops", "title_en": "Shadow Operative", "title_vi": "Đặc Nhiệm Bóng Đêm", "desc_en": "Eliminate 25 infected from stealth across all runs.", "desc_vi": "Hạ 25 xác sống từ trạng thái ẩn nấp qua các lượt chơi.", "reward": 45, "color": "#38BDF8"},
	{"id": "boss_veteran", "title_en": "Apex Vanquisher", "title_vi": "Chinh Phục Trùm Cuối", "desc_en": "Defeat 5 total Bosses across all runs.", "desc_vi": "Hạ gục tổng cộng 5 Trùm qua các lượt chơi.", "reward": 60, "color": "#FACC15"},
	{"id": "blade_master", "title_en": "Close-Quarters Veteran", "title_vi": "Chiến Binh Cận Chiến", "desc_en": "Slay 30 infected with melee weapons across all runs.", "desc_vi": "Hạ 30 xác sống bằng vũ khí cận chiến qua các lượt chơi.", "reward": 45, "color": "#38BDF8"},
	{"id": "endless_titan", "title_en": "Endless Titan", "title_vi": "Bất Tử Vô Tận", "desc_en": "Reach Wave 25 in Endless survival mode.", "desc_vi": "Đạt Đợt 25 ở chế độ Vô Tận.", "reward": 100, "color": "#F59E0B"},
	{"id": "field_surgeon", "title_en": "Battlefield Surgeon", "title_vi": "Bác Sĩ Chiến Trường", "desc_en": "Apply 20 Bandages in the field across all runs.", "desc_vi": "Dùng 20 Băng gạc trên chiến trường qua các lượt chơi.", "reward": 45, "color": "#22C55E"}
]

var _save_dirty: bool = false
var _save_flush_timer: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save()
	ensure_player_identity()

func _process(delta: float) -> void:
	if _save_dirty:
		_save_flush_timer -= delta
		if _save_flush_timer <= 0.0:
			save_game(true)

func sanitize_callsign(raw: String) -> String:
	var upper := raw.strip_edges().to_upper()
	var out := ""
	for i in range(upper.length()):
		var code := upper.unicode_at(i)
		var is_alpha := code >= 65 and code <= 90
		var is_num := code >= 48 and code <= 57
		if is_alpha or is_num or code == 95 or code == 45:
			out += upper[i]
			if out.length() >= 16:
				break
	return out if out.length() >= 2 else "SURVIVOR"

func ensure_player_identity() -> void:
	var changed := false
	if leaderboard_client_id.length() < 8:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		leaderboard_client_id = "%08x%08x" % [rng.randi(), rng.randi()]
		changed = true
	if player_callsign.strip_edges().length() < 2:
		var rng2 := RandomNumberGenerator.new()
		rng2.randomize()
		player_callsign = "SURVIVOR-%04d" % (rng2.randi_range(1000, 9999))
		changed = true
	else:
		var clean := sanitize_callsign(player_callsign)
		if clean != player_callsign:
			player_callsign = clean
			changed = true
	if changed:
		save_game()

func set_player_callsign(new_callsign: String) -> String:
	ensure_player_identity()
	player_callsign = sanitize_callsign(new_callsign)
	save_game()
	return player_callsign

func compute_run_score(victory: bool) -> int:
	return run_kills * 15 + int(run_time) * 5 + (500 if victory else 0)

func record_local_daily_score(entry: Dictionary) -> int:
	ensure_player_identity()
	var date_key := str(entry.get("date", get_utc_daily_seed_info()["label"]))
	var list: Array = []
	var existing_raw: Variant = local_daily_scores.get(date_key, [])
	if existing_raw is Array:
		for item in existing_raw:
			if item is Dictionary:
				list.append(item.duplicate())
	var cid := str(entry.get("client_id", leaderboard_client_id))
	var found_idx := -1
	for i in range(list.size()):
		if str((list[i] as Dictionary).get("client_id", "")) == cid:
			found_idx = i
			break
	if found_idx >= 0:
		var prev: Dictionary = list[found_idx]
		if int(entry.get("score", 0)) > int(prev.get("score", 0)) or (int(entry.get("score", 0)) == int(prev.get("score", 0)) and int(entry.get("wave", 0)) > int(prev.get("wave", 0))):
			list[found_idx] = entry.duplicate()
		else:
			prev["callsign"] = str(entry.get("callsign", prev.get("callsign", player_callsign)))
			list[found_idx] = prev
	else:
		list.append(entry.duplicate())
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a.get("score", 0))
		var sb := int(b.get("score", 0))
		if sa != sb:
			return sa > sb
		var wa := int(a.get("wave", 0))
		var wb := int(b.get("wave", 0))
		if wa != wb:
			return wa > wb
		return int(a.get("kills", 0)) > int(b.get("kills", 0))
	)
	if list.size() > 50:
		list.resize(50)
	local_daily_scores[date_key] = list
	var date_keys := local_daily_scores.keys()
	date_keys.sort()
	while date_keys.size() > 14:
		local_daily_scores.erase(date_keys[0])
		date_keys.remove_at(0)
	save_game()
	for i in range(list.size()):
		if str((list[i] as Dictionary).get("client_id", "")) == cid:
			return i + 1
	return -1

func t(en_text: String, vi_text: String) -> String:
	return vi_text if locale == "vi" else en_text

func add_fever(amount: float) -> void:
	if amount > 0.0:
		amount *= (1.0 - clampf(float(run_bonuses.get("fever_resist", 0.0)), 0.0, 0.75))
	fever_level = clampf(fever_level + amount, 0.0, 100.0)
	emit_signal("fever_updated", fever_level, antibiotics_count)

func add_antibiotics(amount: int = 1) -> void:
	antibiotics_count = maxi(0, antibiotics_count + amount)
	emit_signal("fever_updated", fever_level, antibiotics_count)

func use_antibiotics() -> bool:
	if antibiotics_count <= 0 or fever_level <= 0.0:
		return false
	antibiotics_count -= 1
	if not is_daily_outbreak and has_mutator("mutant_strain"):
		fever_level = maxf(0.0, fever_level - 50.0)
	else:
		fever_level = 0.0
	emit_signal("fever_updated", fever_level, antibiotics_count)
	return true

func get_camp_survivor_count() -> int:
	var count := 1
	for k in rescued_survivors.keys():
		if bool(rescued_survivors[k]):
			count += 1
	return count

func consume_dawn_rations() -> Dictionary:
	var survivors := get_camp_survivor_count()
	var avail := int(run_materials.get("food_rations", 0))
	var consumed := mini(avail, survivors)
	run_materials["food_rations"] = avail - consumed
	var starved := survivors - consumed
	if starved > 0:
		run_bonuses["max_hp_bonus"] = float(run_bonuses.get("max_hp_bonus", 0.0)) - 10.0 * float(starved)
		emit_signal("stats_updated")
	emit_signal("materials_updated", run_materials)
	emit_signal("survival_resources_updated")
	return {"survivors": survivors, "consumed": consumed, "starved": starved}

func is_night_time() -> bool:
	return time_of_day >= 19.0 or time_of_day < 6.0

func get_utc_daily_seed_info() -> Dictionary:
	var dt := Time.get_date_dict_from_system(true)
	var y := int(dt.get("year", 2026))
	var m := int(dt.get("month", 1))
	var d := int(dt.get("day", 1))
	return {
		"label": "%04d-%02d-%02d" % [y, m, d],
		"seed": y * 10000 + m * 100 + d
	}

func configure_run_seed(daily: bool, forced_seed: int = 0) -> void:
	is_daily_outbreak = daily
	var info := get_utc_daily_seed_info()
	if daily:
		run_seed = int(info["seed"])
		daily_seed_label = str(info["label"])
	elif forced_seed > 0:
		run_seed = forced_seed
		daily_seed_label = str(info["label"])
	else:
		run_seed = (int(Time.get_unix_time_from_system()) + randi()) & 0x7FFFFFFF
		daily_seed_label = str(info["label"])

func toggle_locale() -> void:
	locale = "vi" if locale == "en" else "en"
	save_game()
	emit_signal("locale_changed", locale)

func get_operator_data() -> Dictionary:
	return OPERATORS.get(selected_operator, OPERATORS["swat"])

func get_district_data() -> Dictionary:
	return DISTRICTS.get(selected_district, DISTRICTS["sector_7"])

func start_new_run() -> void:
	is_run_active = true
	endless_mode = false
	barricade_kit_count = 0
	shown_dawn_dilemma_ids.clear()
	run_gold = 55 # Enough to buy a 2nd gun or item right away!
	run_kills = 0
	run_elites_slain = 0
	run_time = 0.0
	current_wave = 1
	scavenged_crates = 0
	scavenged_levels = 0
	var onboarding_planks: int = 3 if (best_wave == 0 and not is_daily_outbreak) else 0
	run_materials = {
		"gun_parts": 0, "gunpowder": 0, "med_chemicals": 0, "food_rations": 2,
		"wood_planks": onboarding_planks + pending_start_planks + get_active_safehouse_rank("reinforced_timber")
	}
	ammo_reserve = {"9mm": 0, "shells": 0, "rifle": 0, "bolts": 0, "heavy": 0}
	bandage_count = 1
	day_count = 1
	time_of_day = 8.0
	fever_level = 0.0
	antibiotics_count = 0
	noiseRating = 0.0
	noiseDecayPause = 0.0
	rescued_survivors = {"vance": false, "ash": false, "kuro": false}
	abandoned_survivor_ids.clear()
	story_containers_run = 0
	story_alpha_slain = false
	selected_sector = "sector7"
	story_sector4_entered = false
	story_quest_stage = 0
	dawn_choices_compassion = 0
	dawn_choices_pragmatic = 0
	touch_interact_held = false
	touch_barricade_held = false
	gamepad_interact_held = false
	gamepad_barricade_held = false
	car_alarms_triggered = 0
	bullets_fired = 0
	best_kill_streak = 0
	active_perks.clear()
	active_bounty = {}
	run_bounties_completed = 0
	active_night_condition = "clear_storm"
	_endless_milestones_awarded.clear()
	run_cause_of_death = ""
	if run_seed == 0:
		var info := get_utc_daily_seed_info()
		run_seed = int(Time.get_unix_time_from_system()) & 0x7FFFFFFF
		if not is_daily_outbreak:
			daily_seed_label = str(info["label"])
	seed(run_seed)

	var op := get_operator_data()
	starting_firearm = str(op["starter_weapon"])
	starting_magazine_rounds = int(op["starting_ammo"])
	bandage_count += int(op["starting_bandages"]) + pending_start_bandages
	var ammo_type := ammo_type_for_weapon(starting_firearm)
	for pending_type in pending_start_ammo:
		if ammo_reserve.has(pending_type):
			ammo_reserve[pending_type] = int(ammo_reserve[pending_type]) + int(pending_start_ammo[pending_type])
	ammo_reserve[ammo_type] = int(ammo_reserve[ammo_type]) + int(op["starting_reserve"])
	equipped_bim = "molotov"
	bim_max_charges = 2 + mini(1, int(op.get("starting_bim_charges", 0)))
	bim_charges = bim_max_charges
	equipped_weapons.clear()
	equipped_weapons.append({"id": op["starter_melee"], "tier": 1})
	equipped_weapons.append({"id": op["starter_weapon"], "tier": 1})

	run_bonuses = {
		"damage_mult": 1.0,
		"firearm_damage_mult": float(op["firearm_damage_mult"]),
		"reload_mult": 1.0,
		"melee_mult": float(op["melee_mult"]),
		"throwable_mult": 1.0,
		"fire_damage_mult": float(op["fire_damage_mult"]),
		"scrap_mult": 1.0,
		"gold_mult": 1.0,
		"stamina_regen_mult": 1.0,
		"ammo_scavenge_mult": 1.0 + float(meta_upgrades["ammo_scavenge"]) * 0.15,
		"max_stamina_bonus": float(op["max_stamina_bonus"]) + float(meta_upgrades["stamina"]) * 20.0,
		"search_speed_mult": float(op["search_speed_mult"]) + float(get_active_safehouse_rank("scavengers_eye")) * 0.15,
		"vision_range_mult": 1.0 + float(get_active_safehouse_rank("tactical_flashlight")) * 0.10,
		"move_noise_mult": maxf(0.25, 1.0 - float(get_active_safehouse_rank("quiet_boots")) * 0.08),
		"bleed_resist": float(op["bleed_resist"]),
		"fever_resist": 0.0,
		"hp_regen_inside": 0.0,
		"fire_rate_mult": 1.0,
		"speed_mult": float(op["speed_mult"]) + float(meta_upgrades["speed"]) * 0.08,
		"max_hp_bonus": float(op["hp_bonus"]) + float(meta_upgrades["hp"]) * 10.0 + float(get_active_safehouse_rank("field_vest")) * 8.0,
		"armor_bonus": int(op["armor"]) + int(meta_upgrades["armor"]),
		"crit_chance": 0.05,
		"heal_mult": float(op["heal_mult"]),
		"lifesteal": 0.0,
		"magnet_mult": 1.0,
		"extra_projectiles": 0
	}
	pending_start_ammo.clear()
	pending_start_bandages = 0
	pending_start_planks = 0
	if not is_daily_outbreak:
		bandage_count += get_active_safehouse_rank("field_clinic")
		var ap_rank: int = get_active_safehouse_rank("ammo_press")
		if ap_rank > 0 and ammo_reserve.has(ammo_type):
			var ap_bonus: int = maxi(ap_rank * 2, int(round(float(int(op["starting_reserve"])) * float(ap_rank) * 0.15)))
			ammo_reserve[ammo_type] = int(ammo_reserve[ammo_type]) + ap_bonus
		var mastery_rank: int = get_operator_mastery_rank(selected_operator)
		if mastery_rank >= 2:
			match selected_operator:
				"swat":
					run_bonuses["reload_mult"] = float(run_bonuses.get("reload_mult", 1.0)) * 1.10
				"scout":
					run_bonuses["search_speed_mult"] = float(run_bonuses.get("search_speed_mult", 1.0)) + 0.10
				"pyro":
					run_bonuses["fire_damage_mult"] = float(run_bonuses.get("fire_damage_mult", 1.0)) * 1.10
				"medic":
					run_bonuses["heal_mult"] = float(run_bonuses.get("heal_mult", 1.0)) + 0.10
		if mastery_rank >= 4:
			match selected_operator:
				"swat":
					ammo_reserve["shells"] = int(ammo_reserve.get("shells", 0)) + 4
				"scout":
					run_bonuses["max_stamina_bonus"] = float(run_bonuses.get("max_stamina_bonus", 0.0)) + 15.0
				"pyro":
					run_materials["gunpowder"] = int(run_materials.get("gunpowder", 0)) + 1
				"medic":
					antibiotics_count += 1
		if mastery_rank >= 5:
			match selected_operator:
				"swat":
					run_bonuses["armor_bonus"] = int(run_bonuses.get("armor_bonus", 0)) + 1
				"scout":
					run_bonuses["crit_chance"] = minf(0.85, float(run_bonuses.get("crit_chance", 0.05)) + 0.10)
				"pyro":
					bim_max_charges += 1
					bim_charges = bim_max_charges
				"medic":
					bandage_count += 1
					run_bonuses["fever_resist"] = minf(0.75, float(run_bonuses.get("fever_resist", 0.0)) + 0.15)
		if has_mutator("mutant_strain"):
			grant_perk("fever_mutation")
			fever_level = maxf(fever_level, 45.0)
		if has_mutator("volatile_streets"):
			grant_perk("corpse_detonation")
		if has_mutator("horde_surge"):
			run_bonuses["stamina_regen_mult"] = 1.15
		if has_mutator("cryo_blackout"):
			bim_max_charges += 1
			bim_charges = bim_max_charges
		if has_mutator("elite_horde"):
			run_materials["gun_parts"] = int(run_materials.get("gun_parts", 0)) + 1
			run_materials["gunpowder"] = int(run_materials.get("gunpowder", 0)) + 1
		if has_mutator("iron_man"):
			run_gold += 35
			equipped_bim = "emp_mine"
			bim_charges = bim_max_charges
		if has_mutator("caustic_front") and equipped_weapons.size() > 1:
			equipped_weapons[1]["modifier"] = "corrosive"
		if has_mutator("glass_cannon"):
			run_bonuses["damage_mult"] = float(run_bonuses.get("damage_mult", 1.0)) * 1.35
			if equipped_weapons.size() > 1 and str(equipped_weapons[1].get("modifier", "")).is_empty():
				equipped_weapons[1]["modifier"] = "crit_boost"
		if has_mutator("blackout_protocol"):
			grant_perk("ghost_ambush")
			equipped_bim = "cryo_grenade"
			bim_charges = maxi(bim_charges, 2)
		if has_mutator("iron_blade"):
			grant_perk("blade_tempo")
			run_bonuses["melee_mult"] = float(run_bonuses.get("melee_mult", 1.0)) * 1.25
			if equipped_weapons.size() > 0:
				var slot0_mod: String = str(equipped_weapons[0].get("modifier", ""))
				equipped_weapons[0] = {"id": "machete", "tier": 2}
				if not slot0_mod.is_empty():
					equipped_weapons[0]["modifier"] = slot0_mod
			for ak: Variant in ammo_reserve.keys():
				var akey: String = str(ak)
				ammo_reserve[akey] = maxi(0, int(ammo_reserve.get(akey, 0)) / 2)
		if has_mutator("stormfront_protocol"):
			grant_perk("thermal_optics")
		if has_mutator("medic_protocol"):
			grant_perk("combat_stim")
			bandage_count += 2
			run_bonuses["heal_mult"] = float(run_bonuses.get("heal_mult", 1.0)) + 0.25
			run_bonuses["max_hp_bonus"] = float(run_bonuses.get("max_hp_bonus", 0.0)) - 20.0
	save_game()
	emit_signal("run_started")
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	emit_signal("materials_updated", run_materials)
	emit_signal("survival_resources_updated")
	emit_signal("fever_updated", fever_level, antibiotics_count)
	emit_signal("noise_updated", noiseRating)
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("bounty_updated", active_bounty)
	emit_signal("night_condition_changed", active_night_condition)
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
	touch_interact_held = false
	touch_barricade_held = false
	gamepad_interact_held = false
	gamepad_barricade_held = false
	var bonus := 200 if victory else 0
	total_gold += run_gold + bonus
	var raw_meta := maxi(0, int(round(float(run_gold) * 0.25))) + (50 if victory else 0)
	last_banked_meta_scrap = int(round(float(raw_meta) * get_mutator_meta_scrap_mult()))
	meta_scrap += last_banked_meta_scrap
	var score := compute_run_score(victory)
	if score > high_score:
		high_score = score
	if current_wave > best_wave:
		best_wave = current_wave
	var district_wave: int = int(best_wave_by_district.get(selected_district, 0))
	if current_wave > district_wave:
		best_wave_by_district[selected_district] = current_wave
	var op_entry: Dictionary = ensure_operator_stats(selected_operator)
	op_entry["best_wave"] = maxi(int(op_entry.get("best_wave", 0)), current_wave)
	if victory:
		op_entry["extractions"] = int(op_entry.get("extractions", 0)) + 1
	check_field_medals(victory)
	last_daily_rank = -1
	if is_daily_outbreak:
		var lb := get_node_or_null("/root/LeaderboardClient")
		if lb and lb.has_method("record_and_submit_daily_run"):
			last_daily_rank = int(lb.record_and_submit_daily_run(victory, score))
		else:
			ensure_player_identity()
			last_daily_rank = record_local_daily_score({
				"client_id": leaderboard_client_id,
				"callsign": player_callsign,
				"operator": selected_operator,
				"district": selected_district,
				"score": score,
				"wave": current_wave,
				"kills": run_kills,
				"streak": best_kill_streak,
				"victory": victory,
				"date": daily_seed_label,
			})
	save_game(true)
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("meta_scrap_updated", meta_scrap)
	emit_signal("run_ended", victory)

func add_gold(amount: int) -> void:
	var mult: float = 1.0 + float(meta_upgrades["greed"]) * 0.15
	mult *= float(run_bonuses.get("scrap_mult", 1.0))
	mult *= float(run_bonuses.get("gold_mult", 1.0))
	var dist_loot: Dictionary = get_district_data().get("loot_bias", {}) as Dictionary
	mult *= float(dist_loot.get("scrap", 1.0))
	if active_night_condition == "blood_moon":
		mult *= 1.25
	var gained: int = maxi(1, int(round(float(amount) * mult)))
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
		set_noise(noiseRating + amount * get_noise_multiplier())
		noiseDecayPause = 0.8

func get_noise_multiplier() -> float:
	var base_mult: float = clampf(1.0 - float(run_bonuses.get("noise_resist", 0.0)), 0.25, 1.0)
	if not is_daily_outbreak and has_mutator("blackout_protocol"):
		base_mult *= 1.35
	if active_night_condition == "ash_squall":
		base_mult *= 0.75
	return base_mult

func is_thermal_optics_active() -> bool:
	return has_perk("thermal_optics") and not active_night_condition.is_empty() and active_night_condition != "clear_storm"

func get_storm_damage_taken_multiplier() -> float:
	if active_night_condition.is_empty() or active_night_condition == "clear_storm":
		return 1.0
	return maxf(0.70, 1.0 - 0.08 * float(get_active_safehouse_rank("weather_rig")))

func tick_noise(delta: float) -> void:
	if noiseDecayPause > 0.0:
		noiseDecayPause = maxf(0.0, noiseDecayPause - delta)
	else:
		set_noise(noiseRating - 6.0 * delta)

func rescue_survivor(survivor_id: String) -> bool:
	if not rescued_survivors.has(survivor_id) or bool(rescued_survivors[survivor_id]):
		return false
	rescued_survivors[survivor_id] = true
	total_survivors_rescued += 1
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
	save_game()
	check_field_medals()
	emit_signal("stats_updated")
	return true

func record_zombie_kill(z_kind: String) -> void:
	var k := z_kind.strip_edges()
	if k.is_empty():
		return
	zombie_kills_by_kind[k] = int(zombie_kills_by_kind.get(k, 0)) + 1
	var op_entry: Dictionary = ensure_operator_stats(selected_operator)
	op_entry["kills"] = int(op_entry.get("kills", 0)) + 1
	check_field_medals()

func get_medal_data(medal_id: String) -> Dictionary:
	for entry in FIELD_MEDALS:
		if str(entry["id"]) == medal_id:
			return entry
	return {}

func check_field_medals(victory: bool = false) -> Array[String]:
	var newly_unlocked: Array[String] = []
	var rescued_all: bool = bool(rescued_survivors.get("vance", false)) and bool(rescued_survivors.get("ash", false)) and bool(rescued_survivors.get("kuro", false))
	var has_master_op: bool = false
	for oid: String in ["swat", "scout", "pyro", "medic"]:
		if get_operator_mastery_rank(oid) >= 4:
			has_master_op = true
			break
	var conds: Dictionary = {
		"first_blood": total_kills >= 25,
		"barricade_eng": total_barricades_built >= 10,
		"squad_savior": rescued_all,
		"streak_breaker": best_kill_streak >= 12 or career_best_kill_streak >= 12,
		"titan_slayer": int(zombie_kills_by_kind.get("boss", 0)) >= 1,
		"juggernaut_breaker": int(zombie_kills_by_kind.get("juggernaut_boss", 0)) >= 1,
		"cryo_hunter": int(zombie_kills_by_kind.get("cryo_boss", 0)) >= 1,
		"dawn_survivor": victory,
		"endless_legend": (endless_mode and current_wave >= 15) or best_wave >= 15,
		"endless_titan": (endless_mode and current_wave >= 25) or best_wave >= 25,
		"mutator_veteran": (not is_daily_outbreak) and (not active_mutators.is_empty()) and current_wave >= 5,
		"bounty_hunter": total_bounties_completed >= 3,
		"thermal_alchemist": total_thermal_shocks >= 5,
		"elite_slayer": total_elites_slain >= 5,
		"master_operator": has_master_op,
		"trap_master": total_traps_triggered >= 5,
		"storm_walker": total_storms_survived >= 3,
		"master_smith": total_weapons_reforged >= 3,
		"supply_raider": total_airdrops_opened >= 3,
		"acid_alchemist": total_corrosive_kills >= 15,
		"apex_conqueror": int(zombie_kills_by_kind.get("boss", 0)) >= 1 and int(zombie_kills_by_kind.get("juggernaut_boss", 0)) >= 1 and int(zombie_kills_by_kind.get("cryo_boss", 0)) >= 1,
		"demolition_expert": total_vehicles_detonated >= 3,
		"stomp_master": total_stomp_kills >= 15,
		"phantom_ops": total_stealth_kills >= 25,
		"blade_master": total_melee_kills >= 30,
		"field_surgeon": total_bandages_used >= 20,
		"boss_veteran": (int(zombie_kills_by_kind.get("boss", 0)) + int(zombie_kills_by_kind.get("juggernaut_boss", 0)) + int(zombie_kills_by_kind.get("cryo_boss", 0)) + int(zombie_kills_by_kind.get("alpha", 0))) >= 5,
	}
	for entry in FIELD_MEDALS:
		var mid := str(entry["id"])
		if mid in unlocked_medals:
			continue
		if bool(conds.get(mid, false)):
			unlocked_medals.append(mid)
			var reward := int(entry.get("reward", 20))
			meta_scrap += reward
			newly_unlocked.append(mid)
			medal_unlocked.emit(mid, reward)
	if not newly_unlocked.is_empty():
		save_game()
		meta_scrap_updated.emit(meta_scrap)
	return newly_unlocked

func record_container_searched() -> void:
	total_containers_searched += 1
	story_containers_run += 1
	if story_quest_stage == 0 and story_containers_run >= 2:
		story_quest_stage = 1
		add_gold(15)
		add_bandages(1)
	save_game()

func get_story_quest_text() -> String:
	match story_quest_stage:
		0:
			return t("CH1: LANDMARKS (%d/2)" % mini(story_containers_run, 2), "CH1: LỤC SOÁT (%d/2)" % mini(story_containers_run, 2))
		1:
			return t("CH2: RESCUE DR. VANCE", "CH2: CỨU BS. VANCE")
		2:
			return t("CH3: SLAY ALPHA BRUTE", "CH3: DIỆT TRÙM ALPHA")
		3:
			if selected_district == "industrial_yard":
				return t("CH4: NORTH FREIGHT YARD", "CH4: BÃI HÀNG PHÍA BẮC")
			if selected_district == "quarantine_lab":
				return t("CH4: CRYO CONTAINMENT", "CH4: KHU ĐÔNG LẠNH")
			return t("CH4: NORTH GATE -> SEC 4", "CH4: CỔNG BẮC -> KHU 4")
		_:
			if selected_district == "industrial_yard":
				return t("CH5: SLAY JUGGERNAUT", "CH5: DIỆT JUGGERNAUT")
			if selected_district == "quarantine_lab":
				return t("CH5: SLAY CRYO-STALKER", "CH5: DIỆT CRYO-STALKER")
			return t("CH5: SLAY BIO-TITAN", "CH5: DIỆT BIO-TITAN")

func get_night_condition_data(cond_id: String = "") -> Dictionary:
	var cid: String = cond_id if not cond_id.is_empty() else active_night_condition
	if NIGHT_CONDITIONS.has(cid):
		return NIGHT_CONDITIONS[cid] as Dictionary
	return NIGHT_CONDITIONS["clear_storm"] as Dictionary

func roll_night_condition(wave_num: int, forced_id: String = "") -> String:
	var next_cond: String = "clear_storm"
	if not forced_id.is_empty() and NIGHT_CONDITIONS.has(forced_id):
		next_cond = forced_id
	elif not is_daily_outbreak and has_mutator("caustic_front") and wave_num >= 2:
		next_cond = "acid_rain" if (wave_num % 2 == 0) else "emp_storm"
	elif not is_daily_outbreak and has_mutator("stormfront_protocol") and wave_num >= 2:
		next_cond = "ash_squall" if (wave_num % 2 == 0) else "blood_moon"
	elif wave_num < 3:
		next_cond = "clear_storm"
	else:
		var pool: Array[String] = ["blood_moon", "acid_rain", "dense_fog", "emp_storm", "ash_squall", "clear_storm"]
		if is_daily_outbreak:
			var idx: int = absi(run_seed + wave_num * 31) % 5
			next_cond = pool[idx]
		else:
			next_cond = pool[randi() % 5]
	active_night_condition = next_cond
	if active_night_condition != "clear_storm":
		unlock_intel_log("log_weather")
	if active_night_condition == "ash_squall":
		unlock_intel_log("log_ash_squall")
	night_condition_changed.emit(active_night_condition)
	return active_night_condition

func record_thermal_shock() -> void:
	total_thermal_shocks += 1
	report_bounty_event("thermal_shock", 1)
	check_field_medals()
	save_game()

func record_elite_kill() -> void:
	total_elites_slain += 1
	run_elites_slain += 1
	report_bounty_event("elite_kill", 1)
	unlock_intel_log("log_elites")
	check_field_medals()
	save_game()

func record_trap_trigger() -> void:
	total_traps_triggered += 1
	report_bounty_event("trap_trigger", 1)
	check_field_medals()
	save_game()

func record_storm_survived() -> void:
	total_storms_survived += 1
	check_field_medals()
	save_game()

func record_airdrop_opened() -> void:
	total_airdrops_opened += 1
	report_bounty_event("airdrop", 1)
	unlock_intel_log("log_airdrops")
	check_field_medals()
	save_game()

func record_corrosive_kill() -> void:
	total_corrosive_kills += 1
	report_bounty_event("corrosive_kill", 1)
	unlock_intel_log("log_caustic")
	check_field_medals()
	save_game()

func record_kill_streak(streak: int) -> void:
	if streak > best_kill_streak:
		best_kill_streak = streak
	if streak > career_best_kill_streak:
		career_best_kill_streak = streak
		check_field_medals()
		save_game()

func record_vehicle_detonated() -> void:
	total_vehicles_detonated += 1
	report_bounty_event("car_explode", 1)
	unlock_intel_log("log_vehicles")
	check_field_medals()
	save_game()

func record_stomp_kill() -> void:
	total_stomp_kills += 1
	report_bounty_event("stomp_kill", 1)
	check_field_medals()
	save_game()

func record_stealth_kill() -> void:
	total_stealth_kills += 1
	report_bounty_event("stealth_kill", 1)
	unlock_intel_log("log_stealth")
	check_field_medals()
	save_game()

func get_barricade_hp_multiplier() -> float:
	var perk_mult: float = 1.5 if has_perk("steel_bracing") else 1.0
	var camp_mult: float = 1.0 + 0.15 * float(get_active_safehouse_rank("perimeter_wire"))
	return perk_mult * camp_mult

func get_melee_damage_multiplier() -> float:
	return 1.0 + 0.12 * float(get_active_safehouse_rank("cqc_conditioning"))

func get_melee_stamina_multiplier() -> float:
	return maxf(0.55, 1.0 - 0.10 * float(get_active_safehouse_rank("cqc_conditioning")))

func record_melee_kill() -> void:
	total_melee_kills += 1
	report_bounty_event("melee_kill", 1)
	unlock_intel_log("log_melee_doctrine")
	check_field_medals()
	save_game()

func record_blast_kill(amount: int = 1) -> void:
	if amount <= 0:
		return
	report_bounty_event("blast_kill", amount)

func award_endless_milestone(wave_num: int) -> int:
	if wave_num in _endless_milestones_awarded:
		return 0
	var reward: int = 0
	match wave_num:
		12:
			reward = 15
		15:
			reward = 25
		20:
			reward = 40
		25:
			reward = 60
		_:
			return 0
	_endless_milestones_awarded.append(wave_num)
	meta_scrap += reward
	meta_scrap_updated.emit(meta_scrap)
	save_game()
	return reward

func roll_wave_bounty(wave_num: int, forced_id: String = "") -> Dictionary:
	if wave_num < 2 and forced_id.is_empty():
		active_bounty = {}
		bounty_updated.emit(active_bounty)
		return {}
	var chosen: Dictionary = {}
	if not forced_id.is_empty():
		for entry: Dictionary in WAVE_BOUNTIES:
			if str(entry.get("id", "")) == forced_id:
				chosen = entry
				break
	else:
		var prev_id: String = str(active_bounty.get("id", ""))
		var pool: Array[Dictionary] = []
		for entry: Dictionary in WAVE_BOUNTIES:
			if str(entry.get("id", "")) != prev_id:
				pool.append(entry)
		if pool.is_empty():
			for entry: Dictionary in WAVE_BOUNTIES:
				pool.append(entry)
		chosen = pool[randi() % pool.size()]
	if chosen.is_empty():
		active_bounty = {}
		bounty_updated.emit(active_bounty)
		return {}
	var next_bounty: Dictionary = chosen.duplicate(true)
	next_bounty["progress"] = 0
	next_bounty["completed"] = false
	next_bounty["wave"] = wave_num
	active_bounty = next_bounty
	bounty_updated.emit(active_bounty)
	return active_bounty

func report_bounty_event(event_key: String, amount: int = 1, set_max: bool = false) -> bool:
	if active_bounty.is_empty() or bool(active_bounty.get("completed", false)):
		return false
	if str(active_bounty.get("event", "")) != event_key:
		return false
	if amount <= 0:
		return false
	var target: int = maxi(1, int(active_bounty.get("target", 1)))
	var prev_progress: int = int(active_bounty.get("progress", 0))
	var next_progress: int = maxi(prev_progress, amount) if set_max else (prev_progress + amount)
	next_progress = mini(target, next_progress)
	if next_progress == prev_progress:
		return false
	active_bounty["progress"] = next_progress
	if next_progress >= target:
		active_bounty["completed"] = true
		var reward_run: int = int(active_bounty.get("reward_run", 30))
		var reward_meta: int = int(active_bounty.get("reward_meta", 10))
		add_gold(reward_run)
		meta_scrap += reward_meta
		run_bounties_completed += 1
		total_bounties_completed += 1
		check_field_medals()
		save_game()
		meta_scrap_updated.emit(meta_scrap)
		bounty_updated.emit(active_bounty)
		bounty_completed.emit(active_bounty, reward_run, reward_meta)
		return true
	bounty_updated.emit(active_bounty)
	return false

func record_barricade_built() -> void:
	total_barricades_built += 1
	report_bounty_event("barricade", 1)
	check_field_medals()
	save_game()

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
		"shotgun", "sawed_off", "flare_gun", "flamer":
			return "shells"
		"rifle", "carbine":
			return "rifle"
		"crossbow", "sawblade":
			return "bolts"
		"rpg":
			return "heavy"
		_:
			return ""

func get_shop_weapon_ids() -> Array[String]:
	var ids: Array[String] = []
	for wid in WEAPONS.keys():
		if not bool(WEAPONS[wid].get("airdrop_only", false)):
			ids.append(str(wid))
	return ids

func get_airdrop_wildcard_ids() -> Array[String]:
	var ids: Array[String] = []
	for wid in WEAPONS.keys():
		if bool(WEAPONS[wid].get("airdrop_only", false)):
			ids.append(str(wid))
	return ids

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
	total_bandages_used += 1
	check_field_medals()
	save_game()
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
	var slot_index: int = _loadout_slot_for_weapon(weapon_id)
	if slot_index < equipped_weapons.size():
		var current_weapon: Dictionary = equipped_weapons[slot_index]
		if str(current_weapon.get("id", "")) == weapon_id:
			var owned_tier: int = int(current_weapon.get("tier", 1))
			if owned_tier < MAX_WEAPON_TIER and _has_merge_parts(owned_tier):
				var parts_cost: int = _merge_parts_cost(owned_tier)
				if parts_cost > 0 and not consume_craft_materials({"gun_parts": parts_cost}):
					return false
				run_gold -= price
				equipped_weapons[slot_index]["tier"] = mini(MAX_WEAPON_TIER, maxi(owned_tier, tier) + 1)
				if weapon_id == "rpg":
					add_ammo("heavy", 4)
				emit_signal("arsenal_updated", equipped_weapons)
				emit_signal("gold_updated", total_gold, run_gold)
				return true
			if tier > owned_tier:
				run_gold -= price
				equipped_weapons[slot_index]["tier"] = mini(MAX_WEAPON_TIER, tier)
				if weapon_id == "rpg":
					add_ammo("heavy", 4)
				emit_signal("arsenal_updated", equipped_weapons)
				emit_signal("gold_updated", total_gold, run_gold)
				return true
			return false
		run_gold -= price
		equipped_weapons[slot_index] = {"id": weapon_id, "tier": tier}
		if weapon_id == "rpg":
			add_ammo("heavy", 4)
		emit_signal("arsenal_updated", equipped_weapons)
		emit_signal("gold_updated", total_gold, run_gold)
		return true
	if equipped_weapons.size() >= MAX_WEAPON_SLOTS:
		return false
	run_gold -= price
	equipped_weapons.insert(mini(slot_index, equipped_weapons.size()), {"id": weapon_id, "tier": tier})
	if weapon_id == "rpg":
		add_ammo("heavy", 4)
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

func get_salvage_parts_yield(tier: int) -> int:
	return 2 if tier >= 3 else 1

func salvage_weapon(index: int) -> int:
	if index < 0 or index >= equipped_weapons.size():
		return 0
	var weapon: Dictionary = equipped_weapons[index]
	var base_price := int(WEAPONS.get(weapon.get("id", ""), {}).get("price", 30))
	var tier := int(weapon.get("tier", 1))
	var refund := int(round(float(base_price) * pow(1.6, tier - 1) * 0.45))
	equipped_weapons.remove_at(index)
	run_gold += refund
	add_craft_material("gun_parts", get_salvage_parts_yield(tier))
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return refund

func loot_weapon_would_full(weapon_id: String, tier: int = 1) -> bool:
	return _loadout_slot_occupied(_loadout_slot_for_weapon(weapon_id))

func loot_weapon(weapon_id: String, tier: int = 1, modifier: String = "") -> int:
	# Returns 1 when the matching loadout slot is free, otherwise 0 for a swap prompt.
	var slot_index: int = _loadout_slot_for_weapon(weapon_id)
	if _loadout_slot_occupied(slot_index):
		return 0
	if equipped_weapons.size() < MAX_WEAPON_SLOTS:
		var new_weapon: Dictionary = {"id": weapon_id, "tier": tier}
		if not modifier.is_empty():
			new_weapon["modifier"] = modifier
		equipped_weapons.insert(mini(slot_index, equipped_weapons.size()), new_weapon)
		if weapon_id == "rpg":
			add_ammo("heavy", 4)
		emit_signal("arsenal_updated", equipped_weapons)
		return 1
	return 0

func get_workbench_cost(base_cost: int) -> int:
	var rank: int = get_active_safehouse_rank("salvage_bench")
	var mult: float = clampf(1.0 - float(rank) * 0.10, 0.50, 1.0)
	return maxi(1, int(round(float(base_cost) * mult)))

func can_craft_weapon() -> bool:
	if run_gold < get_workbench_cost(40) or not has_craft_materials({"gun_parts": 2, "gunpowder": 1}):
		return false
	if equipped_weapons.size() < MAX_WEAPON_SLOTS:
		return true
	for weapon in equipped_weapons:
		var tier: int = int(weapon.get("tier", 1))
		if tier < MAX_WEAPON_TIER and int(run_materials.get("gun_parts", 0)) >= 2 + _merge_parts_cost(tier):
			return true
	return false

func craft_random_weapon() -> Dictionary:
	if not can_craft_weapon():
		return {}
	var scrap_cost: int = get_workbench_cost(40)
	var modifier: String = WEAPON_MODIFIERS[randi() % WEAPON_MODIFIERS.size()]
	if equipped_weapons.size() >= MAX_WEAPON_SLOTS:
		var mergeable_indices: Array[int] = []
		for i in range(equipped_weapons.size()):
			var owned_tier: int = int(equipped_weapons[i].get("tier", 1))
			if owned_tier < MAX_WEAPON_TIER and int(run_materials.get("gun_parts", 0)) >= 2 + _merge_parts_cost(owned_tier):
				mergeable_indices.append(i)
		if mergeable_indices.is_empty():
			return {}
		var chosen_idx: int = mergeable_indices[randi() % mergeable_indices.size()]
		var cur_tier: int = int(equipped_weapons[chosen_idx].get("tier", 1))
		var total_parts: int = 2 + _merge_parts_cost(cur_tier)
		if not consume_craft_materials({"gun_parts": total_parts, "gunpowder": 1}):
			return {}
		run_gold -= scrap_cost
		var next_tier: int = mini(MAX_WEAPON_TIER, cur_tier + 1)
		equipped_weapons[chosen_idx]["tier"] = next_tier
		equipped_weapons[chosen_idx]["modifier"] = modifier
		var upgraded_id: String = str(equipped_weapons[chosen_idx].get("id", ""))
		report_bounty_event("reforge", 1)
		emit_signal("arsenal_updated", equipped_weapons)
		emit_signal("gold_updated", total_gold, run_gold)
		return {"id": upgraded_id, "tier": next_tier, "modifier": modifier, "result": 2}
	var free_candidates: Array[String] = []
	for wid in WEAPONS.keys():
		var wid_s: String = str(wid)
		if not _loadout_slot_occupied(_loadout_slot_for_weapon(wid_s)):
			free_candidates.append(wid_s)
	if free_candidates.is_empty():
		return {}
	var weapon_id: String = free_candidates[randi() % free_candidates.size()]
	var result: int = loot_weapon(weapon_id, 1, modifier)
	if result == 0:
		return {}
	consume_craft_materials({"gun_parts": 2, "gunpowder": 1})
	run_gold -= scrap_cost
	report_bounty_event("reforge", 1)
	emit_signal("gold_updated", total_gold, run_gold)
	return {"id": weapon_id, "tier": 1, "modifier": modifier, "result": result}

func can_reforge_weapon(slot_index: int = -1) -> bool:
	if run_gold < get_workbench_cost(18) or not has_craft_materials({"gun_parts": 1}) or equipped_weapons.is_empty():
		return false
	if slot_index >= 0 and slot_index >= equipped_weapons.size():
		return false
	return true

func reforge_weapon_modifier(slot_index: int = -1) -> Dictionary:
	if not can_reforge_weapon(slot_index):
		return {}
	var idx: int = slot_index if (slot_index >= 0 and slot_index < equipped_weapons.size()) else (1 if equipped_weapons.size() > 1 else 0)
	if not consume_craft_materials({"gun_parts": 1}):
		return {}
	run_gold -= get_workbench_cost(18)
	var old_mod: String = str(equipped_weapons[idx].get("modifier", ""))
	var pool: Array[String] = []
	for m: String in WEAPON_MODIFIERS:
		if m != old_mod:
			pool.append(m)
	if pool.is_empty():
		for m: String in WEAPON_MODIFIERS:
			pool.append(m)
	var new_mod: String = pool[randi() % pool.size()]
	equipped_weapons[idx]["modifier"] = new_mod
	total_weapons_reforged += 1
	report_bounty_event("reforge", 1)
	check_field_medals()
	save_game()
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return {"slot": idx, "id": str(equipped_weapons[idx].get("id", "")), "old_modifier": old_mod, "modifier": new_mod}

func can_craft_gadget() -> bool:
	return run_gold >= get_workbench_cost(25) and has_craft_materials({"gunpowder": 2})

func craft_gadget() -> bool:
	if not can_craft_gadget():
		return false
	var gadgets: Array[String] = ["molotov", "nail_bomb", "firecracker", "cryo_grenade", "emp_mine"]
	equipped_bim = gadgets[randi() % gadgets.size()]
	bim_max_charges += 1
	bim_charges = mini(bim_max_charges, bim_charges + (3 if has_perk("ordnance_expert") else 2))
	consume_craft_materials({"gunpowder": 2})
	run_gold -= get_workbench_cost(25)
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	return true

func can_craft_cryo_canister() -> bool:
	return run_gold >= get_workbench_cost(20) and has_craft_materials({"med_chemicals": 1, "gunpowder": 1})

func craft_cryo_canister() -> bool:
	if not can_craft_cryo_canister():
		return false
	consume_craft_materials({"med_chemicals": 1, "gunpowder": 1})
	run_gold -= get_workbench_cost(20)
	var already_cryo: bool = (equipped_bim == "cryo_grenade")
	equipped_bim = "cryo_grenade"
	var max_craft_cap: int = 3 if has_perk("ordnance_expert") else 2
	var charge_cap: int = clampi(bim_max_charges, 1, max_craft_cap)
	if already_cryo:
		bim_charges = mini(charge_cap, bim_charges + (2 if has_perk("ordnance_expert") else 1))
	else:
		bim_charges = mini(charge_cap, mini(bim_max_charges, max_craft_cap))
	emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func can_craft_emp_mine() -> bool:
	return run_gold >= get_workbench_cost(24) and has_craft_materials({"gun_parts": 1, "gunpowder": 1})

func craft_emp_mine() -> bool:
	if not can_craft_emp_mine():
		return false
	consume_craft_materials({"gun_parts": 1, "gunpowder": 1})
	run_gold -= get_workbench_cost(24)
	var already_emp: bool = (equipped_bim == "emp_mine")
	equipped_bim = "emp_mine"
	var max_craft_cap: int = 3 if has_perk("ordnance_expert") else 2
	var charge_cap: int = clampi(bim_max_charges, 1, max_craft_cap)
	if already_emp:
		bim_charges = mini(charge_cap, bim_charges + (2 if has_perk("ordnance_expert") else 1))
	else:
		bim_charges = mini(charge_cap, mini(bim_max_charges, max_craft_cap))
	emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func can_craft_ammo_crate() -> bool:
	return run_gold >= get_workbench_cost(14) and has_craft_materials({"gunpowder": 1})

func craft_ammo_crate() -> Dictionary:
	if not can_craft_ammo_crate():
		return {}
	consume_craft_materials({"gunpowder": 1})
	run_gold -= get_workbench_cost(14)
	var ammo_t: String = "9mm"
	if equipped_weapons.size() > 1:
		var gun_id: String = str(equipped_weapons[1].get("id", ""))
		var resolved: String = ammo_type_for_weapon(gun_id)
		if not resolved.is_empty():
			ammo_t = resolved
	var amt: int = 18
	match ammo_t:
		"shells":
			amt = 8
		"rifle":
			amt = 10
		"bolts":
			amt = 6
		"heavy":
			amt = 2
	add_ammo(ammo_t, amt)
	emit_signal("gold_updated", total_gold, run_gold)
	return {"ammo_type": ammo_t, "amount": amt}

func can_craft_bandage_pack() -> bool:
	return run_gold >= get_workbench_cost(12) and has_craft_materials({"med_chemicals": 1})

func craft_bandage_pack() -> int:
	if not can_craft_bandage_pack():
		return 0
	consume_craft_materials({"med_chemicals": 1})
	run_gold -= get_workbench_cost(12)
	add_bandages(2)
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("survival_resources_updated")
	return 2

func can_craft_stim() -> bool:
	return run_gold >= get_workbench_cost(20) and has_craft_materials({"med_chemicals": 1, "food_rations": 1})

func craft_survival_stim() -> bool:
	if not can_craft_stim():
		return false
	consume_craft_materials({"med_chemicals": 1, "food_rations": 1})
	run_gold -= get_workbench_cost(20)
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

func can_craft_barricade_kit() -> bool:
	return run_gold >= get_workbench_cost(15) and has_craft_materials({"wood_planks": 3})

func craft_barricade_kit() -> bool:
	if not can_craft_barricade_kit():
		return false
	consume_craft_materials({"wood_planks": 3})
	run_gold -= get_workbench_cost(15)
	barricade_kit_count += 1
	var player := get_tree().get_first_node_in_group("player")
	var nearest_house: Node2D = null
	var nearest_distance := INF
	for house in get_tree().get_nodes_in_group("houses"):
		if is_instance_valid(house) and is_instance_valid(player):
			var dist: float = player.global_position.distance_to(house.global_position)
			if dist < nearest_distance:
				nearest_distance = dist
				nearest_house = house
	if is_instance_valid(nearest_house):
		if nearest_house.has_method("repair_door"):
			nearest_house.repair_door()
		elif nearest_house.has_method("take_door_damage") and nearest_house.door_hp < 90.0:
			nearest_house.door_hp = 90.0
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("survival_resources_updated")
	return true

func can_craft_suppressor_mod() -> bool:
	return run_gold >= get_workbench_cost(10) and has_craft_materials({"gunpowder": 1})

func craft_suppressor_mod() -> bool:
	if not can_craft_suppressor_mod():
		return false
	consume_craft_materials({"gunpowder": 1})
	run_gold -= get_workbench_cost(10)
	set_noise(maxf(0.0, noiseRating - 30.0))
	run_bonuses["noise_resist"] = float(run_bonuses.get("noise_resist", 0.0)) + 0.30
	emit_signal("gold_updated", total_gold, run_gold)
	emit_signal("noise_updated", noiseRating)
	return true

func can_craft_antibiotic_pack() -> bool:
	return run_gold >= get_workbench_cost(20) and has_craft_materials({"med_chemicals": 2, "food_rations": 1})

func craft_antibiotic_pack() -> bool:
	if not can_craft_antibiotic_pack():
		return false
	consume_craft_materials({"med_chemicals": 2, "food_rations": 1})
	run_gold -= get_workbench_cost(20)
	add_bandages(2)
	add_antibiotics(2)
	fever_level = maxf(0.0, fever_level - 15.0)
	emit_signal("fever_updated", fever_level, antibiotics_count)
	emit_signal("gold_updated", total_gold, run_gold)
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
	if weapon_id == "rpg":
		add_ammo("heavy", 4)
	run_gold += refund
	emit_signal("arsenal_updated", equipped_weapons)
	emit_signal("gold_updated", total_gold, run_gold)
	return refund

func _apply_stat_bonus(stat: String, val: float) -> void:
	match stat:
		"hp":
			var p: Node = get_tree().get_first_node_in_group("player")
			var prev_hp: float = float(p.get("hp")) if is_instance_valid(p) and p.get("hp") != null else -1.0
			run_bonuses["max_hp_bonus"] += val
			emit_signal("stats_updated")
			if is_instance_valid(p):
				if prev_hp >= 0.0:
					p.set("hp", prev_hp)
				if p.has_method("heal"):
					p.heal(45.0)
			return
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
		"stamina":
			run_bonuses["max_stamina_bonus"] = float(run_bonuses.get("max_stamina_bonus", 0.0)) + val
			run_bonuses["speed_mult"] = float(run_bonuses.get("speed_mult", 1.0)) + 0.10
		"composite_armor":
			run_bonuses["armor_bonus"] = int(run_bonuses.get("armor_bonus", 0)) + int(val)
			run_bonuses["bleed_resist"] = minf(0.95, float(run_bonuses.get("bleed_resist", 0.0)) + 0.15)
		"hazmat_filter":
			run_bonuses["fever_resist"] = minf(0.75, float(run_bonuses.get("fever_resist", 0.0)) + val)
			run_bonuses["bleed_resist"] = minf(0.95, float(run_bonuses.get("bleed_resist", 0.0)) + 0.15)
		"tactical_rig":
			run_bonuses["melee_mult"] = float(run_bonuses.get("melee_mult", 1.0)) + val
			run_bonuses["reload_mult"] = float(run_bonuses.get("reload_mult", 1.0)) + 0.15
		"kinetic_boots":
			run_bonuses["speed_mult"] = float(run_bonuses.get("speed_mult", 1.0)) + val
			run_bonuses["noise_resist"] = minf(0.75, float(run_bonuses.get("noise_resist", 0.0)) + 0.15)
	emit_signal("stats_updated")

func apply_gear_item(item: Dictionary) -> void:
	_apply_stat_bonus(str(item.get("stat", "")), float(item.get("val", 0.0)))

func apply_shop_item(item: Dictionary) -> bool:
	var price := int(item.get("price", 0))
	if run_gold < price:
		return false
	run_gold -= price
	_apply_stat_bonus(str(item.get("stat", "")), float(item.get("val", 0.0)))
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func get_perk_data(perk_id: String) -> Dictionary:
	for p in SYNERGY_PERKS:
		if str(p["id"]) == perk_id:
			return p
	return {}

func has_perk(perk_id: String) -> bool:
	return perk_id in active_perks

func grant_perk(perk_id: String) -> bool:
	if get_perk_data(perk_id).is_empty() or has_perk(perk_id):
		return false
	active_perks.append(perk_id)
	if perk_id == "shrapnel_magnet":
		run_bonuses["magnet_mult"] = float(run_bonuses.get("magnet_mult", 1.0)) + 0.35
	elif perk_id == "deadeye_focus":
		run_bonuses["crit_chance"] = minf(0.85, float(run_bonuses.get("crit_chance", 0.05)) + 0.12)
	elif perk_id == "ordnance_expert":
		bim_max_charges += 1
		bim_charges = mini(bim_max_charges, bim_charges + 1)
		run_bonuses["throwable_mult"] = float(run_bonuses.get("throwable_mult", 1.0)) + 0.25
		emit_signal("bim_updated", equipped_bim, bim_charges, bim_max_charges)
	emit_signal("stats_updated")
	return true

func get_unowned_perks() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for p in SYNERGY_PERKS:
		if not has_perk(str(p["id"])):
			pool.append(p)
	return pool

func buy_perk(perk_id: String, custom_price: int = -1) -> bool:
	var p := get_perk_data(perk_id)
	if p.is_empty() or has_perk(perk_id):
		return false
	var price := custom_price if custom_price >= 0 else int(p.get("price", 45))
	if run_gold < price:
		return false
	run_gold -= price
	grant_perk(perk_id)
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func get_fever_damage_mult() -> float:
	if not has_perk("fever_mutation"):
		return 1.0
	return 1.0 + floorf(clampf(fever_level, 0.0, 100.0) / 10.0) * 0.05

func get_fever_speed_mult() -> float:
	if not has_perk("fever_mutation"):
		return 1.0
	return 1.0 + floorf(clampf(fever_level, 0.0, 100.0) / 10.0) * 0.025

func is_mutator_unlocked(mut_id: String) -> bool:
	match mut_id:
		"mutant_strain":
			return total_kills >= 25
		"volatile_streets":
			return total_containers_searched >= 10 or story_alpha_slain or best_wave >= 2
		"horde_surge":
			return best_wave >= 3
		"cryo_blackout":
			return best_wave >= 5 or int(zombie_kills_by_kind.get("boss", 0)) + int(zombie_kills_by_kind.get("juggernaut_boss", 0)) + int(zombie_kills_by_kind.get("cryo_boss", 0)) > 0
		"elite_horde":
			return best_wave >= 6 or int(zombie_kills_by_kind.get("boss", 0)) >= 1 or int(zombie_kills_by_kind.get("juggernaut_boss", 0)) >= 1 or int(zombie_kills_by_kind.get("cryo_boss", 0)) >= 1
		"iron_man":
			return best_wave >= 8 or total_elites_slain >= 3
		"caustic_front":
			return best_wave >= 7 or total_airdrops_opened >= 2
		"glass_cannon":
			return best_wave >= 6 or best_kill_streak >= 10 or career_best_kill_streak >= 10
		"blackout_protocol":
			return best_wave >= 6 or total_stealth_kills >= 10
		"iron_blade":
			return best_wave >= 5 or total_melee_kills >= 15
		"stormfront_protocol":
			return best_wave >= 6 or total_storms_survived >= 3
		"medic_protocol":
			return best_wave >= 5 or total_bandages_used >= 10
		_:
			return false

func has_mutator(mut_id: String) -> bool:
	return (mut_id in active_mutators) and is_mutator_unlocked(mut_id)

func toggle_mutator(mut_id: String) -> bool:
	if not is_mutator_unlocked(mut_id):
		return false
	if mut_id in active_mutators:
		active_mutators.erase(mut_id)
	else:
		active_mutators.append(mut_id)
	save_game()
	return true

func get_mutator_meta_scrap_mult() -> float:
	if is_daily_outbreak:
		return 1.0
	var mult: float = 1.0
	for m in RUN_MUTATORS:
		var mid: String = str(m["id"])
		if has_mutator(mid):
			mult += float(m.get("scrap_bonus", 0.0))
	return minf(2.25, mult)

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

func get_safehouse_upgrade_def(upgrade_id: String) -> Dictionary:
	for entry in SAFEHOUSE_UPGRADES:
		if str(entry["id"]) == upgrade_id:
			return entry
	return {}

func get_safehouse_upgrade_rank(upgrade_id: String) -> int:
	var def := get_safehouse_upgrade_def(upgrade_id)
	if def.is_empty():
		return 0
	return clampi(int(camp_upgrades.get(upgrade_id, 0)), 0, int(def["max_rank"]))

func get_active_safehouse_rank(upgrade_id: String) -> int:
	if is_daily_outbreak:
		return 0
	return get_safehouse_upgrade_rank(upgrade_id)

func get_safehouse_upgrade_cost(upgrade_id: String) -> int:
	var def := get_safehouse_upgrade_def(upgrade_id)
	if def.is_empty():
		return 0
	var rank := get_safehouse_upgrade_rank(upgrade_id)
	return int(def["base_cost"]) + rank * int(def["cost_step"])

func buy_safehouse_upgrade(upgrade_id: String) -> bool:
	var def := get_safehouse_upgrade_def(upgrade_id)
	if def.is_empty():
		return false
	var rank := get_safehouse_upgrade_rank(upgrade_id)
	if rank >= int(def["max_rank"]):
		return false
	var cost := get_safehouse_upgrade_cost(upgrade_id)
	if meta_scrap < cost:
		return false
	meta_scrap -= cost
	camp_upgrades[upgrade_id] = rank + 1
	save_game()
	emit_signal("meta_scrap_updated", meta_scrap)
	emit_signal("gold_updated", total_gold, run_gold)
	return true

func get_quest_progress(npc_id: String) -> int:
	match npc_id:
		"vanguard_radio": return total_containers_searched
		"broadcast": return total_survivors_rescued
		"shelter": return total_barricades_built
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
				"vanguard_radio":
					total_gold += 40
					var ammo_type := ammo_type_for_weapon(str(get_operator_data()["starter_weapon"]))
					pending_start_ammo[ammo_type] = int(pending_start_ammo.get(ammo_type, 0)) + 6
					pending_start_bandages += 1
				"broadcast", "shelter":
					total_gold += 50
					pending_start_planks += 5
			save_game()
			emit_signal("gold_updated", total_gold, run_gold)
			return true
	return false

func save_game(force_now: bool = false) -> void:
	# Debounce synchronous ConfigFile + localStorage writes during live combat to prevent WebGL blast stalls.
	if not force_now and is_run_active and DisplayServer.get_name() != "headless":
		_save_dirty = true
		if _save_flush_timer <= 0.0:
			_save_flush_timer = 3.0
		return
	_save_dirty = false
	_save_flush_timer = 0.0
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "locale", locale)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("profile", "player_callsign", player_callsign)
	cfg.set_value("profile", "leaderboard_client_id", leaderboard_client_id)
	cfg.set_value("profile", "local_daily_scores", local_daily_scores)
	cfg.set_value("meta", "total_gold", total_gold)
	cfg.set_value("meta", "meta_scrap", meta_scrap)
	cfg.set_value("meta", "high_score", high_score)
	cfg.set_value("meta", "best_wave", best_wave)
	cfg.set_value("meta", "intro_seen", intro_seen)
	cfg.set_value("meta", "total_crates_broken", total_crates_broken)
	cfg.set_value("meta", "total_containers_searched", total_containers_searched)
	cfg.set_value("meta", "total_barricades_built", total_barricades_built)
	cfg.set_value("meta", "total_survivors_rescued", total_survivors_rescued)
	cfg.set_value("meta", "total_bims_thrown", total_bims_thrown)
	cfg.set_value("meta", "total_kills", total_kills)
	cfg.set_value("meta", "total_bounties_completed", total_bounties_completed)
	cfg.set_value("meta", "total_thermal_shocks", total_thermal_shocks)
	cfg.set_value("meta", "total_elites_slain", total_elites_slain)
	cfg.set_value("meta", "total_traps_triggered", total_traps_triggered)
	cfg.set_value("meta", "total_storms_survived", total_storms_survived)
	cfg.set_value("meta", "total_weapons_reforged", total_weapons_reforged)
	cfg.set_value("meta", "total_airdrops_opened", total_airdrops_opened)
	cfg.set_value("meta", "total_corrosive_kills", total_corrosive_kills)
	cfg.set_value("meta", "total_vehicles_detonated", total_vehicles_detonated)
	cfg.set_value("meta", "total_stomp_kills", total_stomp_kills)
	cfg.set_value("meta", "total_stealth_kills", total_stealth_kills)
	cfg.set_value("meta", "total_melee_kills", total_melee_kills)
	cfg.set_value("meta", "total_bandages_used", total_bandages_used)
	cfg.set_value("meta", "career_best_kill_streak", career_best_kill_streak)
	cfg.set_value("meta", "zombie_kills_by_kind", zombie_kills_by_kind)
	cfg.set_value("meta", "selected_operator", selected_operator)
	cfg.set_value("meta", "selected_district", selected_district)
	cfg.set_value("meta", "best_wave_by_district", best_wave_by_district)
	cfg.set_value("meta", "danger_level", danger_level)
	cfg.set_value("meta", "unlocked_intel_logs", unlocked_intel_logs)
	cfg.set_value("meta", "active_mutators", active_mutators)
	cfg.set_value("meta", "unlocked_medals", unlocked_medals)
	cfg.set_value("meta", "operator_stats", operator_stats)
	cfg.set_value("settings", "screen_shake_enabled", screen_shake_enabled)
	cfg.set_value("settings", "damage_numbers_enabled", damage_numbers_enabled)
	cfg.set_value("settings", "low_fx_mode", low_fx_mode)
	cfg.set_value("settings", "show_fps_counter", show_fps_counter)
	for k in meta_upgrades.keys():
		cfg.set_value("upgrades", k, meta_upgrades[k])
	for sk in camp_upgrades.keys():
		cfg.set_value("safehouse", sk, get_safehouse_upgrade_rank(sk))
	for qk in quest_claimed.keys():
		cfg.set_value("quests", qk, quest_claimed[qk])
	cfg.set_value("rewards", "pending_start_ammo", pending_start_ammo)
	cfg.set_value("rewards", "pending_start_bandages", pending_start_bandages)
	cfg.set_value("rewards", "pending_start_planks", pending_start_planks)
	cfg.save(SAVE_PATH)
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var payload := JSON.stringify({
			"locale": locale,
			"bgm_volume": bgm_volume,
			"sfx_volume": sfx_volume,
			"player_callsign": player_callsign,
			"leaderboard_client_id": leaderboard_client_id,
			"local_daily_scores": local_daily_scores,
			"total_gold": total_gold,
			"meta_scrap": meta_scrap,
			"high_score": high_score,
			"best_wave": best_wave,
			"intro_seen": intro_seen,
			"total_crates_broken": total_crates_broken,
			"total_containers_searched": total_containers_searched,
			"total_barricades_built": total_barricades_built,
			"total_survivors_rescued": total_survivors_rescued,
			"total_bims_thrown": total_bims_thrown,
			"total_kills": total_kills,
			"total_bounties_completed": total_bounties_completed,
			"total_thermal_shocks": total_thermal_shocks,
			"total_elites_slain": total_elites_slain,
			"total_traps_triggered": total_traps_triggered,
			"total_storms_survived": total_storms_survived,
			"total_weapons_reforged": total_weapons_reforged,
			"total_airdrops_opened": total_airdrops_opened,
			"total_corrosive_kills": total_corrosive_kills,
			"total_vehicles_detonated": total_vehicles_detonated,
			"total_stomp_kills": total_stomp_kills,
			"total_stealth_kills": total_stealth_kills,
			"total_melee_kills": total_melee_kills,
			"total_bandages_used": total_bandages_used,
			"career_best_kill_streak": career_best_kill_streak,
			"zombie_kills_by_kind": zombie_kills_by_kind,
			"selected_operator": selected_operator,
			"selected_district": selected_district,
			"best_wave_by_district": best_wave_by_district,
			"danger_level": danger_level,
			"unlocked_intel_logs": unlocked_intel_logs,
			"active_mutators": active_mutators,
			"unlocked_medals": unlocked_medals,
			"operator_stats": operator_stats,
			"screen_shake_enabled": screen_shake_enabled,
			"damage_numbers_enabled": damage_numbers_enabled,
			"low_fx_mode": low_fx_mode,
			"show_fps_counter": show_fps_counter,
			"meta_upgrades": meta_upgrades,
			"camp_upgrades": camp_upgrades,
			"quest_claimed": quest_claimed,
			"pending_start_ammo": pending_start_ammo,
			"pending_start_bandages": pending_start_bandages,
			"pending_start_planks": pending_start_planks
		}).replace("\\", "\\\\").replace("'", "\\'")
		JavaScriptBridge.eval("try { localStorage.setItem('z_survivor_save', '%s'); } catch(e) {}" % payload)

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
			var saved_text := str(JavaScriptBridge.eval("try { localStorage.getItem('z_survivor_save') || ''; } catch(e) { ''; }"))
			if not saved_text.is_empty():
				var parsed: Variant = JSON.parse_string(saved_text)
				if parsed is Dictionary:
					var saved: Dictionary = parsed
					locale = str(saved.get("locale", "en"))
					bgm_volume = clampf(float(saved.get("bgm_volume", 0.80)), 0.0, 1.0)
					sfx_volume = clampf(float(saved.get("sfx_volume", 0.90)), 0.0, 1.0)
					player_callsign = str(saved.get("player_callsign", ""))
					leaderboard_client_id = str(saved.get("leaderboard_client_id", ""))
					var saved_web_daily: Variant = saved.get("local_daily_scores", {})
					local_daily_scores = saved_web_daily if saved_web_daily is Dictionary else {}
					total_gold = int(saved.get("total_gold", 100))
					meta_scrap = maxi(0, int(saved.get("meta_scrap", 0)))
					high_score = int(saved.get("high_score", 0))
					best_wave = int(saved.get("best_wave", 0))
					intro_seen = bool(saved.get("intro_seen", false))
					total_crates_broken = int(saved.get("total_crates_broken", 0))
					total_containers_searched = int(saved.get("total_containers_searched", 0))
					total_barricades_built = int(saved.get("total_barricades_built", 0))
					total_survivors_rescued = int(saved.get("total_survivors_rescued", 0))
					total_bims_thrown = int(saved.get("total_bims_thrown", 0))
					total_kills = int(saved.get("total_kills", 0))
					total_bounties_completed = maxi(0, int(saved.get("total_bounties_completed", 0)))
					total_thermal_shocks = maxi(0, int(saved.get("total_thermal_shocks", 0)))
					total_elites_slain = maxi(0, int(saved.get("total_elites_slain", 0)))
					total_traps_triggered = maxi(0, int(saved.get("total_traps_triggered", 0)))
					total_storms_survived = maxi(0, int(saved.get("total_storms_survived", 0)))
					total_weapons_reforged = maxi(0, int(saved.get("total_weapons_reforged", 0)))
					total_airdrops_opened = maxi(0, int(saved.get("total_airdrops_opened", 0)))
					total_corrosive_kills = maxi(0, int(saved.get("total_corrosive_kills", 0)))
					total_vehicles_detonated = maxi(0, int(saved.get("total_vehicles_detonated", 0)))
					total_stomp_kills = maxi(0, int(saved.get("total_stomp_kills", 0)))
					total_stealth_kills = maxi(0, int(saved.get("total_stealth_kills", 0)))
					total_melee_kills = maxi(0, int(saved.get("total_melee_kills", 0)))
					total_bandages_used = maxi(0, int(saved.get("total_bandages_used", 0)))
					career_best_kill_streak = maxi(0, int(saved.get("career_best_kill_streak", 0)))
					var saved_zk: Variant = saved.get("zombie_kills_by_kind", {})
					if saved_zk is Dictionary:
						for zk_key in saved_zk.keys():
							zombie_kills_by_kind[str(zk_key)] = int(saved_zk[zk_key])
					selected_operator = str(saved.get("selected_operator", "swat"))
					if not OPERATORS.has(selected_operator):
						selected_operator = "swat"
					selected_district = str(saved.get("selected_district", "sector_7"))
					if not DISTRICTS.has(selected_district):
						selected_district = "sector_7"
					var saved_best_waves: Dictionary = saved.get("best_wave_by_district", {}) as Dictionary
					if saved_best_waves is Dictionary:
						for district_id in ["sector_7", "industrial_yard", "quarantine_lab"]:
							if saved_best_waves.has(district_id):
								best_wave_by_district[district_id] = int(saved_best_waves[district_id])
					danger_level = clampi(int(saved.get("danger_level", 0)), 0, 2)
					unlocked_intel_logs.clear()
					var saved_web_logs: Variant = saved.get("unlocked_intel_logs", [])
					if saved_web_logs is Array:
						for lid in saved_web_logs:
							var lid_s := str(lid)
							if not lid_s.is_empty() and not (lid_s in unlocked_intel_logs):
								unlocked_intel_logs.append(lid_s)
					active_mutators.clear()
					var saved_web_muts: Variant = saved.get("active_mutators", [])
					if saved_web_muts is Array:
						for mid in saved_web_muts:
							var mid_s := str(mid)
							if not mid_s.is_empty() and not (mid_s in active_mutators):
								active_mutators.append(mid_s)
					unlocked_medals.clear()
					var saved_web_medals: Variant = saved.get("unlocked_medals", [])
					if saved_web_medals is Array:
						for md_id in saved_web_medals:
							var md_s := str(md_id)
							if not md_s.is_empty() and not (md_s in unlocked_medals):
								unlocked_medals.append(md_s)
					_normalize_operator_stats(saved.get("operator_stats", null))
					screen_shake_enabled = bool(saved.get("screen_shake_enabled", true))
					damage_numbers_enabled = bool(saved.get("damage_numbers_enabled", true))
					low_fx_mode = bool(saved.get("low_fx_mode", false))
					show_fps_counter = bool(saved.get("show_fps_counter", false))
					for k in meta_upgrades.keys():
						meta_upgrades[k] = int(saved.get("meta_upgrades", {}).get(k, 0))
					var saved_camp: Dictionary = saved.get("camp_upgrades", {}) as Dictionary
					for entry in SAFEHOUSE_UPGRADES:
						var sk: String = str(entry["id"])
						camp_upgrades[sk] = clampi(int(saved_camp.get(sk, 0)), 0, int(entry["max_rank"]))
					for qk in quest_claimed.keys():
						quest_claimed[qk] = bool(saved.get("quest_claimed", {}).get(qk, false))
					var saved_web_pending_ammo: Variant = saved.get("pending_start_ammo", {})
					pending_start_ammo = saved_web_pending_ammo if saved_web_pending_ammo is Dictionary else {}
					pending_start_bandages = int(saved.get("pending_start_bandages", 0))
					pending_start_planks = int(saved.get("pending_start_planks", 0))
		return
	locale = str(cfg.get_value("meta", "locale", "en"))
	bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.80)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.90)), 0.0, 1.0)
	player_callsign = str(cfg.get_value("profile", "player_callsign", ""))
	leaderboard_client_id = str(cfg.get_value("profile", "leaderboard_client_id", ""))
	var saved_daily_cfg: Variant = cfg.get_value("profile", "local_daily_scores", {})
	local_daily_scores = saved_daily_cfg if saved_daily_cfg is Dictionary else {}
	total_gold = int(cfg.get_value("meta", "total_gold", 100))
	meta_scrap = maxi(0, int(cfg.get_value("meta", "meta_scrap", 0)))
	high_score = int(cfg.get_value("meta", "high_score", 0))
	best_wave = int(cfg.get_value("meta", "best_wave", 0))
	intro_seen = bool(cfg.get_value("meta", "intro_seen", false))
	total_crates_broken = int(cfg.get_value("meta", "total_crates_broken", 0))
	total_containers_searched = int(cfg.get_value("meta", "total_containers_searched", 0))
	total_barricades_built = int(cfg.get_value("meta", "total_barricades_built", 0))
	total_survivors_rescued = int(cfg.get_value("meta", "total_survivors_rescued", 0))
	total_bims_thrown = int(cfg.get_value("meta", "total_bims_thrown", 0))
	total_kills = int(cfg.get_value("meta", "total_kills", 0))
	total_bounties_completed = maxi(0, int(cfg.get_value("meta", "total_bounties_completed", 0)))
	total_thermal_shocks = maxi(0, int(cfg.get_value("meta", "total_thermal_shocks", 0)))
	total_elites_slain = maxi(0, int(cfg.get_value("meta", "total_elites_slain", 0)))
	total_traps_triggered = maxi(0, int(cfg.get_value("meta", "total_traps_triggered", 0)))
	total_storms_survived = maxi(0, int(cfg.get_value("meta", "total_storms_survived", 0)))
	total_weapons_reforged = maxi(0, int(cfg.get_value("meta", "total_weapons_reforged", 0)))
	total_airdrops_opened = maxi(0, int(cfg.get_value("meta", "total_airdrops_opened", 0)))
	total_corrosive_kills = maxi(0, int(cfg.get_value("meta", "total_corrosive_kills", 0)))
	total_vehicles_detonated = maxi(0, int(cfg.get_value("meta", "total_vehicles_detonated", 0)))
	total_stomp_kills = maxi(0, int(cfg.get_value("meta", "total_stomp_kills", 0)))
	total_stealth_kills = maxi(0, int(cfg.get_value("meta", "total_stealth_kills", 0)))
	total_melee_kills = maxi(0, int(cfg.get_value("meta", "total_melee_kills", 0)))
	total_bandages_used = maxi(0, int(cfg.get_value("meta", "total_bandages_used", 0)))
	career_best_kill_streak = maxi(0, int(cfg.get_value("meta", "career_best_kill_streak", 0)))
	var saved_zk_cfg: Variant = cfg.get_value("meta", "zombie_kills_by_kind", {})
	if saved_zk_cfg is Dictionary:
		for zk_key in saved_zk_cfg.keys():
			zombie_kills_by_kind[str(zk_key)] = int(saved_zk_cfg[zk_key])
	selected_operator = str(cfg.get_value("meta", "selected_operator", "swat"))
	if not OPERATORS.has(selected_operator):
		selected_operator = "swat"
	selected_district = str(cfg.get_value("meta", "selected_district", "sector_7"))
	if not DISTRICTS.has(selected_district):
		selected_district = "sector_7"
	var saved_best_waves: Variant = cfg.get_value("meta", "best_wave_by_district", {})
	if saved_best_waves is Dictionary:
		for district_id in ["sector_7", "industrial_yard", "quarantine_lab"]:
			best_wave_by_district[district_id] = int(saved_best_waves[district_id]) if saved_best_waves.has(district_id) else int(best_wave_by_district[district_id])
	danger_level = clampi(int(cfg.get_value("meta", "danger_level", 0)), 0, 2)
	unlocked_intel_logs.clear()
	var saved_logs: Variant = cfg.get_value("meta", "unlocked_intel_logs", [])
	if saved_logs is Array:
		for lid in saved_logs:
			var lid_s := str(lid)
			if not lid_s.is_empty() and not (lid_s in unlocked_intel_logs):
				unlocked_intel_logs.append(lid_s)
	active_mutators.clear()
	var saved_muts: Variant = cfg.get_value("meta", "active_mutators", [])
	if saved_muts is Array:
		for mid in saved_muts:
			var mid_s := str(mid)
			if not mid_s.is_empty() and not (mid_s in active_mutators):
				active_mutators.append(mid_s)
	unlocked_medals.clear()
	var saved_medals: Variant = cfg.get_value("meta", "unlocked_medals", [])
	if saved_medals is Array:
		for md_id in saved_medals:
			var md_s := str(md_id)
			if not md_s.is_empty() and not (md_s in unlocked_medals):
				unlocked_medals.append(md_s)
	_normalize_operator_stats(cfg.get_value("meta", "operator_stats", {}))
	screen_shake_enabled = bool(cfg.get_value("settings", "screen_shake_enabled", true))
	damage_numbers_enabled = bool(cfg.get_value("settings", "damage_numbers_enabled", true))
	low_fx_mode = bool(cfg.get_value("settings", "low_fx_mode", false))
	show_fps_counter = bool(cfg.get_value("settings", "show_fps_counter", false))
	meta_upgrades["ammo_scavenge"] = int(cfg.get_value("upgrades", "ammo_scavenge", cfg.get_value("upgrades", "damage", 0)))
	meta_upgrades["stamina"] = int(cfg.get_value("upgrades", "stamina", cfg.get_value("upgrades", "magnet", 0)))
	for k in ["hp", "speed", "armor", "greed"]:
		meta_upgrades[k] = int(cfg.get_value("upgrades", k, 0))
	for entry in SAFEHOUSE_UPGRADES:
		var sk: String = str(entry["id"])
		camp_upgrades[sk] = clampi(int(cfg.get_value("safehouse", sk, 0)), 0, int(entry["max_rank"]))
	for qk in quest_claimed.keys():
		quest_claimed[qk] = bool(cfg.get_value("quests", qk, false))
	var saved_pending_ammo: Variant = cfg.get_value("rewards", "pending_start_ammo", {})
	pending_start_ammo = saved_pending_ammo if saved_pending_ammo is Dictionary else {}
	pending_start_bandages = int(cfg.get_value("rewards", "pending_start_bandages", 0))
	pending_start_planks = int(cfg.get_value("rewards", "pending_start_planks", 0))
