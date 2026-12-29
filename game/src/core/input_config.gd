class_name InputConfig
extends RefCounted

const SAVE_PATH := "user://input_config.json"

const PRESET_NUMPAD_MOVE := "numpad_move"
const PRESET_WASD_MOVE := "wasd_move"

# Display order & Russian labels for rebind UI
const ACTIONS: Array[Dictionary] = [
	{"id": "move_n", "label": "Вверх (N)"},
	{"id": "move_s", "label": "Вниз (S)"},
	{"id": "move_w", "label": "Влево (W)"},
	{"id": "move_e", "label": "Вправо (E)"},
	{"id": "move_nw", "label": "Влево-вверх (NW)"},
	{"id": "move_ne", "label": "Вправо-вверх (NE)"},
	{"id": "move_sw", "label": "Влево-низ (SW)"},
	{"id": "move_se", "label": "Вправо-вниз (SE)"},
	{"id": "wait", "label": "Пропуск хода"},
	{"id": "skill_1", "label": "Навык 1"},
	{"id": "skill_2", "label": "Навык 2"},
	{"id": "stim", "label": "Мед-стимулятор"},
	{"id": "target", "label": "Выбор цели"},
	{"id": "fire", "label": "Выстрел"},
	{"id": "hack", "label": "Взлом турели"},
	{"id": "implants", "label": "Кибер-док / Импланты"},
	{"id": "class_select", "label": "Смена класса / Рестарт"},
]

const MOVE_DIRS := {
	"move_n": Vector2i(-1, -1),
	"move_s": Vector2i(1, 1),
	"move_w": Vector2i(-1, 1),
	"move_e": Vector2i(1, -1),
	"move_nw": Vector2i(-1, 0),
	"move_ne": Vector2i(0, -1),
	"move_sw": Vector2i(0, 1),
	"move_se": Vector2i(1, 0),
}

var active_preset: String = PRESET_NUMPAD_MOVE
# action_id -> Array[int] (canonical Key values)
var bindings: Dictionary = {}


func _init() -> void:
	apply_preset(PRESET_NUMPAD_MOVE, false)
	load_from_disk()


func apply_preset(preset_id: String, save: bool = true) -> void:
	active_preset = preset_id
	if preset_id == PRESET_WASD_MOVE:
		# Layout 2: WASD/QEZC (W/X/A/D + Q/E/Z/C) move, skills on Numpad 1/2
		bindings = {
			"move_n": [KEY_W, KEY_UP],
			"move_s": [KEY_X, KEY_DOWN],
			"move_w": [KEY_A, KEY_LEFT],
			"move_e": [KEY_D, KEY_RIGHT],
			"move_nw": [KEY_Q],
			"move_ne": [KEY_E],
			"move_sw": [KEY_Z],
			"move_se": [KEY_C],
			"wait": [KEY_SPACE, KEY_0, KEY_KP_0],
			"skill_1": [KEY_KP_1],
			"skill_2": [KEY_KP_2],
			"stim": [KEY_H],
			"target": [KEY_TAB],
			"fire": [KEY_F, KEY_ENTER, KEY_KP_ENTER],
			"hack": [KEY_V],
			"implants": [KEY_I],
			"class_select": [KEY_R],
		}
	else:
		# Layout 1: Numpad 12346789 move, skills on top-row left-side 1/2
		bindings = {
			"move_n": [KEY_KP_8, KEY_UP],
			"move_s": [KEY_KP_2, KEY_DOWN],
			"move_w": [KEY_KP_4, KEY_LEFT],
			"move_e": [KEY_KP_6, KEY_RIGHT],
			"move_nw": [KEY_KP_7],
			"move_ne": [KEY_KP_9],
			"move_sw": [KEY_KP_1],
			"move_se": [KEY_KP_3],
			"wait": [KEY_KP_0, KEY_0, KEY_SPACE],
			"skill_1": [KEY_1],
			"skill_2": [KEY_2],
			"stim": [KEY_H],
			"target": [KEY_TAB],
			"fire": [KEY_F, KEY_ENTER, KEY_KP_ENTER],
			"hack": [KEY_V],
			"implants": [KEY_I],
			"class_select": [KEY_R],
		}
	if save:
		save_to_disk()


func set_primary_key(action_id: String, key: int) -> void:
	# Remove this key from other actions to avoid silent conflicts
	for other_id in bindings.keys():
		if other_id == action_id:
			continue
		var arr: Array = bindings[other_id]
		if arr.has(key):
			arr.erase(key)
	bindings[action_id] = [key]
	active_preset = "custom"
	save_to_disk()


func get_action_for_key(key: int) -> String:
	for action_id in bindings.keys():
		var arr: Array = bindings[action_id]
		if arr.has(key):
			return str(action_id)
	return ""


func get_primary_key_label(action_id: String) -> String:
	var arr: Array = bindings.get(action_id, [])
	if arr.is_empty():
		return "—"
	return key_to_label(int(arr[0]))


func get_all_keys_label(action_id: String) -> String:
	var arr: Array = bindings.get(action_id, [])
	if arr.is_empty():
		return "—"
	var parts: Array[String] = []
	for k in arr:
		parts.append(key_to_label(int(k)))
	return " / ".join(parts)


## Web-safe key normalization:
## 1) Always prefer physical_keycode so Cyrillic/non-Latin layouts never break hotkeys
##    and Numpad keys (KEY_KP_0..KEY_KP_9) stay distinct from top-row digits.
## 2) Also check KEY_MASK_KPAD modifier mask as fallback when a platform sends
##    KEY_0..KEY_9 or navigation keys (Home/End/PageUp/PageDown/Arrows/Insert) from Numpad.
static func normalize_event_key(event: InputEventKey) -> int:
	var phys: int = event.physical_keycode
	var code: int = event.keycode
	var key: int = phys if phys != KEY_NONE else code

	# Already an explicit Numpad keycode
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		return key
	if key == KEY_KP_ENTER:
		return KEY_KP_ENTER

	# Fallback for platforms/browsers that attach KEY_MASK_KPAD flag
	if (event.get_modifiers_mask() & KEY_MASK_KPAD) != 0:
		match key:
			KEY_0, KEY_INSERT:
				return KEY_KP_0
			KEY_1, KEY_END:
				return KEY_KP_1
			KEY_2, KEY_DOWN:
				return KEY_KP_2
			KEY_3, KEY_PAGEDOWN:
				return KEY_KP_3
			KEY_4, KEY_LEFT:
				return KEY_KP_4
			KEY_5, KEY_CLEAR:
				return KEY_KP_5
			KEY_6, KEY_RIGHT:
				return KEY_KP_6
			KEY_7, KEY_HOME:
				return KEY_KP_7
			KEY_8, KEY_UP:
				return KEY_KP_8
			KEY_9, KEY_PAGEUP:
				return KEY_KP_9
			KEY_ENTER:
				return KEY_KP_ENTER
	return key


static func is_help_key(event: InputEventKey) -> bool:
	if event.keycode == KEY_QUESTION or event.unicode == 63:
		return true
	if event.physical_keycode == KEY_SLASH and event.shift_pressed:
		return true
	return false


static func key_to_label(key: int) -> String:
	match key:
		KEY_KP_0: return "Num 0"
		KEY_KP_1: return "Num 1"
		KEY_KP_2: return "Num 2"
		KEY_KP_3: return "Num 3"
		KEY_KP_4: return "Num 4"
		KEY_KP_5: return "Num 5"
		KEY_KP_6: return "Num 6"
		KEY_KP_7: return "Num 7"
		KEY_KP_8: return "Num 8"
		KEY_KP_9: return "Num 9"
		KEY_KP_ENTER: return "Num Enter"
		KEY_SPACE: return "Space"
		KEY_ENTER: return "Enter"
		KEY_TAB: return "Tab"
		KEY_ESCAPE: return "Esc"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_QUOTELEFT: return "~"
		_:
			return OS.get_keycode_string(key)


func save_to_disk() -> void:
	var data := {
		"preset": active_preset,
		"bindings": {},
	}
	for action_id in bindings.keys():
		var arr: Array[int] = []
		for k in bindings[action_id]:
			arr.append(int(k))
		data["bindings"][action_id] = arr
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
	var dict: Dictionary = parsed
	if dict.has("preset"):
		active_preset = str(dict["preset"])
	if dict.has("bindings") and dict["bindings"] is Dictionary:
		var loaded_b: Dictionary = dict["bindings"]
		for action_id in loaded_b.keys():
			if loaded_b[action_id] is Array:
				var arr: Array[int] = []
				for v in loaded_b[action_id]:
					arr.append(int(v))
				bindings[action_id] = arr
