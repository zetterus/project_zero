class_name HelpOverlay
extends CanvasLayer

var _text: RichTextLabel
var input_config: InputConfig


func _ready() -> void:
	visible = false
	layer = 20

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07, 0.85)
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
	panel.custom_minimum_size = Vector2(680, 420)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "УПРАВЛЕНИЕ И ПОДСКАЗКИ (удерживайте [?])"
	title.modulate = Color(0.0, 0.94, 1.0)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_text)

	refresh()


func bind_input_config(cfg: InputConfig) -> void:
	input_config = cfg
	refresh()


func refresh() -> void:
	if _text == null:
		return
	var k_n := _lbl("move_n", "Num 8")
	var k_s := _lbl("move_s", "Num 2")
	var k_w := _lbl("move_w", "Num 4")
	var k_e := _lbl("move_e", "Num 6")
	var k_nw := _lbl("move_nw", "Num 7")
	var k_ne := _lbl("move_ne", "Num 9")
	var k_sw := _lbl("move_sw", "Num 1")
	var k_se := _lbl("move_se", "Num 3")
	var k_wait := _lbl("wait", "Num 0 / Space")
	var k_s1 := _lbl("skill_1", "1")
	var k_s2 := _lbl("skill_2", "2")
	var k_stim := _lbl("stim", "H")
	var k_tgt := _lbl("target", "Tab")
	var k_fire := _lbl("fire", "F / Enter")
	var k_hack := _lbl("hack", "V")
	var k_imp := _lbl("implants", "I")
	var k_cls := _lbl("class_select", "R")

	_text.text = """[b]Движение и ближний бой (8 направлений):[/b]
• Вверх: [color=#38bdf8]%s[/color]  |  Вниз: [color=#38bdf8]%s[/color]  |  Влево: [color=#38bdf8]%s[/color]  |  Вправо: [color=#38bdf8]%s[/color]
• Диагонали: [color=#38bdf8]%s[/color] (NW)  |  [color=#38bdf8]%s[/color] (NE)  |  [color=#38bdf8]%s[/color] (SW)  |  [color=#38bdf8]%s[/color] (SE)
• Пропуск хода: [color=#38bdf8]%s[/color]
• Шаг на врага, ящик или бочку — удар клинком (рассечение 3 тайлов).

[b]Стрельба, навыки и взаимодействие:[/b]
• [color=#38bdf8]%s[/color] — выбрать / переключить видимую цель ([color=#38bdf8]Esc[/color] — сброс)
• [color=#38bdf8]%s[/color] / [color=#38bdf8]ЛКМ[/color] — выстрел по цели или клетке
• [color=#38bdf8]%s[/color] / [color=#38bdf8]%s[/color] — активные навыки класса (ПКМ на кнопке — сменить навык)
• [color=#38bdf8]%s[/color] — взлом оранжевой турели  |  [color=#38bdf8]%s[/color] — мед-стимулятор (+25 HP)
• [color=#38bdf8]%s[/color] — Кибер-док (импланты)  |  [color=#38bdf8]%s[/color] — смена класса / рестарт
• [color=#38bdf8]F12[/color] / [color=#38bdf8]~[/color] — Дебаг-панель (раскладки клавиш, ребинд и цвета UI)

[b]Объекты на карте:[/b]
• [color=#4ade80]Зелёный тайл[/color] — мед-станция (+35 HP)  |  [color=#f59e0b]Коричневый тайл[/color] — верстак (30 кр. -> +3 урона)
• [color=#38bdf8]Синий тайл[/color] — лифт выхода  |  [color=#ef4444]Красная бочка[/color] — взрывается при разрушении
• [color=#84cc16]Кислотная лужа[/color] — бьёт всех (и игрока, и врагов) при наступании""" % [
		k_n, k_s, k_w, k_e, k_nw, k_ne, k_sw, k_se, k_wait,
		k_tgt, k_fire, k_s1, k_s2, k_hack, k_stim, k_imp, k_cls,
	]


func _lbl(action_id: String, fallback: String) -> String:
	if input_config == null:
		return fallback
	return input_config.get_all_keys_label(action_id)
