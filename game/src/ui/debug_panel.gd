class_name DebugPanel
extends CanvasLayer

signal theme_changed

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
	panel.custom_minimum_size = Vector2(320, 360)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "ДЕБАГ ПАНЕЛЬ / КАСТОМИЗАЦИЯ UI"
	title.modulate = Color(0.0, 0.94, 1.0)
	vbox.add_child(title)

	bg_color_picker = _add_color_row(vbox, "Фон окон", custom_bg_color)
	border_color_picker = _add_color_row(vbox, "Рамка окон", custom_border_color)
	button_bg_picker = _add_color_row(vbox, "Фон кнопок", custom_button_bg)
	button_border_picker = _add_color_row(vbox, "Рамка кнопок", custom_button_border)
	text_color_picker = _add_color_row(vbox, "Цвет текста", custom_text_color)

	var apply_btn := Button.new()
	apply_btn.text = "Применить цвета"
	apply_btn.pressed.connect(_apply_colors)
	vbox.add_child(apply_btn)

	var presets_lbl := Label.new()
	presets_lbl.text = "Пресеты оформления:"
	vbox.add_child(presets_lbl)

	var p_hbox := HBoxContainer.new()
	vbox.add_child(p_hbox)

	var p1 := Button.new()
	p1.text = "Киберпанк Неон"
	p1.pressed.connect(func(): _load_preset(Color("#0f172a"), Color("#00f0ff"), Color("#1e1b4b"), Color("#d946ef"), Color("#e2e8f0")))
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hbox.add_child(p1)

	var p2 := Button.new()
	p2.text = "Тёмный Сланец"
	p2.pressed.connect(func(): _load_preset(Color("#11151d"), Color("#334155"), Color("#1e293b"), Color("#0284c7"), Color("#e2e8f0")))
	p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hbox.add_child(p2)

	var close_btn := Button.new()
	close_btn.text = "Закрыть [F12]"
	close_btn.pressed.connect(toggle)
	vbox.add_child(close_btn)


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
	hbox.add_child(cpb)
	return cpb


func toggle() -> void:
	visible = not visible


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
