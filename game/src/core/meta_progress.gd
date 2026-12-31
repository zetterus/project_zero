class_name MetaProgress
extends RefCounted

const SAVE_PATH := "user://meta_save.json"

const UPGRADES: Array[Dictionary] = [
	{
		"id": "medbay",
		"name": "Медблок хаба",
		"desc": "+10 стартового макс. HP за уровень",
		"cost": 30,
		"max_level": 3,
	},
	{
		"id": "black_market",
		"name": "Чёрный рынок",
		"desc": "+20 стартовых кредитов за уровень",
		"cost": 25,
		"max_level": 3,
	},
	{
		"id": "stim_pack",
		"name": "Контейнер стимов",
		"desc": "+1 стартовый мед-стим за уровень",
		"cost": 35,
		"max_level": 2,
	},
]

var meta_data: int = 0
var runs_played: int = 0
var runs_won: int = 0
var total_kills: int = 0
var best_time_sec: float = 0.0
var upgrade_levels: Dictionary = {
	"medbay": 0,
	"black_market": 0,
	"stim_pack": 0,
}


func _init() -> void:
	load_from_disk()


func get_upgrade_level(id: String) -> int:
	return int(upgrade_levels.get(id, 0))


func get_bonus_hp() -> int:
	return get_upgrade_level("medbay") * 10


func get_bonus_credits() -> int:
	return get_upgrade_level("black_market") * 20


func get_bonus_stims() -> int:
	return get_upgrade_level("stim_pack")


func get_upgrade_cost(id: String) -> int:
	for u in UPGRADES:
		if u["id"] == id:
			return int(u["cost"]) * (get_upgrade_level(id) + 1)
	return 999


func buy_upgrade(id: String) -> bool:
	for u in UPGRADES:
		if u["id"] != id:
			continue
		var lvl := get_upgrade_level(id)
		if lvl >= int(u["max_level"]):
			return false
		var cost := get_upgrade_cost(id)
		if meta_data < cost:
			return false
		meta_data -= cost
		upgrade_levels[id] = lvl + 1
		save_to_disk()
		return true
	return false


func record_run_result(summary: Dictionary) -> void:
	runs_played += 1
	var won := bool(summary.get("victory", false))
	if won:
		runs_won += 1
		var t_sec := float(summary.get("elapsed_sec", 0.0))
		if t_sec > 0.0 and (best_time_sec <= 0.0 or t_sec < best_time_sec):
			best_time_sec = t_sec
	total_kills += int(summary.get("kills", 0))
	meta_data += int(summary.get("meta_data_earned", 0))
	save_to_disk()


func save_to_disk() -> void:
	var data := {
		"meta_data": meta_data,
		"runs_played": runs_played,
		"runs_won": runs_won,
		"total_kills": total_kills,
		"best_time_sec": best_time_sec,
		"upgrade_levels": upgrade_levels,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))


func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	meta_data = int(d.get("meta_data", 0))
	runs_played = int(d.get("runs_played", 0))
	runs_won = int(d.get("runs_won", 0))
	total_kills = int(d.get("total_kills", 0))
	best_time_sec = float(d.get("best_time_sec", 0.0))
	if d.get("upgrade_levels") is Dictionary:
		var ul: Dictionary = d["upgrade_levels"]
		for k in ul.keys():
			upgrade_levels[str(k)] = int(ul[k])
