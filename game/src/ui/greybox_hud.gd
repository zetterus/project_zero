class_name GreyboxHud
extends CanvasLayer

signal body_screen_requested
signal stim_requested
signal skill_requested(index: int)
signal class_select_requested
signal help_held(is_held: bool)

var _stats_label: Label
var _stim_btn: Button
var _skill_btns: Array[Button] = []
var _log_label: RichTextLabel
var _log_lines: Array[String] = []


func _ready() -> void:
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(16, 16)
	add_child(top_panel)

	var vbox := VBoxContainer.new()
	top_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_stats_label = Label.new()
	_stats_label.text = "HP: -- | Energy: --"
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_stats_label)

	_stim_btn = Button.new()
	_stim_btn.text = "Стим [H] (2)"
	_stim_btn.pressed.connect(func(): stim_requested.emit())
	top_row.add_child(_stim_btn)

	var imp_btn := Button.new()
	imp_btn.text = "Импланты [I]"
	imp_btn.pressed.connect(func(): body_screen_requested.emit())
	top_row.add_child(imp_btn)

	var cls_btn := Button.new()
	cls_btn.text = "Сменить класс [R]"
	cls_btn.pressed.connect(func(): class_select_requested.emit())
	top_row.add_child(cls_btn)

	var help_btn := Button.new()
	help_btn.text = "[?] Помощь"
	help_btn.button_down.connect(func(): help_held.emit(true))
	help_btn.button_up.connect(func(): help_held.emit(false))
	top_row.add_child(help_btn)

	var skill_row := HBoxContainer.new()
	vbox.add_child(skill_row)
	for i in 2:
		var sbtn := Button.new()
		sbtn.text = "[%d] Навык" % (i + 1)
		var cap_i := i
		sbtn.pressed.connect(func(): skill_requested.emit(cap_i))
		skill_row.add_child(sbtn)
		_skill_btns.append(sbtn)

	var log_panel := PanelContainer.new()
	log_panel.anchor_left = 1.0
	log_panel.anchor_top = 1.0
	log_panel.anchor_right = 1.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -430
	log_panel.offset_top = -150
	log_panel.offset_right = -16
	log_panel.offset_bottom = -16
	add_child(log_panel)

	_log_label = RichTextLabel.new()
	_log_label.fit_content = false
	_log_label.scroll_following = true
	log_panel.add_child(_log_label)


func update_stats(sim: GameSimulation) -> void:
	if sim == null or sim.player == null:
		return
	var stress := sim.cybernetics.get_total_stress() if sim.cybernetics != null else 0
	var status := "ВАШ ХОД"
	if sim.game_over:
		status = "ПОРАЖЕНИЕ (R — рестарт)"
	elif sim.level_cleared:
		status = "ПОБЕДА! (R — новый забег)"
	_stim_btn.text = "Стим [H] (%d)" % sim.stims
	for i in mini(_skill_btns.size(), sim.skill_ids.size()):
		var sid := sim.skill_ids[i]
		var sk: Dictionary = GameData.skills.get(sid, {})
		var cd := int(sim.skill_cooldowns.get(sid, 0))
		_skill_btns[i].text = "[%d] %s%s" % [i + 1, sk.get("name", sid), " (%d)" % cd if cd > 0 else ""]
		_skill_btns[i].disabled = cd > 0
	_stats_label.text = "Этаж %d | HP: %d/%d | Броня: %d | Кредиты: %d | Стресс: %d%% | %s" % [
		sim.current_floor,
		sim.player.hp,
		sim.player.max_hp,
		sim.player.armor,
		sim.credits,
		stress,
		status,
	]


func append_log(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > 20:
		_log_lines.pop_front()
	_log_label.text = "\n".join(_log_lines)
