class_name DebugPanel
extends CanvasLayer

signal theme_changed
signal bindings_changed

var input_config: InputConfig
var is_rebinding: bool = false
var _rebinding_action: String = ""
var _rebind_buttons: Dictionary = {} # action_id -> Button
var _preset_status_lbl: Label

var bg_color_picker: ColorPickerButton
var border_color_picker: ColorPickerButton
var button_bg_picker: ColorPickerButton
var button_border_picker: ColorPickerButton
var text_color_picker: ColorPickerButton

static var custom_bg_color: Color = Color("#11151d")
static var custom_border_color: Color = Color("#334155")
static var custom_button_bg: Color = Color("#1e293b")
static var custom_button_border: Color = Color("#0284c7")
static var custom_text_color: Color = Color("#e2e8f0")


func _ready() -> void:
	visible = false
	layer = 30

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	panel.custom_minimum_size = Vector2(440, 520)
	add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	panel.add_child(root_vbox)

	var title := Label.new()
	title.text = "ДЕБАГ ПАНЕЛЬ [F12 / ~]"
	title.modulate = Color(0.0, 0.94, 1.0)
	root_vbox.add_child(title)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(tabs)

	_build_colors_tab(tabs)
	_build_controls_tab(tabs)

	var close_btn := Button.new()
	close_btn.text = "Закрыть [F12 / ~]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(toggle)
	root_vbox.add_child(close_btn)


func bind_input_config(cfg: InputConfig) -> void:
	input_config = cfg
	_refresh_bindings_ui()


func _build_colors_tab(tabs: TabContainer) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "Цвета UI"
	vbox.add_theme_constant_override("separation", 8)
	tabs.add_child(vbox)

	bg_color_picker = _add_color_row(vbox, "Фон окон", custom_bg_color)
	border_color_picker = _add_color_row(vbox, "Рамка окон", custom_border_color)
	button_bg_picker = _add_color_row(vbox, "Фон кнопок", custom_button_bg)
	button_border_picker = _add_color_row(vbox, "Рамка кнопок", custom_button_border)
	text_color_picker = _add_color_row(vbox, "Цвет текста", custom_text_color)

	var apply_btn := Button.new()
	apply_btn.text = "Применить цвета"
	apply_btn.focus_mode = Control.FOCUS_NONE
	apply_btn.pressed.connect(_apply_colors)
	vbox.add_child(apply_btn)

	var presets_lbl := Label.new()
	presets_lbl.text = "Пресеты оформления:"
	vbox.add_child(presets_lbl)

	var p_hbox := HBoxContainer.new()
	vbox.add_child(p_hbox)

	var p1 := Button.new()
	p1.text = "Киберпанк Неон"
	p1.focus_mode = Control.FOCUS_NONE
	p1.pressed.connect(func(): _load_preset(Color("#0f172a"), Color("#00f0ff"), Color("#1e1b4b"), Color("#d946ef"), Color("#e2e8f0")))
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hbox.add_child(p1)

	var p2 := Button.new()
	p2.text = "Тёмный Сланец"
	p2.focus_mode = Control.FOCUS_NONE
	p2.pressed.connect(func(): _load_preset(Color("#11151d"), Color("#334155"), Color("#1e293b"), Color("#0284c7"), Color("#e2e8f0")))
	p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hbox.add_child(p2)


func _build_controls_tab(tabs: TabContainer) -> void:
	var vbox := VBoxContainer.new()
	vbox.name = "Клавиши"
	vbox.add_theme_constant_override("separation", 6)
	tabs.add_child(vbox)

	_preset_status_lbl = Label.new()
	_preset_status_lbl.modulate = Color(0.5, 1.0, 0.65)
	vbox.add_child(_preset_status_lbl)

	var preset_row := VBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	vbox.add_child(preset_row)

	var btn_num := Button.new()
	btn_num.text = "Раскладка 1: Numpad (12346789) + Скиллы 1/2"
	btn_num.focus_mode = Control.FOCUS_NONE
	btn_num.pressed.connect(func():
		if input_config != null:
			_cancel_rebind()
			input_config.apply_preset(InputConfig.PRESET_NUMPAD_MOVE)
			_refresh_bindings_ui()
			bindings_changed.emit()
	)
	preset_row.add_child(btn_num)

	var btn_wasd := Button.new()
	btn_wasd.text = "Раскладка 2: WASD/QEZC + Скиллы Num 1/2"
	btn_wasd.focus_mode = Control.FOCUS_NONE
	btn_wasd.pressed.connect(func():
		if input_config != null:
			_cancel_rebind()
			input_config.apply_preset(InputConfig.PRESET_WASD_MOVE)
			_refresh_bindings_ui()
			bindings_changed.emit()
	)
	preset_row.add_child(btn_wasd)

	var hint := Label.new()
	hint.text = "Клик по кнопке -> нажмите клавишу (Esc — отмена):"
	hint.modulate = Color(0.75, 0.82, 0.9)
	vbox.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)

	_rebind_buttons.clear()
	for action_def in InputConfig.ACTIONS:
		var action_id: String = str(action_def["id"])
		var row := HBoxContainer.new()
		list.add_child(row)

		var lbl := Label.new()
		lbl.text = str(action_def["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var bind_btn := Button.new()
		bind_btn.custom_minimum_size = Vector2(170, 28)
		bind_btn.focus_mode = Control.FOCUS_NONE
		var cap_id: String = action_id
		bind_btn.pressed.connect(func(): _start_rebind(cap_id))
		row.add_child(bind_btn)
		_rebind_buttons[action_id] = bind_btn


func _start_rebind(action_id: String) -> void:
	is_rebinding = true
	_rebinding_action = action_id
	_refresh_bindings_ui()


func _cancel_rebind() -> void:
	is_rebinding = false
	_rebinding_action = ""
	_refresh_bindings_ui()


func handle_rebind_event(event: InputEventKey) -> bool:
	if not is_rebinding or input_config == null:
		return false
	if not event.pressed or event.echo:
		return true
	var key := InputConfig.normalize_event_key(event)
	if key == KEY_ESCAPE:
		_cancel_rebind()
		return true
	if key == KEY_SHIFT or key == KEY_CTRL or key == KEY_ALT or key == KEY_META:
		return true
	input_config.set_primary_key(_rebinding_action, key)
	_cancel_rebind()
	bindings_changed.emit()
	return true


func _refresh_bindings_ui() -> void:
	if input_config == null or _preset_status_lbl == null:
		return
	var p_label := "Пользовательская"
	if input_config.active_preset == InputConfig.PRESET_NUMPAD_MOVE:
		p_label = "Раскладка 1 (Numpad движение, скиллы 1/2)"
	elif input_config.active_preset == InputConfig.PRESET_WASD_MOVE:
		p_label = "Раскладка 2 (WASD/QEZC, скиллы Num 1/2)"
	_preset_status_lbl.text = "Активна: %s" % p_label

	for action_id in _rebind_buttons.keys():
		var btn: Button = _rebind_buttons[action_id]
		if is_rebinding and _rebinding_action == action_id:
			btn.text = "[ Нажмите клавишу... ]"
		else:
			btn.text = input_config.get_all_keys_label(str(action_id))


func _add_color_row(parent: Control, label_text: String, default_color: Color) -> ColorPickerButton:
	var hbox := HBoxContainer.new()
	parent.add_child(hbox)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(lbl)

	var cpb := ColorPickerButton.new()
	cpb.color = default_color
	cpb.custom_minimum_size = Vector2(60, 28)
	cpb.focus_mode = Control.FOCUS_NONE
	hbox.add_child(cpb)
	return cpb


func toggle() -> void:
	visible = not visible
	if visible:
		_refresh_bindings_ui()
	else:
		_cancel_rebind()


func _apply_colors() -> void:
	custom_bg_color = bg_color_picker.color
	custom_border_color = border_color_picker.color
	custom_button_bg = button_bg_picker.color
	custom_button_border = button_border_picker.color
	custom_text_color = text_color_picker.color

	get_tree().root.theme = UiTheme.build_custom_theme(
		custom_bg_color,
		custom_border_color,
		custom_button_bg,
		custom_button_border,
		custom_text_color
	)
	theme_changed.emit()


func _load_preset(bg: Color, border: Color, b_bg: Color, b_border: Color, txt: Color) -> void:
	bg_color_picker.color = bg
	border_color_picker.color = border
	button_bg_picker.color = b_bg
	button_border_picker.color = b_border
	text_color_picker.color = txt
	_apply_colors()
