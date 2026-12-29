class_name ClassSelectScreen
extends CanvasLayer

signal class_chosen(class_id: String)

var _cards_box: HBoxContainer


func _ready() -> void:
	GameData.ensure_loaded()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.09, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "PROJECT SECTOR ZERO — ВЫБОР ФРИЛАНСЕРА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color(0.0, 0.94, 1.0)
	vbox.add_child(title)

	_cards_box = HBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 12)
	vbox.add_child(_cards_box)

	for cls in GameData.classes:
		_cards_box.add_child(_make_class_card(cls))


func _make_class_card(cls: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(245, 340)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var name_lbl := Label.new()
	name_lbl.text = str(cls["name"])
	name_lbl.modulate = Color(0.0, 0.94, 1.0)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_lbl)

	var stats_lbl := Label.new()
	stats_lbl.text = "HP: %d | Скорость: %d | Броня: %d" % [int(cls["hp"]), int(cls["speed"]), int(cls["armor"])]
	stats_lbl.modulate = Color(0.5, 1.0, 0.65)
	vbox.add_child(stats_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(cls["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(desc_lbl)

	var btn := Button.new()
	btn.text = "Выбрать и начать"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 42)
	var cid: String = str(cls["id"])
	btn.pressed.connect(func():
		visible = false
		class_chosen.emit(cid)
	)
	vbox.add_child(btn)
	return panel
