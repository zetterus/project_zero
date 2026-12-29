class_name SkillBar
extends PanelContainer

signal skill_requested(index: int)
signal stim_requested
signal skill_changed(slot_index: int, new_skill_id: String)

var sim: GameSimulation
var input_config: InputConfig
var _buttons: Array[Button] = []
var _stim_btn: Button
var _menu_slot_idx: int = -1
var _popup_menu: PopupMenu


func _ready() -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	add_child(hbox)

	_popup_menu = PopupMenu.new()
	_popup_menu.id_pressed.connect(_on_menu_item_selected)
	add_child(_popup_menu)

	for i in 2:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(145, 42)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "[%d] Навык" % (i + 1)
		var cap_i: int = i
		btn.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_open_skill_selection_menu(cap_i, btn.global_position + Vector2(0, -140))
		)
		btn.pressed.connect(func(): skill_requested.emit(cap_i))
		hbox.add_child(btn)
		_buttons.append(btn)

	_stim_btn = Button.new()
	_stim_btn.custom_minimum_size = Vector2(120, 42)
	_stim_btn.focus_mode = Control.FOCUS_NONE
	_stim_btn.text = "Стим [H]"
	_stim_btn.pressed.connect(func(): stim_requested.emit())
	hbox.add_child(_stim_btn)


func bind_simulation(p_sim: GameSimulation, p_input_config: InputConfig = null) -> void:
	sim = p_sim
	if p_input_config != null:
		input_config = p_input_config
	refresh()


func refresh() -> void:
	if sim == null:
		return
	var stim_key := input_config.get_primary_key_label("stim") if input_config != null else "H"
	_stim_btn.text = "Стим [%s] (%d)" % [stim_key, sim.stims]
	for i in mini(_buttons.size(), sim.skill_ids.size()):
		var sid := sim.skill_ids[i]
		var sk: Dictionary = GameData.skills.get(sid, {})
		var cd := int(sim.skill_cooldowns.get(sid, 0))
		var sk_name: String = sk.get("name", sid)
		var key_lbl := input_config.get_primary_key_label("skill_%d" % (i + 1)) if input_config != null else str(i + 1)
		_buttons[i].text = "[%s] %s%s" % [key_lbl, sk_name, " (%d)" % cd if cd > 0 else ""]
		_buttons[i].disabled = cd > 0
		_buttons[i].tooltip_text = "%s (ПКМ для смены)" % sk.get("desc", "")


func _open_skill_selection_menu(slot_idx: int, pos: Vector2) -> void:
	_menu_slot_idx = slot_idx
	_popup_menu.clear()
	GameData.ensure_loaded()
	var idx := 0
	for sk in GameData.skills.values():
		_popup_menu.add_item(sk["name"], idx)
		_popup_menu.set_item_metadata(idx, sk["id"])
		idx += 1
	_popup_menu.position = Vector2i(pos)
	_popup_menu.popup()


func _on_menu_item_selected(id: int) -> void:
	var meta: Variant = _popup_menu.get_item_metadata(id)
	if meta != null and _menu_slot_idx >= 0 and _menu_slot_idx < sim.skill_ids.size():
		var new_sid := str(meta)
		sim.skill_ids[_menu_slot_idx] = new_sid
		sim.skill_cooldowns[new_sid] = 0
		skill_changed.emit(_menu_slot_idx, new_sid)
		refresh()
