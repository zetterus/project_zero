class_name GreyboxHud
extends CanvasLayer

signal body_screen_requested
signal class_select_requested
signal help_held(is_held: bool)

var _stats_label: RichTextLabel
var _imp_btn: Button
var _cls_btn: Button
var skill_bar: SkillBar
var minimap: MinimapView
var input_config: InputConfig
var _log_label: RichTextLabel
var _log_lines: Array[String] = []


func _ready() -> void:
	# Top Left: Stats Table
	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(16, 16)
	stats_panel.custom_minimum_size = Vector2(240, 160)
	stats_panel.grow_horizontal = Control.GROW_DIRECTION_END
	stats_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(stats_panel)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 4)
	stats_panel.add_child(stats_vbox)

	_stats_label = RichTextLabel.new()
	_stats_label.bbcode_enabled = true
	_stats_label.fit_content = true
	_stats_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_vbox.add_child(_stats_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	stats_vbox.add_child(btn_row)

	_imp_btn = Button.new()
	_imp_btn.text = "Импланты [I]"
	_imp_btn.focus_mode = Control.FOCUS_NONE
	_imp_btn.pressed.connect(func(): body_screen_requested.emit())
	btn_row.add_child(_imp_btn)

	_cls_btn = Button.new()
	_cls_btn.text = "Класс [R]"
	_cls_btn.focus_mode = Control.FOCUS_NONE
	_cls_btn.pressed.connect(func(): class_select_requested.emit())
	btn_row.add_child(_cls_btn)

	var help_btn := Button.new()
	help_btn.text = "[?]"
	help_btn.focus_mode = Control.FOCUS_NONE
	help_btn.button_down.connect(func(): help_held.emit(true))
	help_btn.button_up.connect(func(): help_held.emit(false))
	btn_row.add_child(help_btn)

	# Top Right: Minimap
	minimap = MinimapView.new()
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -176
	minimap.offset_top = 16
	minimap.offset_right = -16
	minimap.offset_bottom = 176
	add_child(minimap)

	# Bottom Left: Skill Bar (GW2-style, vertical bottom-up)
	skill_bar = SkillBar.new()
	skill_bar.anchor_left = 0.0
	skill_bar.anchor_top = 1.0
	skill_bar.anchor_right = 0.0
	skill_bar.anchor_bottom = 1.0
	skill_bar.offset_left = 16
	skill_bar.offset_top = -16
	skill_bar.offset_right = 16
	skill_bar.offset_bottom = -16
	skill_bar.grow_horizontal = Control.GROW_DIRECTION_END
	skill_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(skill_bar)

	# Bottom Right: Log Panel
	var log_panel := PanelContainer.new()
	log_panel.anchor_left = 1.0
	log_panel.anchor_top = 1.0
	log_panel.anchor_right = 1.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -380
	log_panel.offset_top = -150
	log_panel.offset_right = -16
	log_panel.offset_bottom = -16
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(log_panel)

	_log_label = RichTextLabel.new()
	_log_label.fit_content = false
	_log_label.scroll_following = true
	log_panel.add_child(_log_label)


func bind_input_config(cfg: InputConfig) -> void:
	input_config = cfg
	skill_bar.input_config = cfg
	refresh_key_labels()


func refresh_key_labels() -> void:
	if input_config != null:
		_imp_btn.text = "Импланты [%s]" % input_config.get_primary_key_label("implants")
		_cls_btn.text = "Хаб [%s]" % input_config.get_primary_key_label("class_select")
	skill_bar.refresh()


func update_stats(sim: GameSimulation) -> void:
	if sim == null or sim.player == null:
		return
	minimap.bind_simulation(sim)
	skill_bar.bind_simulation(sim, input_config)

	var stress := sim.cybernetics.get_total_stress() if sim.cybernetics != null else 0
	var status := "ВАШ ХОД"
	var status_col := "#00f0ff"
	if sim.game_over:
		status = "ПОРАЖЕНИЕ"
		status_col = "#ef4444"
	elif sim.level_cleared:
		status = "ПОБЕДА!"
		status_col = "#4ade80"

	_stats_label.text = """[b]Этаж:[/b] %d / 2
[b]Здоровье:[/b] [color=#4ade80]%d / %d[/color]
[b]Броня:[/b] %d  |  [b]Убито:[/b] %d
[b]Кредиты:[/b] [color=#fbbf24]%d[/color]
[b]Стресс:[/b] [color=%s]%d%%[/color]
[b]Статус:[/b] [color=%s]%s[/color]""" % [
		sim.current_floor,
		sim.player.hp,
		sim.player.max_hp,
		sim.player.armor,
		sim.stats_kills,
		sim.credits,
		"#ef4444" if stress > 100 else "#38bdf8",
		stress,
		status_col,
		status,
	]


func append_log(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > 20:
		_log_lines.pop_front()
	_log_label.text = "\n".join(_log_lines)
