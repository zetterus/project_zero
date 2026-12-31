class_name BodyScreen
extends CanvasLayer

signal closed

const STAT_LABELS := {
	"speed": "Скорость",
	"melee_damage": "Ближ. урон",
	"ranged_damage": "Дальн. урон",
	"ranged_range": "Дальность",
	"max_hp": "Макс. HP",
	"armor": "Броня",
	"regen": "Регенерация",
}

var sim: GameSimulation
var _selected_chip_idx: int = -1
var _inspected: Dictionary = {} # {"kind": "EQUIPPED"|"INV_IMP"|"CHIP", ...}

var _stress_label: Label
var _slots_box: VBoxContainer
var _imp_inv_box: VBoxContainer
var _chip_inv_box: VBoxContainer

var _insp_title: Label
var _insp_body: RichTextLabel
var _insp_action_btn: Button


func _ready() -> void:
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.09, 0.90)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	margin.add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "КИБЕР-ДОК: ИМПЛАНТЫ И МИКРОЧИПЫ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_stress_label = Label.new()
	header.add_child(_stress_label)

	var close_btn := Button.new()
	close_btn.text = "Закрыть [I / Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(toggle)
	header.add_child(close_btn)

	# 3 Columns
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	root_vbox.add_child(cols)

	_slots_box = _make_column(cols, "СЛОТЫ ТЕЛА (6)")
	_imp_inv_box = _make_column(cols, "ИНВЕНТАРЬ ИМПЛАНТОВ")
	_chip_inv_box = _make_column(cols, "МИКРОЧИПЫ (клик -> сокет)")

	# Bottom Inspector Panel
	var insp_panel := PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(0, 155)
	root_vbox.add_child(insp_panel)

	var insp_hbox := HBoxContainer.new()
	insp_hbox.add_theme_constant_override("separation", 12)
	insp_panel.add_child(insp_hbox)

	var insp_left := VBoxContainer.new()
	insp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_hbox.add_child(insp_left)

	_insp_title = Label.new()
	_insp_title.text = "Наведите или нажмите на предмет для просмотра характеристик"
	_insp_title.modulate = Color(0.0, 0.94, 1.0)
	_insp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_left.add_child(_insp_title)

	_insp_body = RichTextLabel.new()
	_insp_body.bbcode_enabled = true
	_insp_body.fit_content = false
	_insp_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_left.add_child(_insp_body)

	_insp_action_btn = Button.new()
	_insp_action_btn.custom_minimum_size = Vector2(180, 48)
	_insp_action_btn.focus_mode = Control.FOCUS_NONE
	_insp_action_btn.visible = false
	_insp_action_btn.pressed.connect(_on_inspector_action)
	insp_hbox.add_child(_insp_action_btn)


func _make_column(parent: Control, heading: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	panel.clip_contents = true
	parent.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)

	var lbl := Label.new()
	lbl.text = heading
	lbl.modulate = Color(0.0, 0.94, 1.0)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lbl)
	return vbox


func bind_simulation(p_sim: GameSimulation) -> void:
	sim = p_sim
	_selected_chip_idx = -1
	_inspected = {}
	refresh()


func toggle() -> void:
	visible = not visible
	if visible:
		_selected_chip_idx = -1
		refresh()
	else:
		closed.emit()


func refresh() -> void:
	if sim == null or sim.cybernetics == null:
		return
	var cyb := sim.cybernetics
	var stress := cyb.get_total_stress()
	_stress_label.text = "Системный стресс: %d%% %s" % [stress, "(ПЕРЕГРУЗКА!)" if stress > 100 else ""]
	_stress_label.modulate = Color(1.0, 0.25, 0.4) if stress > 100 else Color(0.5, 1.0, 0.6)

	_clear_items(_slots_box)
	for slot in CyberneticsSystem.SLOTS:
		var slot_title: String = CyberneticsSystem.SLOT_NAMES[slot]
		var imp: Variant = cyb.equipped.get(slot, null)
		if imp == null:
			var empty_lbl := Label.new()
			empty_lbl.text = "%s: [пусто]" % slot_title
			empty_lbl.modulate = Color(0.55, 0.6, 0.68)
			empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_slots_box.add_child(empty_lbl)
		else:
			var card := VBoxContainer.new()
			_slots_box.add_child(card)

			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.focus_mode = Control.FOCUS_NONE
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.text = "%s: %s (%d%%)" % [slot_title, imp["name"], int(imp["stress"])]
			var cap_slot: String = slot
			var cap_imp: Dictionary = imp
			btn.mouse_entered.connect(func(): _inspect_equipped(cap_slot, cap_imp))
			btn.pressed.connect(func(): _inspect_equipped(cap_slot, cap_imp))
			card.add_child(btn)

			var sock_row := HBoxContainer.new()
			card.add_child(sock_row)
			var chips: Array = imp["chips"]
			var max_sock := int(imp.get("sockets", 1))
			for s_idx in max_sock:
				var sock_btn := Button.new()
				sock_btn.focus_mode = Control.FOCUS_NONE
				if s_idx < chips.size():
					sock_btn.text = "[%s]" % chips[s_idx]["name"].replace("Чип ", "")
					var cap_s := s_idx
					var cap_chip: Dictionary = chips[s_idx]
					sock_btn.mouse_entered.connect(func(): _inspect_chip_only(cap_chip, "Установлен в слот (клик — вынуть)"))
					sock_btn.pressed.connect(func():
						cyb.unsocket_chip_from_slot(cap_slot, cap_s)
						sim.sync_player_cybernetics()
						refresh()
					)
				else:
					sock_btn.text = "[+ Сокет]"
					sock_btn.pressed.connect(func():
						if _selected_chip_idx >= 0:
							cyb.socket_chip_into_slot(_selected_chip_idx, cap_slot)
							_selected_chip_idx = -1
							sim.sync_player_cybernetics()
							refresh()
					)
				sock_row.add_child(sock_btn)

	_clear_items(_imp_inv_box)
	for i in cyb.implant_inventory.size():
		var imp: Dictionary = cyb.implant_inventory[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "%s [%s | %d%%]" % [imp["name"], imp["slot"], int(imp["stress"])]
		var cap_i := i
		var cap_imp: Dictionary = imp
		btn.mouse_entered.connect(func(): _inspect_inv_implant(cap_i, cap_imp))
		btn.pressed.connect(func():
			_inspect_inv_implant(cap_i, cap_imp)
		)
		_imp_inv_box.add_child(btn)

	_clear_items(_chip_inv_box)
	for i in cyb.chip_inventory.size():
		var chip: Dictionary = cyb.chip_inventory[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var mark := ">> " if i == _selected_chip_idx else ""
		btn.text = "%s%s" % [mark, chip["name"]]
		var cap_i := i
		var cap_chip: Dictionary = chip
		btn.mouse_entered.connect(func(): _inspect_inv_chip(cap_i, cap_chip))
		btn.pressed.connect(func():
			_selected_chip_idx = cap_i
			_inspect_inv_chip(cap_i, cap_chip)
			refresh()
		)
		_chip_inv_box.add_child(btn)

	_refresh_inspector_empty_check()


func _inspect_equipped(slot: String, imp: Dictionary) -> void:
	_inspected = {"kind": "EQUIPPED", "slot": slot, "item": imp}
	var kind_str := "Кибервар" if imp.get("kind") == "CYBERWARE" else "Биовар"
	_insp_title.text = "%s — %s (%s, Стресс: %d%%)" % [imp["name"], kind_str, CyberneticsSystem.SLOT_NAMES[slot], int(imp["stress"])]
	_insp_body.text = "%s\nСокетов: %d (установлено чипов: %d)" % [imp["desc"], int(imp.get("sockets", 1)), imp.get("chips", []).size()]
	_insp_action_btn.text = "Снять имплант"
	_insp_action_btn.visible = true


func _inspect_inv_implant(idx: int, imp: Dictionary) -> void:
	_inspected = {"kind": "INV_IMP", "index": idx, "item": imp}
	var slot: String = imp["slot"]
	var kind_str := "Кибервар" if imp.get("kind") == "CYBERWARE" else "Биовар"
	_insp_title.text = "%s — %s (%s, Стресс: %d%%)" % [imp["name"], kind_str, CyberneticsSystem.SLOT_NAMES[slot], int(imp["stress"])]

	var current: Variant = sim.cybernetics.equipped.get(slot, null)
	var diff_text := _build_comparison_bbcode(imp, current)
	_insp_body.text = "%s | Сокетов: %d\n[b]Сравнение с текущим (%s):[/b]\n%s" % [
		imp["desc"],
		int(imp.get("sockets", 1)),
		current["name"] if current != null else "пусто",
		diff_text,
	]
	_insp_action_btn.text = "Установить"
	_insp_action_btn.visible = true


func _inspect_inv_chip(idx: int, chip: Dictionary) -> void:
	_inspected = {"kind": "INV_CHIP", "index": idx, "item": chip}
	_insp_title.text = "%s — Микрочип" % chip["name"]
	_insp_body.text = "%s\n[color=#94a3b8]Нажмите на этот чип и затем нажмите [+ Сокет] у нужного импланта слева.[/color]" % chip["desc"]
	_insp_action_btn.text = "Выбрать чип"
	_insp_action_btn.visible = true


func _inspect_chip_only(chip: Dictionary, hint: String) -> void:
	_inspected = {}
	_insp_title.text = "%s — Микрочип" % chip["name"]
	_insp_body.text = "%s\n[color=#94a3b8]%s[/color]" % [chip["desc"], hint]
	_insp_action_btn.visible = false


func _build_comparison_bbcode(new_imp: Dictionary, old_imp: Variant) -> String:
	var parts: Array[String] = []
	var new_mods: Dictionary = new_imp.get("mods", {})
	var old_mods: Dictionary = old_imp.get("mods", {}) if old_imp != null else {}

	for k in STAT_LABELS.keys():
		var nv := int(new_mods.get(k, 0))
		var ov := int(old_mods.get(k, 0))
		var delta := nv - ov
		if delta == 0 and nv == 0:
			continue
		var col := "#4ade80" if delta > 0 else ("#f87171" if delta < 0 else "#cbd5e1")
		var sign_str := "+" if delta > 0 else ""
		parts.append("[color=%s]%s: %d (%s%d)[/color]" % [col, STAT_LABELS[k], nv, sign_str, delta])

	var new_stress := int(new_imp.get("stress", 0))
	var old_stress := int(old_imp.get("stress", 0)) if old_imp != null else 0
	var s_delta := new_stress - old_stress
	var s_col := "#f87171" if s_delta > 0 else ("#4ade80" if s_delta < 0 else "#cbd5e1")
	var s_sign := "+" if s_delta > 0 else ""
	parts.append("[color=%s]Стресс: %d%% (%s%d%%)[/color]" % [s_col, new_stress, s_sign, s_delta])
	return "  |  ".join(parts)


func _on_inspector_action() -> void:
	if _inspected.is_empty():
		return
	var k: String = _inspected.get("kind", "")
	if k == "EQUIPPED":
		sim.cybernetics.unequip_slot(_inspected["slot"])
		sim.sync_player_cybernetics()
		_inspected = {}
		refresh()
	elif k == "INV_IMP":
		sim.cybernetics.equip_implant(_inspected["index"])
		sim.sync_player_cybernetics()
		_inspected = {}
		refresh()
	elif k == "INV_CHIP":
		_selected_chip_idx = _inspected["index"]
		refresh()


func _refresh_inspector_empty_check() -> void:
	if _inspected.is_empty():
		_insp_title.text = "Наведите или нажмите на предмет для просмотра характеристик"
		_insp_body.text = ""
		_insp_action_btn.visible = false


func _clear_items(box: VBoxContainer) -> void:
	for i in range(box.get_child_count() - 1, 0, -1):
		box.get_child(i).queue_free()
