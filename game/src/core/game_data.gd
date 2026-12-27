class_name GameData
extends RefCounted

static var classes: Array[Dictionary] = []
static var skills: Dictionary = {}  # id -> Dictionary
static var weapons: Dictionary = {} # id -> Dictionary
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	classes = _load_array("res://data/classes.json")
	for s in _load_array("res://data/skills.json"):
		skills[s["id"]] = s
	for w in _load_array("res://data/weapons.json"):
		weapons[w["id"]] = w


static func get_class_by_id(id: String) -> Dictionary:
	ensure_loaded()
	for c in classes:
		if c["id"] == id:
			return c
	return classes[0] if not classes.is_empty() else {}


static func _load_array(path: String) -> Array[Dictionary]:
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
