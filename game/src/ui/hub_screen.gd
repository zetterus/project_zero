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

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root_panel := PanelContainer.new()
	root_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_panel.clip_contents = true
	margin.add_child(root_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	root_panel.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "ПОДПОЛЬНЫЙ ХАБ — СЕКТОР 0 (2083)"
	title.modulate = Color(0.0, 0.94, 1.0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title)

	_meta_lbl = Label.new()
	_meta_lbl.modulate = Color("#4ade80")
	_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(_meta_lbl)

	# 3-column body: Classes | Contracts | Hub Upgrades
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_selected_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_selected_summary_lbl)

	var launch_btn := Button.new()
	launch_btn.text = "НАЧАТЬ ВЫЛАЗКУ"
	launch_btn.focus_mode = Control.FOCUS_NONE
	launch_btn.custom_minimum_size = Vector2(210, 44)
	launch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	launch_btn.pressed.connect(func():
		visible = false
		launch_run_requested.emit(selected_class_id, GameData.get_contract_by_id(selected_contract_id))
	)
	footer.add_child(launch_btn)

	refresh()


func bind_meta(p_meta: MetaProgress) -> void:
	meta = p_meta
	refresh()


func _make_column_vbox(parent: Control) -> VBoxContainer:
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
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)
	return vbox


func _build_classes_column(parent: Control) -> void:
	var vbox := _make_column_vbox(parent)

	var hdr := Label.new()
	hdr.text = "1. ВЫБОР ФРИЛАНСЕРА"
	hdr.modulate = Color(0.0, 0.94, 1.0)
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hdr)

	_class_btns.clear()
	for cls in GameData.classes:
		var cid := str(cls["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 68)
		btn.text = "%s\nHP:%d | Скор:%d | Брон:%d" % [str(cls["name"]), int(cls["hp"]), int(cls["speed"]), int(cls["armor"])]
		btn.tooltip_text = str(cls["desc"])
		btn.pressed.connect(func():
			selected_class_id = cid
			refresh()
		)
		vbox.add_child(btn)
		_class_btns[cid] = btn


func _build_contracts_column(parent: Control) -> void:
	var vbox := _make_column_vbox(parent)

	var hdr := Label.new()
	hdr.text = "2. КОНТРАКТ И БИОМ"
	hdr.modulate = Color(0.0, 0.94, 1.0)
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hdr)

	_contract_btns.clear()
	for c in GameData.contracts:
		var cid := str(c["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 80)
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
	_upgrades_box = _make_column_vbox(parent)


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
		var mark := ">> " if str(cid) == selected_class_id else ""
		btn.text = "%s%s\nHP:%d | Скор:%d | Брон:%d" % [mark, str(cls["name"]), int(cls["hp"]), int(cls["speed"]), int(cls["armor"])]

	for cid in _contract_btns.keys():
		var btn: Button = _contract_btns[cid]
		var c := GameData.get_contract_by_id(str(cid))
		var mark := ">> " if str(cid) == selected_contract_id else ""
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
		hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
