class_name RunSummaryScreen
extends CanvasLayer

signal return_to_hub_requested
signal retry_run_requested

var _title_lbl: Label
var _subtitle_lbl: Label
var _stats_text: RichTextLabel


func _ready() -> void:
	visible = false
	layer = 25

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 440)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.modulate = Color(0.75, 0.82, 0.9)
	vbox.add_child(_subtitle_lbl)

	var stats_panel := PanelContainer.new()
	stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(stats_panel)

	_stats_text = RichTextLabel.new()
	_stats_text.bbcode_enabled = true
	_stats_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_panel.add_child(_stats_text)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var retry_btn := Button.new()
	retry_btn.text = "Повторить забег [R]"
	retry_btn.focus_mode = Control.FOCUS_NONE
	retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_btn.custom_minimum_size = Vector2(0, 42)
	retry_btn.pressed.connect(func():
		visible = false
		retry_run_requested.emit()
	)
	btn_row.add_child(retry_btn)

	var hub_btn := Button.new()
	hub_btn.text = "В Подпольный Хаб"
	hub_btn.focus_mode = Control.FOCUS_NONE
	hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_btn.custom_minimum_size = Vector2(0, 42)
	hub_btn.pressed.connect(func():
		visible = false
		return_to_hub_requested.emit()
	)
	btn_row.add_child(hub_btn)


func show_summary(summary: Dictionary) -> void:
	var victory := bool(summary.get("victory", false))
	_title_lbl.text = "КОНТРАКТ ВЫПОЛНЕН — ЭВАКУАЦИЯ" if victory else "СИГНАЛ ПОТЕРЯН — ВЫ ПОГИБЛИ"
	_title_lbl.modulate = Color("#4ade80") if victory else Color("#ef4444")

	if victory:
		_subtitle_lbl.text = "%s | %s (%s)" % [
			str(summary.get("class_name", "")),
			str(summary.get("contract_title", "")),
			str(summary.get("mutator_name", "")),
		]
	else:
		_subtitle_lbl.text = "Причина гибели: %s | Этаж %d" % [
			str(summary.get("cause_of_death", "Неизвестно")),
			int(summary.get("max_floor", 1)),
		]

	var elapsed := float(summary.get("elapsed_sec", 0.0))
	@warning_ignore("integer_division")
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	var time_str := "%02d:%02d" % [mins, secs]
	var total_loot := int(summary.get("implants_found", 0)) + int(summary.get("chips_found", 0)) + int(summary.get("stims_found", 0))

	_stats_text.text = """[b][color=#38bdf8]Бой и прогресс[/color][/b]
• Время забега: [b]%s[/b]  |  Ходов: [b]%d[/b]
• Достигнутый этаж: [b]%d / 2[/b]
• Убито врагов: [b]%d[/b]  |  Боссов: [b]%d[/b]
• Взломано турелей: [b]%d[/b]  |  Взорвано бочек: [b]%d[/b]
• Нанесено урона: [b]%d[/b]  |  Получено: [b]%d[/b]  |  Вылечено: [b]%d[/b]

[b][color=#fbbf24]Добыча и экономика[/color][/b]
• Подобрано предметов всего: [b]%d[/b]
  — Имплантов: [b]%d[/b]  |  Микрочипов: [b]%d[/b]  |  Стимов: [b]%d[/b]
• Заработано кредитов: [b]%d[/b]  |  Апгрейдов на верстаках: [b]%d[/b]

[b][color=#4ade80]Мета-прогрессия[/color][/b]
• Получено зашифрованных данных: [b]+%d[/b]""" % [
		time_str,
		int(summary.get("turns", 0)),
		int(summary.get("max_floor", 1)),
		int(summary.get("kills", 0)),
		int(summary.get("bosses_killed", 0)),
		int(summary.get("turrets_hacked", 0)),
		int(summary.get("barrels_exploded", 0)),
		int(summary.get("damage_dealt", 0)),
		int(summary.get("damage_taken", 0)),
		int(summary.get("healing_done", 0)),
		total_loot,
		int(summary.get("implants_found", 0)),
		int(summary.get("chips_found", 0)),
		int(summary.get("stims_found", 0)),
		int(summary.get("credits_earned", 0)),
		int(summary.get("upgrades_done", 0)),
		int(summary.get("meta_data_earned", 0)),
	]
	visible = true
