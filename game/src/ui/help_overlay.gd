class_name HelpOverlay
extends CanvasLayer


func _ready() -> void:
	visible = false
	layer = 20

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 400)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "УПРАВЛЕНИЕ И ПОДСКАЗКИ (удерживайте [?])"
	title.modulate = Color(0.0, 0.94, 1.0)
	vbox.add_child(title)

	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.text = """[b]Движение и ближний бой (8 направлений):[/b]
• [color=#38bdf8]W / X / A / D[/color] или [color=#38bdf8]Стрелки[/color] — вверх / вниз / влево / вправо
• [color=#38bdf8]Q / E / Z / C[/color] — диагонали
• [color=#38bdf8]Numpad 1–9[/color] — дублирование всех 8 направлений
• Шаг на врага, ящик или бочку — удар клинком (рассечение 3 тайлов).

[b]Стрельба, навыки и взаимодействие:[/b]
• [color=#38bdf8]Tab[/color] — выбрать / переключить видимую цель ([color=#38bdf8]Esc[/color] — сброс)
• [color=#38bdf8]F[/color] / [color=#38bdf8]Enter[/color] / [color=#38bdf8]ЛКМ[/color] — выстрел по цели или клетке
• [color=#38bdf8]1[/color] / [color=#38bdf8]2[/color] — активные навыки класса
• [color=#38bdf8]V[/color] — взлом оранжевой турели (начинает стрелять по врагам)
• [color=#38bdf8]H[/color] — применить мед-стимулятор (+25 HP)
• [color=#38bdf8]I[/color] — экран имплантов и микрочипов («Кибер-док»)
• [color=#38bdf8]Space[/color] / [color=#38bdf8]0[/color] — пропуск хода  |  [color=#38bdf8]R[/color] — смена класса / новый забег

[b]Объекты на карте:[/b]
• [color=#4ade80]Зелёный тайл[/color] — мед-станция (+35 HP)  |  [color=#f59e0b]Коричневый тайл[/color] — верстак (30 кр. -> +3 урона)
• [color=#38bdf8]Синий тайл[/color] — лифт выхода  |  [color=#ef4444]Красная бочка[/color] — взрывается при разрушении"""
	vbox.add_child(text)
