extends Node

## Global persistent save state and stat aggregator for Bunnyville Pack Heroes.

const SAVE_PATH := "user://save_v1.json"

var save_data: Dictionary = {}

func _ready() -> void:
	load_game()

func create_default_save() -> Dictionary:
	return {
		"version": 1,
		"gold": 50,
		"crystals": 4,
		"run_count": 0,
		"best_run_gold": 0,
		"total_kills": 0,
		"packs_opened": 0,
		"pity_legend": 0,
		"sound_enabled": true,
		"heroes": {
			"bunny_knight": { "unlocked": true, "stars": 1, "copies": 0 },
			"owl_mage": { "unlocked": false, "stars": 0, "copies": 0 },
			"fox_ranger": { "unlocked": false, "stars": 0, "copies": 0 },
			"red_panda": { "unlocked": false, "stars": 0, "copies": 0 },
			"cat_rogue": { "unlocked": false, "stars": 0, "copies": 0 },
			"lamb_oracle": { "unlocked": false, "stars": 0, "copies": 0 },
		},
		"talents": {},
	}

func load_game() -> void:
	var def_data := create_default_save()
	if not FileAccess.file_exists(SAVE_PATH):
		save_data = def_data
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		save_data = def_data
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		save_data = def_data
		return
	save_data = def_data.merged(parsed, true)
	if not save_data["heroes"].has("bunny_knight"):
		save_data["heroes"]["bunny_knight"] = { "unlocked": true, "stars": 1, "copies": 0 }

func save_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(save_data, "\t"))

func get_talent_level(talent_id: String) -> int:
	return int(save_data.get("talents", {}).get(talent_id, 0))

func get_unlocked_heroes() -> Array[String]:
	var out: Array[String] = []
	var heroes: Dictionary = save_data.get("heroes", {})
	for id in ["bunny_knight", "fox_ranger", "owl_mage", "cat_rogue", "red_panda", "lamb_oracle"]:
		if heroes.has(id) and bool(heroes[id].get("unlocked", false)):
			out.append(id)
	return out

func compute_stats() -> Dictionary:
	var core := get_talent_level("core_spark")
	var unlocked_count := maxi(1, get_unlocked_heroes().size())
	var dmg_mult := (1.0 + core * 0.18) * (1.0 + get_talent_level("dmg_1") * 0.20)
	dmg_mult *= 1.0 + float(unlocked_count - 1) * get_talent_level("squad_aura") * 0.12
	return {
		"run_duration": 20.0 + get_talent_level("time_1") * 3.0 + get_talent_level("time_2") * 4.0,
		"damage_mult": dmg_mult,
		"attack_speed_mult": 1.0 + get_talent_level("haste_1") * 0.14,
		"crit_chance": 0.12 + get_talent_level("crit_1") * 0.08,
		"crit_mult": 1.75 + get_talent_level("crit_1") * 0.15,
		"magnet_radius": 52.0 * (1.0 + get_talent_level("magnet_1") * 0.25),
		"magnet_pull_speed": 220.0 * (1.0 + get_talent_level("magnet_2") * 0.35),
		"gold_mult": (1.0 + core * 0.15) * (1.0 + get_talent_level("gold_1") * 0.22),
		"crystal_mult": 1.0 + get_talent_level("crystal_1") * 0.25,
		"mimic_chance": 0.36 + get_talent_level("mimic_rate") * 0.06,
	}

const STAR_THRESHOLDS := [0, 2, 4, 7, 12]
const MAX_STARS := 5

const HERO_DEFS := {
	"bunny_knight": { "idx": 0, "name": "白兔骑士", "rarity": "common", "skill": "晴空剑弧", "accent": Color("#5cc8ff") },
	"owl_mage":     { "idx": 1, "name": "猫头鹰法师", "rarity": "rare", "skill": "薄荷雷链", "accent": Color("#4de3c1") },
	"fox_ranger":   { "idx": 2, "name": "狐狸游侠", "rarity": "common", "skill": "霜花新星", "accent": Color("#5ce1ff") },
	"red_panda":    { "idx": 3, "name": "小熊猫炼金", "rarity": "epic", "skill": "暖阳火瓶", "accent": Color("#ff8a4c") },
	"cat_rogue":    { "idx": 4, "name": "香芋猫刺客", "rarity": "rare", "skill": "星屑飞刃", "accent": Color("#b48cff") },
	"lamb_oracle":  { "idx": 5, "name": "花冠小羊", "rarity": "legendary", "skill": "晨曦星柱", "accent": Color("#ffca4b") },
}

const PACK_DEFS := [
	{ "id": "meadow", "idx": 0, "name": "草地冒险包", "cost": 45, "accent": Color("#5fb353"), "weights": { "common": 60.0, "rare": 30.0, "epic": 8.5, "legendary": 1.5 } },
	{ "id": "dewdrop", "idx": 1, "name": "露珠樱花包", "cost": 120, "accent": Color("#4ea8de"), "weights": { "common": 25.0, "rare": 45.0, "epic": 23.0, "legendary": 7.0 } },
	{ "id": "sunlit", "idx": 2, "name": "晨曦兔冠包", "cost": 260, "accent": Color("#e89c1c"), "weights": { "common": 5.0, "rare": 27.0, "epic": 44.0, "legendary": 24.0 } },
]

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
	var w: Dictionary = pack["weights"]
	var total := float(w["common"]) + float(w["rare"]) + float(w["epic"]) + float(w["legendary"])
	var cards: Array[Dictionary] = []
	for i in range(3):
		var r := randf() * total
		var rarity := "common"
		if r < float(w["legendary"]):
			rarity = "legendary"
		elif r < float(w["legendary"]) + float(w["epic"]):
			rarity = "epic"
		elif r < float(w["legendary"]) + float(w["epic"]) + float(w["rare"]):
			rarity = "rare"
		if i == 2 and pack["id"] == "dewdrop" and rarity == "common":
			rarity = "rare"
		if i == 2 and pack["id"] == "sunlit" and (rarity == "common" or rarity == "rare"):
			rarity = "epic"
		var pool: Array[String] = []
		for hid in HERO_DEFS.keys():
			if HERO_DEFS[hid]["rarity"] == rarity:
				pool.append(hid)
		var picked: String = pool[randi() % pool.size()] if not pool.is_empty() else "bunny_knight"
		cards.append({ "hero_id": picked, "rarity": rarity, "shards": 1 })
	return cards

func apply_card_pull(hero_id: String, shards: int = 1) -> Dictionary:
	var heroes: Dictionary = save_data["heroes"]
	var prog: Dictionary = heroes[hero_id]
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
