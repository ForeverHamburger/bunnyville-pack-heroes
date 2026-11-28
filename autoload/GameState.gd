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
