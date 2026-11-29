extends Node

## Complete data-driven progression, 6 woodland heroes, 3 packs, 25 constellation talents (incl. 6 Hero Mechanic Keystones), and persistent save.

signal state_changed

const SAVE_PATH := "user://save_v2.json"
const STAR_THRESHOLDS := [0, 2, 4, 7, 12]
const MAX_STARS := 5

const RARITY_THEMES := {
	"common":    { "label": "精良", "color": Color("#54994a"), "bg": Color("#f6edd8"), "border": Color("#79b86c"), "foil": 0.32 },
	"rare":      { "label": "稀有", "color": Color("#2a95d6"), "bg": Color("#e4f5ff"), "border": Color("#4cb8f5"), "foil": 0.68 },
	"epic":      { "label": "史诗", "color": Color("#d95b96"), "bg": Color("#ffeef5"), "border": Color("#eb7fb0"), "foil": 0.96 },
	"legendary": { "label": "传说", "color": Color("#d98b12"), "bg": Color("#fff7de"), "border": Color("#f0b132"), "foil": 1.25 },
}

const HERO_ORDER := ["bunny_knight", "fox_ranger", "owl_mage", "cat_rogue", "red_panda", "lamb_oracle"]

const HERO_DEFS := {
	"bunny_knight": {
		"idx": 0, "name": "白兔骑士", "title": "兔村小剑士", "rarity": "common",
		"skill": "晴空剑弧", "desc": "挥出大范围清透蓝白剑弧，斩飞周围敌群",
		"evolve": "2★ 放出穿透晴空剑波 · 4★ 双重十字斩",
		"dmg": 24.0, "cd": 0.74, "range": 148.0, "accent": Color("#5cc8ff"),
	},
	"fox_ranger": {
		"idx": 2, "name": "狐狸游侠", "title": "森绿射手", "rarity": "common",
		"skill": "霜花新星", "desc": "引爆薄荷冰花环，减速并冻结周围小怪",
		"evolve": "2★ 附带晶莹冰箭齐射 · 4★ 极寒六连箭",
		"dmg": 19.0, "cd": 1.10, "range": 185.0, "accent": Color("#5ce1ff"),
	},
	"owl_mage": {
		"idx": 1, "name": "猫头鹰法师", "title": "青风雷贤", "rarity": "rare",
		"skill": "薄荷雷链", "desc": "释放青白闪电在怪群间高速弹射",
		"evolve": "每升1★ 弹射+2次 · 3★ 双链并行雷击",
		"dmg": 23.0, "cd": 0.88, "range": 275.0, "accent": Color("#4de3c1"),
	},
	"cat_rogue": {
		"idx": 4, "name": "香芋猫刺客", "title": "轻风双刃", "rarity": "rare",
		"skill": "星屑飞刃", "desc": "投出高暴击自动追踪的亮银短匕连刺",
		"evolve": "自带+24%暴击 · 每升1★ 额外连发飞刃",
		"dmg": 21.0, "cd": 0.60, "range": 265.0, "accent": Color("#b48cff"),
	},
	"red_panda": {
		"idx": 3, "name": "小熊猫炼金", "title": "暖阳药师", "rarity": "epic",
		"skill": "暖阳火瓶", "desc": "抛掷烈阳烧瓶从天而降引发大范围火焰爆破",
		"evolve": "2★ 双瓶连爆 · 4★ 三重烈阳火雨",
		"dmg": 48.0, "cd": 1.42, "range": 310.0, "accent": Color("#ff8a4c"),
	},
	"lamb_oracle": {
		"idx": 5, "name": "花冠小羊", "title": "晨曦圣女", "rarity": "legendary",
		"skill": "晨曦星柱", "desc": "降下贯穿草地的蜜金光柱，永久提升魔晶掉率",
		"evolve": "自带魔晶爆率+25% · 2★双柱 · 4★三柱降临",
		"dmg": 64.0, "cd": 1.28, "range": 340.0, "accent": Color("#ffca4b"),
	},
}

const PACK_DEFS := [
	{
		"id": "meadow", "idx": 0, "name": "草地冒险包", "sub": "轻松起步·快速升星",
		"cost": 45, "accent": Color("#5cb85c"),
		"weights": { "common": 60.0, "rare": 30.0, "epic": 8.5, "legendary": 1.5 },
	},
	{
		"id": "dewdrop", "idx": 1, "name": "露珠樱花包", "sub": "蓝粉高爆·保底稀有",
		"cost": 120, "accent": Color("#4ea8de"),
		"weights": { "common": 25.0, "rare": 45.0, "epic": 23.0, "legendary": 7.0 },
	},
	{
		"id": "sunlit", "idx": 2, "name": "晨曦兔冠包", "sub": "蜜金盛宴·保底史诗",
		"cost": 260, "accent": Color("#e89c1c"),
		"weights": { "common": 5.0, "rare": 27.0, "epic": 44.0, "legendary": 24.0 },
	},
]

const TALENT_DEFS := [
	# CENTER CORE
	{ "id": "core_spark", "name": "晨曦星核", "icon": "★", "x": 0.0, "y": 0.0, "max": 3, "cost": 3, "mult": 1.9, "parents": [], "color": Color("#ffca4b"), "branch": "core", "is_keystone": false, "hero_id": "" },

	# NORTH: CHRONOS (时光星轨 + 狐狸游侠/猫头鹰法师 英雄机制觉醒)
	{ "id": "time_1", "name": "林间沙漏", "icon": "时", "x": -96.0, "y": -136.0, "max": 4, "cost": 5, "mult": 1.75, "parents": ["core_spark"], "color": Color("#5cc8ff"), "branch": "chronos", "is_keystone": false, "hero_id": "" },
	{ "id": "haste_1", "name": "微风符文", "icon": "风", "x": 96.0, "y": -136.0, "max": 5, "cost": 5, "mult": 1.7, "parents": ["core_spark"], "color": Color("#5cc8ff"), "branch": "chronos", "is_keystone": false, "hero_id": "" },
	{ "id": "mech_fox_shatter", "name": "极霜碎裂弹", "icon": "霜", "x": -204.0, "y": -252.0, "max": 1, "cost": 12, "mult": 1.0, "parents": ["time_1"], "color": Color("#5ce1ff"), "branch": "chronos", "is_keystone": true, "hero_id": "fox_ranger" },
	{ "id": "time_2", "name": "晴空延展", "icon": "延", "x": -74.0, "y": -302.0, "max": 3, "cost": 14, "mult": 1.9, "parents": ["time_1"], "color": Color("#38bdf8"), "branch": "chronos", "is_keystone": false, "hero_id": "" },
	{ "id": "frenzy", "name": "连斩欢跃", "icon": "连", "x": 74.0, "y": -302.0, "max": 4, "cost": 12, "mult": 1.85, "parents": ["haste_1"], "color": Color("#38bdf8"), "branch": "chronos", "is_keystone": false, "hero_id": "" },
	{ "id": "mech_owl_overload", "name": "雷暴过载域", "icon": "雷", "x": 204.0, "y": -252.0, "max": 1, "cost": 16, "mult": 1.0, "parents": ["haste_1"], "color": Color("#4de3c1"), "branch": "chronos", "is_keystone": true, "hero_id": "owl_mage" },

	# EAST: WAR (战意星轨 + 白兔骑士/小熊猫炼金 英雄机制觉醒)
	{ "id": "dmg_1", "name": "淬光锋芒", "icon": "锋", "x": 156.0, "y": 0.0, "max": 5, "cost": 4, "mult": 1.65, "parents": ["core_spark"], "color": Color("#ff7b5c"), "branch": "war", "is_keystone": false, "hero_id": "" },
	{ "id": "mech_bunny_whirl", "name": "回旋晴空斩", "icon": "旋", "x": 292.0, "y": -126.0, "max": 1, "cost": 10, "mult": 1.0, "parents": ["dmg_1"], "color": Color("#5cc8ff"), "branch": "war", "is_keystone": true, "hero_id": "bunny_knight" },
	{ "id": "crit_1", "name": "敏锐直觉", "icon": "暴", "x": 318.0, "y": 0.0, "max": 5, "cost": 8, "mult": 1.75, "parents": ["dmg_1"], "color": Color("#ff7b5c"), "branch": "war", "is_keystone": false, "hero_id": "" },
	{ "id": "crit_splash", "name": "暴击星爆", "icon": "爆", "x": 292.0, "y": 126.0, "max": 4, "cost": 12, "mult": 1.9, "parents": ["dmg_1"], "color": Color("#f06565"), "branch": "war", "is_keystone": false, "hero_id": "" },
	{ "id": "starfall", "name": "开局星陨", "icon": "陨", "x": 462.0, "y": -64.0, "max": 3, "cost": 18, "mult": 2.1, "parents": ["crit_1", "mech_bunny_whirl"], "color": Color("#ff9f1c"), "branch": "war", "is_keystone": false, "hero_id": "" },
	{ "id": "mech_panda_lava", "name": "烈阳熔岩池", "icon": "熔", "x": 462.0, "y": 92.0, "max": 1, "cost": 20, "mult": 1.0, "parents": ["crit_splash"], "color": Color("#ff8a4c"), "branch": "war", "is_keystone": true, "hero_id": "red_panda" },

	# SOUTH: GREED (财富星轨 + 花冠小羊 英雄机制觉醒)
	{ "id": "magnet_1", "name": "蒲公英磁核", "icon": "磁", "x": -96.0, "y": 138.0, "max": 5, "cost": 4, "mult": 1.65, "parents": ["core_spark"], "color": Color("#ffca4b"), "branch": "greed", "is_keystone": false, "hero_id": "" },
	{ "id": "gold_1", "name": "丰收金币", "icon": "金", "x": 96.0, "y": 138.0, "max": 5, "cost": 5, "mult": 1.7, "parents": ["core_spark"], "color": Color("#ffca4b"), "branch": "greed", "is_keystone": false, "hero_id": "" },
	{ "id": "crystal_1", "name": "露珠共鸣", "icon": "晶", "x": -192.0, "y": 268.0, "max": 5, "cost": 8, "mult": 1.75, "parents": ["magnet_1"], "color": Color("#4ec5ff"), "branch": "greed", "is_keystone": false, "hero_id": "" },
	{ "id": "mimic_rate", "name": "宝箱嗅觉", "icon": "箱", "x": 0.0, "y": 268.0, "max": 4, "cost": 11, "mult": 1.85, "parents": ["magnet_1", "gold_1"], "color": Color("#f0b132"), "branch": "greed", "is_keystone": false, "hero_id": "" },
	{ "id": "magnet_2", "name": "旋风引力", "icon": "引", "x": 192.0, "y": 268.0, "max": 3, "cost": 15, "mult": 1.95, "parents": ["gold_1"], "color": Color("#f5b83d"), "branch": "greed", "is_keystone": false, "hero_id": "" },
	{ "id": "mech_lamb_nova", "name": "圣光星陨阵", "icon": "圣", "x": 0.0, "y": 408.0, "max": 1, "cost": 24, "mult": 1.0, "parents": ["mimic_rate"], "color": Color("#ffca4b"), "branch": "greed", "is_keystone": true, "hero_id": "lamb_oracle" },

	# WEST: FORTUNE (星运星轨 + 香芋猫刺客 英雄机制觉醒)
	{ "id": "luck_1", "name": "幸运四叶草", "icon": "运", "x": -156.0, "y": 0.0, "max": 5, "cost": 6, "mult": 1.75, "parents": ["core_spark"], "color": Color("#eb7fb0"), "branch": "fortune", "is_keystone": false, "hero_id": "" },
	{ "id": "squad_aura", "name": "伙伴羁绊", "icon": "羁", "x": -296.0, "y": -126.0, "max": 4, "cost": 10, "mult": 1.85, "parents": ["luck_1"], "color": Color("#ff8fb1"), "branch": "fortune", "is_keystone": false, "hero_id": "" },
	{ "id": "mech_cat_phantom", "name": "影分身连刺", "icon": "影", "x": -318.0, "y": 0.0, "max": 1, "cost": 16, "mult": 1.0, "parents": ["luck_1"], "color": Color("#b48cff"), "branch": "fortune", "is_keystone": true, "hero_id": "cat_rogue" },
	{ "id": "discount", "name": "兔村会员卡", "icon": "折", "x": -296.0, "y": 126.0, "max": 4, "cost": 9, "mult": 1.85, "parents": ["luck_1"], "color": Color("#c084fc"), "branch": "fortune", "is_keystone": false, "hero_id": "" },
	{ "id": "legend_pity", "name": "晨曦天命", "icon": "命", "x": -462.0, "y": -78.0, "max": 3, "cost": 20, "mult": 2.1, "parents": ["squad_aura"], "color": Color("#ffca4b"), "branch": "fortune", "is_keystone": false, "hero_id": "" },
	{ "id": "bonus_card", "name": "命运回响", "icon": "双", "x": -462.0, "y": 78.0, "max": 3, "cost": 16, "mult": 2.0, "parents": ["discount"], "color": Color("#d966c4"), "branch": "fortune", "is_keystone": false, "hero_id": "" },
]

var save_data: Dictionary = {}
var talent_map: Dictionary = {}
var selected_stage_idx: int = 0

func _ready() -> void:
	for t in TALENT_DEFS:
		talent_map[t["id"]] = t
	load_game()

func create_default_save() -> Dictionary:
	var heroes := {}
	for id in HERO_ORDER:
		heroes[id] = { "unlocked": id == "bunny_knight", "stars": 1 if id == "bunny_knight" else 0, "copies": 0 }
	var talents := {}
	for t in TALENT_DEFS:
		talents[t["id"]] = 0
	return {
		"version": 2,
		"gold": 50,
		"crystals": 5,
		"run_count": 0,
		"best_run_gold": 0,
		"total_kills": 0,
		"packs_opened": 0,
		"pity_legend": 0,
		"sound_enabled": true,
		"heroes": heroes,
		"talents": talents,
	}

func load_game() -> void:
	var def_data := create_default_save()
	if not FileAccess.file_exists(SAVE_PATH):
		save_data = def_data
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		save_data = def_data
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		save_data = def_data
		return
	save_data = def_data.merged(parsed, true)
	if not save_data.has("heroes") or typeof(save_data["heroes"]) != TYPE_DICTIONARY:
		save_data["heroes"] = {}
	for id in HERO_ORDER:
		if not save_data["heroes"].has(id):
			save_data["heroes"][id] = { "unlocked": id == "bunny_knight", "stars": 1 if id == "bunny_knight" else 0, "copies": 0 }
	if not bool(save_data["heroes"]["bunny_knight"]["unlocked"]):
		save_data["heroes"]["bunny_knight"]["unlocked"] = true
		save_data["heroes"]["bunny_knight"]["stars"] = 1
	if not save_data.has("talents") or typeof(save_data["talents"]) != TYPE_DICTIONARY:
		save_data["talents"] = {}
	for t in TALENT_DEFS:
		var tid: String = String(t["id"])
		if not save_data["talents"].has(tid):
			save_data["talents"][tid] = 0

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(save_data, "\t"))
	state_changed.emit()

func reset_save() -> void:
	save_data = create_default_save()
	save_game()

func grant_demo_boost() -> void:
	save_data["gold"] = int(save_data["gold"]) + 500
	save_data["crystals"] = int(save_data["crystals"]) + 60
	save_game()

func get_talent_level(tid: String) -> int:
	return int(save_data.get("talents", {}).get(tid, 0))

func has_mechanic(tid: String) -> bool:
	return get_talent_level(tid) > 0

func get_mechanic_level(tid: String) -> int:
	return get_talent_level(tid)

func is_keystone_talent(tid: String) -> bool:
	if not talent_map.has(tid):
		return false
	var t: Dictionary = talent_map[tid]
	return bool(t.get("is_keystone", false))

func get_unlocked_mechanics() -> Array[String]:
	var out: Array[String] = []
	for t in TALENT_DEFS:
		var tid: String = String(t["id"])
		if bool(t.get("is_keystone", false)) and has_mechanic(tid):
			out.append(tid)
	return out

func get_talent_cost(tid: String) -> int:
	var t: Dictionary = talent_map[tid]
	var lv := get_talent_level(tid)
	return maxi(1, int(floor(float(t["cost"]) * pow(float(t["mult"]), float(lv)))))

func get_talent_desc(tid: String, lv: int) -> String:
	match tid:
		"core_spark": return "全队伤害 +%d%%，金币收益 +%d%%" % [lv * 18, lv * 15]
		"time_1": return "每局草地爽刷时长 +%d 秒" % [lv * 3]
		"haste_1": return "全队技能攻速 +%d%%" % [lv * 14]
		"time_2": return "额外延长局时 +%d 秒，后期刷怪更密集" % [lv * 4]
		"frenzy": return "每 10 连击额外 +%d%% 攻速（上限60%%）" % [lv * 5]
		"dmg_1": return "全队基础技能伤害 +%d%%" % [lv * 20]
		"crit_1": return "暴击率 +%d%%，暴击倍率 +%d%%" % [lv * 8, lv * 15]
		"crit_splash": return "暴击触发范围溅射，造成 %d%% 冲击波伤害" % [lv * 35]
		"starfall": return "开局自动降下 %d 颗烈阳星陨清场" % [lv * 3]
		"magnet_1": return "蒲公英磁铁吸取范围 +%d%%" % [lv * 25]
		"gold_1": return "所有金币掉落收益 +%d%%" % [lv * 22]
		"crystal_1": return "露珠魔晶掉率与产量 +%d%%" % [lv * 25]
		"mimic_rate": return "眨眼宝箱怪出现率 +%d%%，击破收益 +%d%%" % [lv * 6, lv * 25]
		"magnet_2": return "磁吸速度 +%d%%，小怪额外多爆 +%d 金币" % [lv * 35, lv]
		"luck_1": return "卡包稀有/史诗/传说出货率 +%d%%" % [lv * 18]
		"discount": return "所有卡包金币售价 -%d%%" % [lv * 7]
		"squad_aura": return "每多解锁 1 位伙伴，全队总伤害 +%d%%" % [lv * 12]
		"bonus_card": return "翻卡有 %d%% 概率获得双倍伙伴碎片" % [lv * 15]
		"legend_pity": return "传说金卡出货权重额外 +%d%%" % [lv * 35]
		"mech_bunny_whirl": return "【白兔骑士机制觉醒】晴空剑弧进化为 360° 旋风斩，并额外射出穿透回旋剑气（往返双段斩击）！"
		"mech_fox_shatter": return "【狐狸游侠机制觉醒】霜花新星命中的敌人引爆 4 枚追踪冰晶碎片，冰裂追击并减速敌群！"
		"mech_owl_overload": return "【猫头鹰法师机制觉醒】薄荷雷链末端降下落雷电环，范围麻痹控场并追加高额雷暴过载！"
		"mech_cat_phantom": return "【香芋猫刺客机制觉醒】星屑飞刃暴击时召唤像素影分身瞬移至目标身侧补刀连刺！"
		"mech_panda_lava": return "【小熊猫炼金机制觉醒】暖阳火瓶落地留下持续 3 秒的像素熔岩域，持续灼烧踏入敌群！"
		"mech_lamb_nova": return "【花冠小羊机制觉醒】晨曦星柱降临时触发全图磁吸脉冲，并赋予全队 2.5 秒圣光极速狂热！"
	return ""

func is_talent_unlocked(tid: String) -> bool:
	var t: Dictionary = talent_map[tid]
	var parents: Array = t["parents"]
	if parents.is_empty():
		return true
	for pid in parents:
		if get_talent_level(String(pid)) > 0:
			return true
	return false

func can_upgrade_talent(tid: String) -> bool:
	var t: Dictionary = talent_map[tid]
	var lv := get_talent_level(tid)
	if lv >= int(t["max"]):
		return false
	if not is_talent_unlocked(tid):
		return false
	return int(save_data["crystals"]) >= get_talent_cost(tid)

func upgrade_talent(tid: String) -> bool:
	if not can_upgrade_talent(tid):
		return false
	save_data["crystals"] = int(save_data["crystals"]) - get_talent_cost(tid)
	save_data["talents"][tid] = get_talent_level(tid) + 1
	save_game()
	return true

func can_afford_any_talent() -> bool:
	for t in TALENT_DEFS:
		if can_upgrade_talent(String(t["id"])):
			return true
	return false

func get_unlocked_heroes() -> Array[String]:
	var out: Array[String] = []
	for id in HERO_ORDER:
		if bool(save_data["heroes"][id]["unlocked"]):
			out.append(id)
	return out

func get_hero_star_dmg_mult(stars: int) -> float:
	return pow(1.52, float(maxi(0, stars - 1)))

func get_hero_star_cd_mult(stars: int) -> float:
	return pow(0.90, float(maxi(0, stars - 1)))

func compute_stats() -> Dictionary:
	var core := get_talent_level("core_spark")
	var unlocked_count := maxi(1, get_unlocked_heroes().size())
	var dmg_mult := (1.0 + core * 0.18) * (1.0 + get_talent_level("dmg_1") * 0.20)
	dmg_mult *= 1.0 + float(unlocked_count - 1) * get_talent_level("squad_aura") * 0.12
	var lamb_prog: Dictionary = save_data["heroes"]["lamb_oracle"]
	var lamb_crystal := (0.25 + float(maxi(0, int(lamb_prog["stars"]) - 1)) * 0.12) if bool(lamb_prog["unlocked"]) else 0.0
	return {
		"run_duration": 20.0 + get_talent_level("time_1") * 3.0 + get_talent_level("time_2") * 4.0,
		"damage_mult": dmg_mult,
		"attack_speed_mult": 1.0 + get_talent_level("haste_1") * 0.14,
		"frenzy_per_10": get_talent_level("frenzy") * 0.05,
		"crit_chance": 0.12 + get_talent_level("crit_1") * 0.08,
		"crit_mult": 1.75 + get_talent_level("crit_1") * 0.15,
		"crit_splash": get_talent_level("crit_splash") * 0.35,
		"starfall_count": get_talent_level("starfall") * 3,
		"magnet_radius": 96.0 * (1.0 + get_talent_level("magnet_1") * 0.25),
		"magnet_pull_speed": 430.0 * (1.0 + get_talent_level("magnet_2") * 0.35),
		"gold_mult": (1.0 + core * 0.15) * (1.0 + get_talent_level("gold_1") * 0.22),
		"extra_flat_gold": get_talent_level("magnet_2"),
		"crystal_mult": 1.0 + get_talent_level("crystal_1") * 0.25 + lamb_crystal,
		"mimic_chance": 0.36 + get_talent_level("mimic_rate") * 0.06,
		"mimic_reward_mult": 1.0 + get_talent_level("mimic_rate") * 0.25,
		"luck_boost": get_talent_level("luck_1") * 0.18,
		"legend_weight_boost": get_talent_level("legend_pity") * 0.35,
		"pack_discount": minf(0.35, get_talent_level("discount") * 0.07),
		"bonus_shard_chance": get_talent_level("bonus_card") * 0.15,
	}

func get_effective_pack_cost(pack_index: int) -> int:
	var pack: Dictionary = PACK_DEFS[clampi(pack_index, 0, PACK_DEFS.size() - 1)]
	var st := compute_stats()
	return maxi(10, int(round(float(pack["cost"]) * (1.0 - float(st["pack_discount"])))))

func can_afford_any_pack() -> bool:
	return int(save_data["gold"]) >= get_effective_pack_cost(0)

func get_effective_pack_odds(pack_index: int) -> Dictionary:
	var pack: Dictionary = PACK_DEFS[clampi(pack_index, 0, PACK_DEFS.size() - 1)]
	var st := compute_stats()
	var w: Dictionary = pack["weights"].duplicate()
	w["rare"] = float(w["rare"]) * (1.0 + float(st["luck_boost"]) * 0.5)
	w["epic"] = float(w["epic"]) * (1.0 + float(st["luck_boost"]))
	w["legendary"] = float(w["legendary"]) * (1.0 + float(st["luck_boost"]) * 1.15 + float(st["legend_weight_boost"]))
	if int(save_data["pity_legend"]) >= 10:
		w["legendary"] = float(w["legendary"]) + float(int(save_data["pity_legend"]) - 9) * 6.0
	var total := float(w["common"]) + float(w["rare"]) + float(w["epic"]) + float(w["legendary"])
	return {
		"common": float(w["common"]) / total * 100.0,
		"rare": float(w["rare"]) / total * 100.0,
		"epic": float(w["epic"]) / total * 100.0,
		"legendary": float(w["legendary"]) / total * 100.0,
	}

func record_run_result(gold_earned: int, crystals_earned: int, kills: int) -> bool:
	save_data["gold"] = int(save_data["gold"]) + gold_earned
	save_data["crystals"] = int(save_data["crystals"]) + crystals_earned
	save_data["run_count"] = int(save_data["run_count"]) + 1
	save_data["total_kills"] = int(save_data["total_kills"]) + kills
	var is_new_best := gold_earned > int(save_data["best_run_gold"])
	if is_new_best:
		save_data["best_run_gold"] = gold_earned
	save_game()
	return is_new_best

func roll_pack_cards(pack_index: int) -> Array[Dictionary]:
	var pack: Dictionary = PACK_DEFS[clampi(pack_index, 0, PACK_DEFS.size() - 1)]
	var odds := get_effective_pack_odds(pack_index)
	var st := compute_stats()
	var cards: Array[Dictionary] = []
	for i in range(3):
		var r := randf() * 100.0
		var rarity := "common"
		if r < float(odds["legendary"]):
			rarity = "legendary"
		elif r < float(odds["legendary"]) + float(odds["epic"]):
			rarity = "epic"
		elif r < float(odds["legendary"]) + float(odds["epic"]) + float(odds["rare"]):
			rarity = "rare"
		if i == 2 and pack["id"] == "dewdrop" and rarity == "common":
			rarity = "rare"
		if i == 2 and pack["id"] == "sunlit" and (rarity == "common" or rarity == "rare"):
			rarity = "epic"
		if rarity == "legendary":
			save_data["pity_legend"] = 0
		else:
			save_data["pity_legend"] = int(save_data["pity_legend"]) + 1
		var pool: Array[String] = []
		for hid in HERO_ORDER:
			if HERO_DEFS[hid]["rarity"] == rarity:
				pool.append(hid)
		var picked: String = pool[randi() % pool.size()] if not pool.is_empty() else "bunny_knight"
		var doubled := randf() < float(st["bonus_shard_chance"])
		cards.append({ "hero_id": picked, "rarity": rarity, "shards": 2 if doubled else 1, "doubled": doubled })
	save_game()
	return cards

func apply_card_pull(hero_id: String, shards: int = 1) -> Dictionary:
	var prog: Dictionary = save_data["heroes"][hero_id]
	var is_new := false
	var star_ups := 0
	if not bool(prog["unlocked"]):
		prog["unlocked"] = true
		prog["stars"] = 1
		prog["copies"] = maxi(0, shards - 1)
		is_new = true
	else:
		prog["copies"] = int(prog["copies"]) + shards
	while int(prog["stars"]) < MAX_STARS:
		var need: int = STAR_THRESHOLDS[int(prog["stars"])]
		if int(prog["copies"]) >= need:
			prog["copies"] = int(prog["copies"]) - need
			prog["stars"] = int(prog["stars"]) + 1
			star_ups += 1
		else:
			break
	var next_need: int = STAR_THRESHOLDS[int(prog["stars"])] if int(prog["stars"]) < MAX_STARS else 0
	save_game()
	return {
		"is_new": is_new,
		"star_ups": star_ups,
		"stars": int(prog["stars"]),
		"copies": int(prog["copies"]),
		"needed": next_need,
	}

func preview_pack_pulls(pulls: Array[Dictionary]) -> Array[Dictionary]:
	# Pure simulation on a copy of hero progress so 3D cards can be pre-built & shader-warmed before tear!
	var sim_heroes: Dictionary = save_data["heroes"].duplicate(true)
	var results: Array[Dictionary] = []
	for pull in pulls:
		var hid: String = String(pull["hero_id"])
		var shards: int = int(pull["shards"])
		var prog: Dictionary = sim_heroes[hid]
		var is_new := false
		var star_ups := 0
		if not bool(prog["unlocked"]):
			prog["unlocked"] = true
			prog["stars"] = 1
			prog["copies"] = maxi(0, shards - 1)
			is_new = true
		else:
			prog["copies"] = int(prog["copies"]) + shards
		while int(prog["stars"]) < MAX_STARS:
			var need: int = STAR_THRESHOLDS[int(prog["stars"])]
			if int(prog["copies"]) >= need:
				prog["copies"] = int(prog["copies"]) - need
				prog["stars"] = int(prog["stars"]) + 1
				star_ups += 1
			else:
				break
		var next_need: int = STAR_THRESHOLDS[int(prog["stars"])] if int(prog["stars"]) < MAX_STARS else 0
		results.append({
			"is_new": is_new,
			"star_ups": star_ups,
			"stars": int(prog["stars"]),
			"copies": int(prog["copies"]),
			"needed": next_need,
		})
	return results

func apply_pack_pulls(pulls: Array[Dictionary]) -> Array[Dictionary]:
	# Batched commit: applies all 3 pulls and calls save_game() ONCE!
	var results: Array[Dictionary] = []
	for pull in pulls:
		var hid: String = String(pull["hero_id"])
		var shards: int = int(pull["shards"])
		var prog: Dictionary = save_data["heroes"][hid]
		var is_new := false
		var star_ups := 0
		if not bool(prog["unlocked"]):
			prog["unlocked"] = true
			prog["stars"] = 1
			prog["copies"] = maxi(0, shards - 1)
			is_new = true
		else:
			prog["copies"] = int(prog["copies"]) + shards
		while int(prog["stars"]) < MAX_STARS:
			var need: int = STAR_THRESHOLDS[int(prog["stars"])]
			if int(prog["copies"]) >= need:
				prog["copies"] = int(prog["copies"]) - need
				prog["stars"] = int(prog["stars"]) + 1
				star_ups += 1
			else:
				break
		var next_need: int = STAR_THRESHOLDS[int(prog["stars"])] if int(prog["stars"]) < MAX_STARS else 0
		results.append({
			"is_new": is_new,
			"star_ups": star_ups,
			"stars": int(prog["stars"]),
			"copies": int(prog["copies"]),
			"needed": next_need,
		})
	save_game()
	return results
