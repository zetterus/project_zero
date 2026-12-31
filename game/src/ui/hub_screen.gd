class_name HubScreen
extends CanvasLayer

signal launch_run_requested(class_id: String, contract: Dictionary)

var meta: MetaProgress
var selected_class_id: String = "kenji"
var selected_contract_id: String = "kuroda_raid"

var _meta_lbl: Label
var _class_btns: Dictionary = {}
var _contract_btns: Dictionary = {}
var _upgrades_box: VBoxContainer
var _selected_summary_lbl: Label


func _ready() -> void:
	GameData.ensure_loaded()
	layer = 15

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var root_panel := PanelContainer.new()
	root_panel.custom_minimum_size = Vector2(1140, 640)
	center.add_child(root_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	root_panel.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "ПОДПОЛЬНЫЙ ХАБ — СЕКТОР 0 (2083)"
	title.modulate = Color(0.0, 0.94, 1.0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_meta_lbl = Label.new()
	_meta_lbl.modulate = Color("#4ade80")
	header.add_child(_meta_lbl)

	# 3-column body: Classes | Contracts | Hub Upgrades
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	root_vbox.add_child(cols)

	_build_classes_column(cols)
	_build_contracts_column(cols)
	_build_upgrades_column(cols)

	# Footer launch bar
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_vbox.add_child(footer)

	_selected_summary_lbl = Label.new()
	_selected_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_selected_summary_lbl)

	var launch_btn := Button.new()
	launch_btn.text = "НАЧАТЬ ВЫЛАЗКУ"
	launch_btn.focus_mode = Control.FOCUS_NONE
	launch_btn.custom_minimum_size = Vector2(240, 44)
	launch_btn.pressed.connect(func():
		visible = false
		launch_run_requested.emit(selected_class_id, GameData.get_contract_by_id(selected_contract_id))
	)
	footer.add_child(launch_btn)

	refresh()


func bind_meta(p_meta: MetaProgress) -> void:
	meta = p_meta
	refresh()


func _build_classes_column(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "1. ВЫБОР ФРИЛАНСЕРА"
	hdr.modulate = Color(0.0, 0.94, 1.0)
	vbox.add_child(hdr)

	_class_btns.clear()
	for cls in GameData.classes:
		var cid := str(cls["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 74)
		btn.text = "%s\nHP:%d | Скор:%d | Брон:%d" % [str(cls["name"]), int(cls["hp"]), int(cls["speed"]), int(cls["armor"])]
		btn.tooltip_text = str(cls["desc"])
		btn.pressed.connect(func():
			selected_class_id = cid
			refresh()
		)
		vbox.add_child(btn)
		_class_btns[cid] = btn


func _build_contracts_column(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "2. КОНТРАКТ И БИОМ"
	hdr.modulate = Color(0.0, 0.94, 1.0)
	vbox.add_child(hdr)

	_contract_btns.clear()
	for c in GameData.contracts:
		var cid := str(c["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 96)
		btn.text = "%s\nМутатор: %s (+%d данных)" % [
			str(c["title"]),
			str(c["mutator_name"]),
			int(c["reward_data"]),
		]
		btn.tooltip_text = str(c["mutator_desc"])
		btn.pressed.connect(func():
			selected_contract_id = cid
			refresh()
		)
		vbox.add_child(btn)
		_contract_btns[cid] = btn


func _build_upgrades_column(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	_upgrades_box = VBoxContainer.new()
	_upgrades_box.add_theme_constant_override("separation", 6)
	panel.add_child(_upgrades_box)


func refresh() -> void:
	if _meta_lbl == null:
		return

	if meta != null:
		var best_str := "—"
		if meta.best_time_sec > 0.0:
			@warning_ignore("integer_division")
			var b_mins := int(meta.best_time_sec) / 60
			best_str = "%02d:%02d" % [b_mins, int(meta.best_time_sec) % 60]
		_meta_lbl.text = "Данные: %d | Забегов: %d | Побед: %d | Убийств: %d | Рекорд: %s" % [
			meta.meta_data, meta.runs_played, meta.runs_won, meta.total_kills, best_str
		]
	else:
		_meta_lbl.text = "Данные: 0"

	for cid in _class_btns.keys():
		var btn: Button = _class_btns[cid]
		var cls := GameData.get_class_by_id(str(cid))
		var mark := "▶ " if str(cid) == selected_class_id else ""
		btn.text = "%s%s\nHP:%d | Скор:%d | Брон:%d" % [mark, str(cls["name"]), int(cls["hp"]), int(cls["speed"]), int(cls["armor"])]

	for cid in _contract_btns.keys():
		var btn: Button = _contract_btns[cid]
		var c := GameData.get_contract_by_id(str(cid))
		var mark := "▶ " if str(cid) == selected_contract_id else ""
		btn.text = "%s%s\nМутатор: %s (+%d данных)" % [
			mark,
			str(c["title"]),
			str(c["mutator_name"]),
			int(c["reward_data"]),
		]

	if _upgrades_box != null:
		for ch in _upgrades_box.get_children():
			ch.queue_free()
		var hdr := Label.new()
		hdr.text = "3. УЛУЧШЕНИЯ ХАБА"
		hdr.modulate = Color(0.0, 0.94, 1.0)
		_upgrades_box.add_child(hdr)

		if meta != null:
			for u in MetaProgress.UPGRADES:
				var uid := str(u["id"])
				var lvl := meta.get_upgrade_level(uid)
				var max_lvl := int(u["max_level"])
				var cost := meta.get_upgrade_cost(uid)
				var btn := Button.new()
				btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				btn.focus_mode = Control.FOCUS_NONE
				btn.custom_minimum_size = Vector2(0, 68)
				if lvl >= max_lvl:
					btn.text = "%s [%d/%d] — МАКС.\n%s" % [str(u["name"]), lvl, max_lvl, str(u["desc"])]
					btn.disabled = true
				else:
					btn.text = "%s [%d/%d] — %d данных\n%s" % [str(u["name"]), lvl, max_lvl, cost, str(u["desc"])]
					btn.disabled = meta.meta_data < cost
					var cap_uid: String = uid
					btn.pressed.connect(func():
						if meta.buy_upgrade(cap_uid):
							refresh()
					)
				_upgrades_box.add_child(btn)

	var sel_cls := GameData.get_class_by_id(selected_class_id)
	var sel_c := GameData.get_contract_by_id(selected_contract_id)
	_selected_summary_lbl.text = "Выбрано: %s  |  %s (%s)" % [
		str(sel_cls.get("name", "")),
		str(sel_c.get("title", "")),
		str(sel_c.get("mutator_desc", "")),
	]
