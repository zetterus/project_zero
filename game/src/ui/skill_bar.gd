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
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(vbox)

	_popup_menu = PopupMenu.new()
	_popup_menu.id_pressed.connect(_on_menu_item_selected)
	add_child(_popup_menu)

	# Stack bottom-up: Stim at top, skill_2 middle, skill_1 bottom.
	_stim_btn = Button.new()
	_stim_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stim_btn.custom_minimum_size = Vector2(210, 38)
	_stim_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stim_btn.focus_mode = Control.FOCUS_NONE
	_stim_btn.text = "Стим [H]"
	_stim_btn.pressed.connect(func(): stim_requested.emit())
	vbox.add_child(_stim_btn)

	_buttons.resize(2)
	for i in range(1, -1, -1):
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(210, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "[%d] Навык" % (i + 1)
		var cap_i: int = i
		btn.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_open_skill_selection_menu(cap_i, btn.global_position + Vector2(btn.size.x + 6, 0))
		)
		btn.pressed.connect(func(): skill_requested.emit(cap_i))
		vbox.add_child(btn)
		_buttons[i] = btn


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
	var vp_size := get_viewport_rect().size
	var menu_h := float(maxi(1, idx) * 28 + 16)
	var clamped_y := clampf(pos.y, 8.0, maxf(8.0, vp_size.y - menu_h - 8.0))
	var clamped_x := clampf(pos.x, 8.0, maxf(8.0, vp_size.x - 220.0))
	_popup_menu.position = Vector2i(int(clamped_x), int(clamped_y))
	_popup_menu.popup()


func _on_menu_item_selected(id: int) -> void:
	var meta: Variant = _popup_menu.get_item_metadata(id)
	if meta != null and _menu_slot_idx >= 0 and _menu_slot_idx < sim.skill_ids.size():
		var new_sid := str(meta)
		sim.skill_ids[_menu_slot_idx] = new_sid
		sim.skill_cooldowns[new_sid] = 0
		skill_changed.emit(_menu_slot_idx, new_sid)
		refresh()
