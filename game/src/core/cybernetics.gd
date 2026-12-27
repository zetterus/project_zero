class_name CyberneticsSystem
extends RefCounted

const SLOTS := ["HEAD", "EYES", "TORSO", "ARMS", "LEGS", "ORGANS"]
const SLOT_NAMES := {
	"HEAD": "Мозг / Нейросеть",
	"EYES": "Глаза / Оптика",
	"TORSO": "Торс / Каркас",
	"ARMS": "Руки",
	"LEGS": "Ноги",
	"ORGANS": "Внутренние органы",
}

var implant_catalog: Array[Dictionary] = []
var chip_catalog: Array[Dictionary] = []

var equipped: Dictionary = {} # slot -> implant instance dict (with "chips": Array[Dictionary])
var implant_inventory: Array[Dictionary] = []
var chip_inventory: Array[Dictionary] = []


func load_catalogs() -> void:
	implant_catalog = _load_json_array("res://data/implants.json")
	chip_catalog = _load_json_array("res://data/microchips.json")


func _load_json_array(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return result
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Array:
		for item in parsed:
			if item is Dictionary:
				result.append(item)
	return result


func reset_for_run(rng: RandomNumberGenerator) -> void:
	equipped.clear()
	implant_inventory.clear()
	chip_inventory.clear()
	for s in SLOTS:
		equipped[s] = null

	# Give starter implant + 1 microchip
	if not implant_catalog.is_empty():
		var starter := _make_implant_instance(implant_catalog[0])
		equipped[starter["slot"]] = starter
	if not chip_catalog.is_empty():
		chip_inventory.append(chip_catalog[rng.randi_range(0, chip_catalog.size() - 1)].duplicate(true))


func roll_random_loot(rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randf()
	if roll < 0.30:
		return {"kind": "STIM", "item": {"name": "Мед-стимулятор (+25 HP)"}}
	elif roll < 0.65 and not implant_catalog.is_empty():
		var tmpl := implant_catalog[rng.randi_range(0, implant_catalog.size() - 1)]
		return {"kind": "IMPLANT", "item": _make_implant_instance(tmpl)}
	elif not chip_catalog.is_empty():
		var chip := chip_catalog[rng.randi_range(0, chip_catalog.size() - 1)].duplicate(true)
		return {"kind": "CHIP", "item": chip}
	return {}


func _make_implant_instance(tmpl: Dictionary) -> Dictionary:
	var inst := tmpl.duplicate(true)
	inst["chips"] = []
	return inst


func equip_implant(inv_index: int) -> void:
	if inv_index < 0 or inv_index >= implant_inventory.size():
		return
	var imp: Dictionary = implant_inventory[inv_index]
	var slot: String = imp["slot"]
	var old: Variant = equipped.get(slot, null)
	implant_inventory.remove_at(inv_index)
	if old != null:
		implant_inventory.append(old)
	equipped[slot] = imp


func unequip_slot(slot: String) -> void:
	var old: Variant = equipped.get(slot, null)
	if old != null:
		equipped[slot] = null
		implant_inventory.append(old)


func socket_chip_into_slot(chip_index: int, slot: String) -> bool:
	if chip_index < 0 or chip_index >= chip_inventory.size():
		return false
	var imp: Variant = equipped.get(slot, null)
	if imp == null:
		return false
	var max_sockets: int = int(imp.get("sockets", 1))
	var chips: Array = imp["chips"]
	if chips.size() >= max_sockets:
		return false
	chips.append(chip_inventory[chip_index])
	chip_inventory.remove_at(chip_index)
	return true


func unsocket_chip_from_slot(slot: String, socket_idx: int) -> void:
	var imp: Variant = equipped.get(slot, null)
	if imp == null:
		return
	var chips: Array = imp["chips"]
	if socket_idx >= 0 and socket_idx < chips.size():
		chip_inventory.append(chips[socket_idx])
		chips.remove_at(socket_idx)


func get_total_stress() -> int:
	var total := 0
	for s in SLOTS:
		var imp: Variant = equipped.get(s, null)
		if imp != null:
			total += int(imp.get("stress", 0))
	return total


func get_total_mods() -> Dictionary:
	var totals := {
		"speed": 0,
		"melee_damage": 0,
		"ranged_damage": 0,
		"ranged_range": 0,
		"max_hp": 0,
		"armor": 0,
		"regen": 0,
	}
	for s in SLOTS:
		var imp: Variant = equipped.get(s, null)
		if imp == null:
			continue
		_accumulate_mods(totals, imp.get("mods", {}))
		for chip in imp.get("chips", []):
			_accumulate_mods(totals, chip.get("mods", {}))
	return totals


func _accumulate_mods(totals: Dictionary, mods: Dictionary) -> void:
	for k in mods.keys():
		totals[k] = int(totals.get(k, 0)) + int(mods[k])
